#!/bin/bash
# ЛР2 (ARP) — додаткові (власні) тест-кейси
# Виконується на PC1 (qa-lab, 192.168.252.8)

PC2_IP=192.168.252.9
PC2_MAC=52:54:00:b4:af:6c
FREE_IP=192.168.252.200      # адреса в тій самій підмережі, якої не існує
IFACE=enp0s1

line() { echo; echo "=============== $* ==============="; echo; }

# ---------------------------------------------------------------
line "TC-ARP-04. Кешування: повторний ping НЕ генерує новий ARP-запит"
# ---------------------------------------------------------------
sudo arp -d $PC2_IP 2>/dev/null
echo "ARP-кеш очищено, запис про $PC2_IP видалено"
echo

sudo rm -f /tmp/arp_cache.pcap
sudo nohup tshark -i $IFACE -f "arp" -w /tmp/arp_cache.pcap -a duration:14 >/tmp/e1.err 2>&1 &
sleep 3

echo ">>> ПЕРШИЙ ping (кеш порожній)"
ping -c 2 $PC2_IP | tail -3
echo
echo ">>> ДРУГИЙ ping (запис уже в кеші)"
ping -c 2 $PC2_IP | tail -3
sleep 9

sudo cp /tmp/arp_cache.pcap /home/ubuntu/arp_cache.pcap
sudo chown ubuntu:ubuntu /home/ubuntu/arp_cache.pcap
echo
echo "--- ARP-пакети за весь час обох ping ---"
tshark -r /home/ubuntu/arp_cache.pcap -Y 'arp' 2>/dev/null
N=$(tshark -r /home/ubuntu/arp_cache.pcap -Y 'arp.opcode==1 && arp.src.proto_ipv4==192.168.252.8' 2>/dev/null | wc -l)
echo
echo "ARP-запитів від PC1 до PC2: $N"
if [ "$N" -eq 1 ]; then
    echo "PASS: запит був лише один — другий ping використав ARP-кеш"
else
    echo "FAIL: очікувався 1 запит, зафіксовано $N"
fi

# ---------------------------------------------------------------
line "TC-ARP-05. Негативний: ARP до неіснуючого вузла у підмережі"
# ---------------------------------------------------------------
sudo arp -d $FREE_IP 2>/dev/null
echo "ціль: $FREE_IP (вузла з такою адресою в мережі немає)"
echo

sudo rm -f /tmp/arp_fail.pcap
sudo nohup tshark -i $IFACE -f "arp" -w /tmp/arp_fail.pcap -a duration:12 >/tmp/e2.err 2>&1 &
sleep 3

echo ">>> ping -c 3 -W 2 $FREE_IP"
ping -c 3 -W 2 $FREE_IP
echo "код повернення ping: $?"
sleep 7

sudo cp /tmp/arp_fail.pcap /home/ubuntu/arp_fail.pcap
sudo chown ubuntu:ubuntu /home/ubuntu/arp_fail.pcap
echo
echo "--- ARP-трафік ---"
tshark -r /home/ubuntu/arp_fail.pcap -Y "arp.dst.proto_ipv4==$FREE_IP || arp.src.proto_ipv4==$FREE_IP" 2>/dev/null
REQ=$(tshark -r /home/ubuntu/arp_fail.pcap -Y "arp.opcode==1 && arp.dst.proto_ipv4==$FREE_IP" 2>/dev/null | wc -l)
REP=$(tshark -r /home/ubuntu/arp_fail.pcap -Y "arp.opcode==2 && arp.src.proto_ipv4==$FREE_IP" 2>/dev/null | wc -l)
echo
echo "ARP-запитів до $FREE_IP : $REQ"
echo "ARP-відповідей від $FREE_IP: $REP"
echo
echo "--- стан кешу для неіснуючої адреси ---"
ip neigh show $FREE_IP
if [ "$REP" -eq 0 ] && [ "$REQ" -gt 0 ]; then
    echo "PASS: запити надсилались, відповіді не надійшло, MAC не отримано"
else
    echo "FAIL: несподіваний результат (REQ=$REQ, REP=$REP)"
fi

# ---------------------------------------------------------------
line "TC-ARP-06. Відповідність MAC-адреси реальній адресі PC2"
# ---------------------------------------------------------------
sudo arp -d $PC2_IP 2>/dev/null
ping -c 1 $PC2_IP >/dev/null
LOCAL=$(arp -a | grep "($PC2_IP)" | awk '{print $4}')
echo "MAC з ARP-таблиці PC1 : $LOCAL"
echo "MAC, оголошена на PC2 : $PC2_MAC"
if [ "$LOCAL" = "$PC2_MAC" ]; then
    echo "PASS: адреси збігаються"
else
    echo "FAIL: розбіжність"
fi
