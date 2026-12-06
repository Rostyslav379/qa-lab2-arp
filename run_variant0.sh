#!/bin/bash
# ЛР2 (ARP), варіант 0:
# "Переконатися в отриманні МАС-адреси по відомій IP-адресі"
#
# Виконується на PC1 (qa-lab, 192.168.252.8).
# PC2 = qa-lab2, 192.168.252.9, MAC 52:54:00:b4:af:6c

PC2_IP=192.168.252.9
PC2_MAC=52:54:00:b4:af:6c
IFACE=enp0s1
PCAP=/tmp/arp_var0.pcap
OUT=/home/ubuntu/arp_var0.pcap

line() { echo; echo "=============== $* ==============="; echo; }

line "КРОК 0. Параметри стенда"
echo "PC1 (цей хост):"
ip -4 -o addr show $IFACE | awk '{print "  IP : "$4}'
ip link show $IFACE | awk '/ether/{print "  MAC: "$2}'
echo "PC2 (очікувано):"
echo "  IP : $PC2_IP"
echo "  MAC: $PC2_MAC"

line "КРОК 1. ARP-таблиця ДО очищення"
arp -a

line "КРОК 2. Видалення запису про PC2 з ARP-кешу"
sudo arp -d $PC2_IP && echo "виконано: sudo arp -d $PC2_IP"

line "КРОК 3. ARP-таблиця ПІСЛЯ очищення"
arp -a
echo "--- перевірка передумови ---"
if arp -a | grep -q "($PC2_IP)"; then
    echo "FAIL: запис про $PC2_IP усе ще присутній"
else
    echo "PASS: запису про $PC2_IP немає, кеш очищено"
fi

line "КРОК 4. Старт захоплення (tshark, фільтр 'arp or icmp', 12 с)"
sudo rm -f $PCAP
sudo nohup tshark -i $IFACE -f "arp or icmp" -w $PCAP -a duration:12 >/tmp/tshark.err 2>&1 &
sleep 3
echo "tshark запущено на $IFACE"

line "КРОК 5. ping до PC2 ($PC2_IP)"
ping -c 4 $PC2_IP

line "КРОК 6. Очікування завершення захоплення"
sleep 7
sudo cp $PCAP $OUT && sudo chown ubuntu:ubuntu $OUT
ls -la $OUT
grep -E "packets captured" /tmp/tshark.err

line "КРОК 7. ARP-таблиця ПІСЛЯ ping"
arp -a
echo "--- цільова перевірка ---"
GOT=$(arp -a | grep "($PC2_IP)" | awk '{print $4}')
echo "отримана MAC для $PC2_IP: $GOT"
if [ "$GOT" = "$PC2_MAC" ]; then
    echo "PASS: MAC-адресу отримано по відомій IP і вона збігається з очікуваною"
else
    echo "FAIL: очікувалось $PC2_MAC, отримано $GOT"
fi

line "КРОК 8. Повний вміст захоплення"
tshark -r $OUT -t ad

line "КРОК 9. Тільки ARP-обмін"
tshark -r $OUT -Y arp

line "КРОК 10. Деталі ARP request (opcode 1)"
tshark -r $OUT -Y 'arp.opcode == 1' -V 2>/dev/null \
  | sed -n '/^Address Resolution Protocol/,/^$/p' | head -20

line "КРОК 11. Деталі ARP reply (opcode 2)"
tshark -r $OUT -Y 'arp.opcode == 2' -V 2>/dev/null \
  | sed -n '/^Address Resolution Protocol/,/^$/p' | head -20

line "КРОК 12. Ethernet-заголовок ARP request (адреси канального рівня)"
tshark -r $OUT -Y 'arp.opcode == 1' -V 2>/dev/null \
  | sed -n '/^Ethernet II/,/^Address Resolution/p' | head -12
