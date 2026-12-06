# Лабораторна робота 2. Налаштування мережного оточення та тестування протоколу ARP

**Дисципліна:** Тестування та контроль якості (QA) вбудованих систем
**Виконав:** Карпенко Ростислав, група ІО-36
**ЗВО:** КПІ ім. Ігоря Сікорського, ФІОТ, спеціальність 123 «Комп'ютерна інженерія»

**Варіант 0** — «Переконатися в отриманні МАС-адреси по відомій IP-адресі»
(останні дві цифри залікової книжки 09; 09 mod 3 = 0).

## Мета

Налаштувати мережне оточення для тестування вбудованих систем, дослідити процес
визначення MAC-адреси протоколом ARP на канальному рівні моделі OSI та розробити
ARP Test Cases.

## Тестовий стенд

Дві віртуальні машини Ubuntu 24.04.5 LTS (multipass), об'єднані у спільний
широкомовний домен `192.168.252.0/24` через віртуальний міст гіпервізора.

| Роль | Hostname | IP | MAC |
|---|---|---|---|
| PC1 — ініціатор, аналізатор трафіку | `qa-lab` | 192.168.252.8/24 | `52:54:00:f1:ca:dc` |
| PC2 — відповідач | `qa-lab2` | 192.168.252.9/24 | `52:54:00:b4:af:6c` |

Захоплення трафіку — `tshark` (консольна версія Wireshark) на інтерфейсі `enp0s1`
з фільтром `arp or icmp`. Аналіз захоплених файлів — Wireshark.

## Склад репозиторію

| Файл | Опис |
|---|---|
| `report_body.md` | текст звіту |
| `report.md` | звіт із титульною сторінкою (джерело для `.docx`) |
| `test_cases.md` | тестова документація, 6 тест-кейсів |
| `run_variant0.sh` | сценарій основного завдання (варіант 0) |
| `run_extra_tests.sh` | сценарії власних тест-кейсів |
| `arp_var0.pcap` | захоплення ARP request/reply + ICMP |
| `arp_cache.pcap` | захоплення для перевірки кешування ARP |
| `arp_fail.pcap` | захоплення для негативного тест-кейсу |
| `transcript_variant0.log` | повний вивід основного прогону |
| `transcript_extra.log` | повний вивід додаткових тест-кейсів |
| `screen1_overview.png` … `screen5_fail.png` | скриншоти Wireshark |

Звіт у форматі `.docx` у репозиторії не зберігається — він збирається з `report.md`:

```bash
pandoc report.md -o "ЛР2_ARP_Карпенко_ІО-36.docx" --resource-path=. -V geometry:margin=2cm
```

## Отриманий ARP-обмін

Після очищення ARP-кешу PC1 і виконання `ping 192.168.252.9` захоплено:

```
1  52:54:00:f1:ca:dc → Broadcast           ARP 42  Who has 192.168.252.9? Tell 192.168.252.8
2  52:54:00:b4:af:6c → 52:54:00:f1:ca:dc   ARP 42  192.168.252.9 is at 52:54:00:b4:af:6c
3  192.168.252.8 → 192.168.252.9           ICMP 98 Echo (ping) request
4  192.168.252.9 → 192.168.252.8           ICMP 98 Echo (ping) reply
```

Послідовність підтверджує, що передачі IP-пакета обов'язково передує визначення
MAC-адреси отримувача: без запису в ARP-таблиці вузол не може сформувати
Ethernet-кадр, тому спершу надсилає широкомовний ARP-запит.

## Результати тестування

| ID | Що перевіряє | Тип | Статус |
|---|---|---|---|
| TC-ARP-01 | отримання MAC по відомій IP | позитивний | PASS |
| TC-ARP-02 | коректність полів ARP request (RFC 826) | формат | PASS |
| TC-ARP-03 | ARP reply надходить unicast | позитивний | PASS |
| TC-ARP-04 | кешування: повторний ping не генерує ARP | власний | PASS |
| TC-ARP-05 | відсутній вузол: запити без відповіді, стан `FAILED` | власний, негативний | PASS |
| TC-ARP-06 | відповідність MAC фактичній адресі PC2 | власний | PASS |

Виконано 6 з 6, дефектів не виявлено. Детальний опис — у [`test_cases.md`](test_cases.md).

## Відтворення

```bash
# підняти стенд
multipass launch 24.04 --name qa-lab  --cpus 2 --memory 2G --disk 10G
multipass launch 24.04 --name qa-lab2 --cpus 1 --memory 1G --disk 6G

# встановити tshark на обох машинах (неінтерактивно)
for vm in qa-lab qa-lab2; do
  multipass exec $vm -- bash -c '
    export DEBIAN_FRONTEND=noninteractive
    echo "wireshark-common wireshark-common/install-setuid boolean true" | sudo debconf-set-selections
    sudo -E apt-get install -y tshark net-tools'
done

# основний сценарій
multipass transfer run_variant0.sh qa-lab:/home/ubuntu/
multipass exec qa-lab -- bash /home/ubuntu/run_variant0.sh

# власні тест-кейси
multipass transfer run_extra_tests.sh qa-lab:/home/ubuntu/
multipass exec qa-lab -- bash /home/ubuntu/run_extra_tests.sh
```

IP- та MAC-адреси у скриптах задані константами на початку файлів — за іншої
адресації їх треба скоригувати.
