# 08 · Zwei Offline-Stationen für die Auswertung

[Übersicht](README.md) · [Quellen und Abgrenzung](Nachbau.md) · [VMware](VMware.md) · [Abnahme](Abnahme.md)

**Einordnung** · Die Adresstabelle des Build Guide v4.0 führt Kali-Ops, Kali-C2 und Redirector als drei getrennte Gäste. Der [Quellenabgleich](Nachbau.md#quellen) zeigt die Übertragung ihrer Lernziele in den öffentlichen Bauplan. Die beiden folgenden Namen und Aufgaben sind **eigene defensive Beispiele**. Hier werden weder Fremdsysteme angesprochen noch Agenten zur Fernsteuerung, simulierte Angriffe oder Weiterleitungsdienste eingerichtet.

Im ersten Versuch erkennst du eine doppelt gelieferte Meldung. Im zweiten Versuch entscheidest du, welcher Dateistand zu einer gesicherten Referenz passt. Alle Daten werden vor Ort erfunden. Beide Übungen funktionieren sogar bei getrenntem virtuellem Adapter.

## Gemeinsame Grenze

| Gast | VMnet6 | Gateway und DNS | Ausstattung |
| --- | --- | --- | --- |
| AUSWERT01 | 172.22.60.10/24 | leer | 1 vCPU, 2 GiB RAM, 25 GiB |
| PROBE01 | 172.22.60.20/24 | leer | 1 vCPU, 2 GiB RAM, 25 GiB |

1. Im Virtual Network Editor VMnet6 kontrollieren. Kein Hostadapter, kein DHCP, kein NAT und keine Bridge. Auf FW01 bleibt der siebte Adapter unverbunden, auch beim Einschalten. Prüfe, dass keine fremde Maschine an diesem Netz hängt.
2. Erzeuge zwei eigenständige [Ubuntu-Server-Gäste](VMware.md) aus einem geprüften 24.04-LTS-Installationsmedium. Setze genau einen Adapter auf VMnet6. Kein verschachteltes Routing, keine zusätzlichen Netzgeräte und keine Verbindung mit dem Host über gemeinsame Ordner oder Zwischenablage. Verlasse dich nicht allein auf die Bezeichnung Host-only.
3. Im Installer die jeweilige IP statisch setzen, IPv4-Subnetz `172.22.60.0/24`, keine Standardroute, keine Nameserver. Ohne Spiegel, Proxy oder SSH-Server installieren. Nutze ausschließlich den lokalen Konsolenzugang. Nach dem ersten Neustart das ISO entfernen. Für die Textübungen reichen die Werkzeuge aus dem Grundsystem.
4. An beiden Konsolen prüfen. Bei einem zweiten aktiven Netzadapter oder einer Standardroute hier anhalten und zuerst die VM-Einstellungen korrigieren.

```bash
hostname
ip -br address
ip route
ip -6 route show default
ss -lntup
```

Erwartet wird im verbundenen Zustand nur das lokale IPv4-Netz neben Loopback, keine IPv4- oder IPv6-Standardroute und kein für diesen Versuch eingerichteter Netzwerkdienst. Lokale Systemdienste dokumentieren. Eine link-lokale IPv6-Adresse allein ist keine Standardroute. Die beiden Gäste könnten sich bei angeschlossenen Karten direkt erreichen. Trenne für die folgenden Einzelübungen auch ihre Adapter in VMware und schalte **Connect at power on** ab.

```mermaid
flowchart LR
    subgraph A["AUSWERT01 · lokal"]
        E["4 künstliche Zeilen"] --> F["Doppelte Kennung erkennen"]
        F --> G["3 Vorgänge erklären"]
    end
    subgraph B["PROBE01 · lokal"]
        H["Referenz A"] --> I["Abweichung B"]
        I --> J["Kopie von A kontrollieren"]
    end
```

*Abbildung · Jeder Weg endet innerhalb einer VM. Die Ergebnisse werden anhand der Sollwerte im Handbuch verglichen.*

<a name="auswert01"></a>

## AUSWERT01 · Ereignisse zählen und einordnen

**Ziel** · Die Zahl der gelieferten Zeilen von der Zahl verschiedener Ereignisse unterscheiden. Alle Zeitangaben sind künstliche UTC-Zeiten desselben Tages. Die zweite Spalte ist hier eine im gesamten Datensatz eindeutige Vorgangskennung.

### 1 · Datensatz neu anlegen

Melde dich als normaler Benutzer an. Verwende eine neue temporäre Ablage und bleibe für die folgenden Schritte in derselben Shell. Notiere den Pfad lokal.

```bash
arbeitsplatz=$(mktemp -d)
cd "$arbeitsplatz"
pwd
cat > ereignisse.csv <<'EOF'
09:02:11,E03,Testdatei,Abgelehnt
09:01:00,E01,Anmeldung,Erlaubt
09:02:11,E03,Testdatei,Abgelehnt
09:01:20,E02,Testdatei,Erlaubt
EOF
wc -l ereignisse.csv
```

**Kontrolle** · Vier Zeilen. Die Ereignisse stehen absichtlich nicht in zeitlicher Reihenfolge. Die zweite Lieferung von E03 hat denselben Inhalt.

### 2 · Rohdaten unverändert lassen

```bash
LC_ALL=C sort ereignisse.csv > chronologie.csv
cut -d, -f2 chronologie.csv | sort | uniq -c
grep ',E03,' chronologie.csv
```

Erwartet wird E01 einmal, E02 einmal und E03 zweimal. Vergleiche zuerst alle vier Felder von E03. Wären sie verschieden, könnte es sich um einen Konflikt der Kennungen handeln. In diesem Fall beide Fassungen aufbewahren und die Zählung offen lassen. Im Beispiel sind die beiden Zeilen identisch.

```bash
uniq chronologie.csv > eindeutig.csv
wc -l eindeutig.csv
awk -F, '{anzahl[$4]++} END {for (k in anzahl) print k, anzahl[k]}' eindeutig.csv
```

**Abnahme** · Drei eindeutige Zeilen, zweimal erlaubt und einmal abgelehnt. Zwischen erster und letzter Zeit liegen 71 Sekunden. Aus der einen Ablehnung lässt sich ohne weiteren Kontext keine Ursache bestimmen. In der Praxis wären Quelle und fortlaufende Kennung gemeinsam auszuwerten.

### 3 · Fehler und Wiederanlauf

- Bei vier angeblich eindeutigen Zeilen die E03-Werte und unsichtbare Zeichen prüfen. `uniq` erfasst nur benachbarte gleiche Zeilen. Zuerst sortieren.
- Bei fehlerhafter Gruppierung `awk -F, '{print NF}' ereignisse.csv` prüfen. Jede Zeile hat vier Spalten. Die Minimalbefehle setzen einfache Werte ohne eingebettete Kommas voraus.
- Vor der Übung ausgeschalteten Grundzustand sichern. Eine Kopie der unveränderten Eingabe auf einem separaten, ausschließlich für Übungsdaten vorgesehenen Datenträger sichern und wieder trennen. Zur Wiederherstellung in einem frischen Verzeichnis nur die Rohdaten einlesen, die beiden Ausgaben neu berechnen und die Zahlen erneut vergleichen. Ein temporäres Verzeichnis kann nach einem Neustart verschwinden.

<a name="probe01"></a>

## PROBE01 · Wiederherstellung gegen eine bekannte Referenz

**Ziel** · Ein Dienst kann nach dem Wiederanlauf eine Datei liefern, die inhaltlich veraltet ist. Du prüfst hier die Dateiversion, ohne einen Webserver oder eine Netzwerkverbindung zu benötigen.

### 1 · Referenz und Arbeitsstand trennen

Nutze als gewöhnlicher Benutzer einen neuen Übungsordner im Homeverzeichnis. Bei einem Fehler in der Verzeichniserstellung abbrechen. Die folgenden Befehle brauchen weder Root-Rechte noch Paketquellen.

```bash
uebung=$(mktemp -d "$HOME/stand.XXXXXX")
cd "$uebung"
mkdir original sicherung rueckgabe
printf 'Stand A\n' > original/status.txt
cp original/status.txt sicherung/status.txt
(cd sicherung && sha256sum status.txt > SHA256SUMS)
(cd sicherung && sha256sum -c SHA256SUMS)
```

Erwarte eine erfolgreiche Prüfung. Hier simuliert ein zweiter Ordner das Backup. Für einen echten Ausfall der virtuellen Platte muss ein zusätzliches getrenntes Sicherungsmedium existieren. Verwahre die Referenzprüfsumme ebenfalls unabhängig.

### 2 · Eine Abweichung erzeugen und prüfen

```bash
printf 'Stand B\n' > original/status.txt
(cd original && sha256sum -c ../sicherung/SHA256SUMS)
```

Die zweite Prüfung **soll fehlschlagen**. Sie vergleicht den geänderten Arbeitsstand mit dem zuvor gesicherten Stand A. Der Misserfolg beweist in diesem Beispiel eine Inhaltsänderung. Er sagt nichts über die Ursache.

### 3 · An ein anderes Ziel zurückholen

```bash
cp sicherung/status.txt rueckgabe/status.txt
(cd rueckgabe && sha256sum -c ../sicherung/SHA256SUMS)
cat rueckgabe/status.txt
cat original/status.txt
```

| Pfad | Inhalt | Prüfung gegen Stand A |
| --- | --- | --- |
| sicherung | Stand A | erfolgreich |
| rueckgabe | Stand A | erfolgreich |
| original | Stand B | erwartete Abweichung |

Bei einer Fehlermeldung zu einem fehlenden Pfad kontrolliere `pwd` und `ls -l`. Bei unerwartetem Prüfergebnis auch Zeilenende und Schreibweise vergleichen. Die Referenz niemals aus der veränderten Arbeitsdatei neu erzeugen.

### 4 · Sicherung und Abschluss

Sichere für den Wiederanlauf die ausgeschaltete VM unabhängig vom Hostlaufwerk. Stelle sie in einem neuen Ordner mit weiterhin getrenntem Adapter wieder her. Prüfe die Referenz gegen den getrennt aufbewahrten Wert und wiederhole Schritt 3 in einem neuen leeren Zielordner. Halte den Zustand beider Dateien und die Zeit bis zur Bestätigung fest. Fahre anschließend beide Übungsmaschinen herunter. Die Reserve auf FW01 bleibt getrennt.

[Alle Abnahmefälle](Abnahme.md) · [Inventar und Rollenabgleich](Nachbau.md)
