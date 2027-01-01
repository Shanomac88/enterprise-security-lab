# Bauplan · Von einer leeren Workstation zum ersten Prüfbericht

[Start](README.md) · [Inventar](#inventar) · [Baufolge](#baufolge) · [Rollenabgleich](#quellen) · [Prüfliste](Abnahme.md)

**Lernziel** · Du kannst erklären, weshalb ein Client einen Server findet, aber nicht jede Datei öffnen darf. Danach prüfst du, wie sich Richtlinien, Zertifikate, Netzgrenzen und die zentrale Protokollierung gegenseitig ergänzen.

<a name="quellen"></a>

## Was belegt der Build Guide v4.0?

Die drei erneut bereitgestellten v4.0-Fassungen und der geprüfte Build Guide v3.2 nennen im Titel 14 VMs. Die vollständige Adresstabelle in den vier Dokumenten enthält 16 Datenzeilen. Zwei davon gehören zu derselben OPNsense-VM und bezeichnen ihre WAN- und LAN-Seite. Es bleiben **15 verschiedene Maschinen**. Das sind 14 Endsysteme plus die separat installierte Firewall. Die letzte Zusammenfassung des Guides nennt weiterhin 14 VMs. Die Tabelle belegt die Rollen, während die beabsichtigte Gesamtzählung offenbleibt. Eine tatsächlich erfolgte Inbetriebnahme ergibt sich daraus ebenfalls nicht.

| Original laut v4.0 | Segment im Original | Umsetzung im öffentlichen Nachbau |
| --- | --- | --- |
| OPNsense | WAN über VMnet8, LAN und weitere Adapter über VMnet1 bis VMnet6 | [FW01](Netzwerk.md#fw01). Wartungs-NAT nur zeitweise. VMnet6 bleibt von der Firewall getrennt. |
| DC01 und DC02 | Server, VMnet1 | [Domäne und DNS](Identitaet.md#dc01), [Replikation](Identitaet.md#dc02) |
| ADCS01 | Server, VMnet1 | [CA mit begrenzter Pilotvorlage](Identitaet.md#adcs01) |
| FILE01 und SQL01 | Server, VMnet1 | [SMB und NTFS](Dienste.md#file01), [SQL-Dienstkonto und Restore](Dienste.md#sql01) |
| WS01, WS02 und WS03 | Clients, VMnet2 | [Pilot, Vergleich und Support](Clients.md) mit einem kontrollierten GPO-Umfang |
| JUMP01 | Verwaltung, VMnet3 | [Verwaltungsstation an der Konsole](Identitaet.md#jump01) |
| SIEM01 | SIEM, VMnet5 | [Zentrale Protokollierung](Monitoring.md#siem01) im öffentlichen VMnet4 |
| WEB01 | DMZ, VMnet6 | [Interner HTTPS-Testdienst](Web.md#web01) im öffentlichen VMnet5 |
| Kali-Ops | Übungsnetz, VMnet4 | Die Aufgabe der lokalen Beobachtung findet sich als [defensive Offline-Auswertung](Uebungsnetz.md#auswert01) wieder. |
| Kali-C2 | Übungsnetz, VMnet4 | Die Rolle ist historisch belegt. Der öffentliche Nachbau enthält keinen Steuerdienst. Die Gegenprobe für Sollzustand und Abweichung läuft lokal auf [PROBE01](Uebungsnetz.md#probe01). |
| Redirector | Übungsnetz, VMnet4 | Separater Gast im Original. Im Nachbau wird Zustellung ausschließlich am defensiven [Protokollweg von FW01 zu SIEM01](Monitoring.md#siem01) geprüft. Es gibt keinen zusätzlichen Weiterleitungsdienst. |

Der **öffentliche Bauplan** zählt FW01 mit und verwendet 12 belegte Infrastrukturrollen plus zwei eigene Offline-Beispiele. IP-Adressen, Ressourcen, OU-Namen, Testkonten und die Zuordnung von VMnet4 bis VMnet6 sind Planwerte für dieses Beispiel. Der Learning Guide liefert den Ablauf aus Ziel, Vorbereitung, Durchführung, Sollbefund, Auswertung und Korrektur. Die Zero-Trust-Bewertung liefert Prüfthemen wie Segmentierung, SMB-Signierung und Audit-Richtlinien. Der Nachbau setzt sie in kleinen, nachvollziehbaren Pilotversuchen um.

<a name="inventar"></a>

## Inventar mit direktem Einstieg je Maschine

Die Zahlen in der Spalte Größe stehen für **vCPU / RAM in GiB / virtuelle Platten in GiB**. Jede Zeile führt zum eigenen Abschnitt der Maschine.

| Nr. | Gast | Funktion | Netz | IPv4 | Größe | Prüfschritt |
| --- | --- | --- | --- | --- | --- | --- |
| 01 | [FW01](Netzwerk.md#fw01) | Firewall | VMnet1–5, 8 | interne .1 | 2/4/40 | Regeln und Sperren |
| 02 | [DC01](Identitaet.md#dc01) | Verzeichnis und DNS | VMnet1 | 172.22.10.10 | 2/4/80 | SRV und SYSVOL |
| 03 | [DC02](Identitaet.md#dc02) | Replikation und DNS | VMnet1 | 172.22.10.11 | 2/4/80 | Replikation in beide Richtungen |
| 04 | [JUMP01](Identitaet.md#jump01) | Tier-0-Verwaltung | VMnet3 | 172.22.30.10 | 2/4/80 | RSAT und Anmeldegrenzen |
| 05 | [ADCS01](Identitaet.md#adcs01) | Zertifizierungsstelle | VMnet1 | 172.22.10.40 | 2/4/80 | Pilotvorlage |
| 06 | [FILE01](Dienste.md#file01) | Dateiserver | VMnet1 | 172.22.10.30 | 2/4/80+40 | Lesen und Verweigern |
| 07 | [SQL01](Dienste.md#sql01) | SQL Server und gMSA | VMnet1 | 172.22.10.50 | 4/8/120 | Dienstidentität und Restore |
| 08 | [WS01](Clients.md#ws01) | Pilotclient | VMnet2 | 172.22.20.21 | 2/4/80 | LAPS, Zertifikat und SMB |
| 09 | [WS02](Clients.md#ws02) | Vergleichsclient | VMnet2 | 172.22.20.22 | 2/4/80 | GPO- und PKI-Grenzen |
| 10 | [WS03](Clients.md#ws03) | Supportclient | VMnet2 | 172.22.20.23 | 2/4/80 | Web- und Protokollprüfung |
| 11 | [SIEM01](Monitoring.md#siem01) | Wazuh | VMnet4 | 172.22.40.10 | 4/8/120 | Lokales Ereignis zentral finden |
| 12 | [WEB01](Web.md#web01) | HTTPS in der DMZ | VMnet5 | 172.22.50.10 | 2/2/32 | Erlaubte und gesperrte Quelle |
| 13 | [AUSWERT01](Uebungsnetz.md#auswert01) | Offline-Auswertung¹ | VMnet6 | 172.22.60.10 | 1/2/25 | Künstliche Ereignisse ordnen |
| 14 | [PROBE01](Uebungsnetz.md#probe01) | Offline-Referenz¹ | VMnet6 | 172.22.60.20 | 1/2/25 | Sollbild wiederherstellen |

¹ Beide Namen und Aufgaben sind ergänzte Offline-Beispiele. Adapter 7 von FW01 ist für VMnet6 reserviert und bleibt abgekoppelt. Auf VMnet8 bekommt FW01 nur im Wartungsfenster per DHCP eine Adresse. Alle anderen Maschinen besitzen genau einen Adapter.

![Topologie der 14 Gäste mit VMnet1 bis VMnet6 und Wartungs-NAT](Netzplan.svg)

*Abbildung · Die obere Verbindung führt bei Bedarf zur Paketversorgung. Nur die fünf durchgezogenen internen Wege enden an der Firewall. Der gestrichelte Bereich bleibt ohne Verbindung nach außen.*

### Passt das auf meinen Rechner?

Die Tabelle ergibt **30 virtuelle CPUs, 58 GiB Gast-RAM und 1.042 GiB nominelle Plattenkapazität** einschließlich der zweiten FILE01-Platte. Das sind Planwerte. Virtuelle CPUs teilen sich physische Rechenzeit. Bei dynamischen Platten steigt die Belegung im Betrieb. ISOs, Updates, Snapshots, Sicherung und Wiederherstellungskopien brauchen zusätzliche Kapazität. Sicherungen gehören auf unabhängigen Speicher.

| Sitzung | Gleichzeitig laufende Gäste | Gast-RAM | Was du dabei prüfen kannst |
| --- | --- | ---: | --- |
| Netz und Identität | FW01, DC01, DC02 | 12 GiB | DNS, Domäne und Replikation |
| Dateirechte | Vorige drei plus FILE01 und WS01 | 20 GiB | Anmeldung, Leserecht und Gegenprobe |
| Zertifikate | FW01, beide DCs, JUMP01, ADCS01, WS01, WS02 | 28 GiB | Pilot und Vergleich |
| Datenbank | FW01, beide DCs und SQL01 | 20 GiB | gMSA und lokaler Restore |
| Ereigniskette | FW01, beide DCs, WS01, WS03, SIEM01 und WEB01 | 30 GiB | Prozessstart, TLS, Sperrregel |
| Offline | AUSWERT01 und PROBE01 | 4 GiB | Ereigniszählung und Referenzvergleich |

Zum Gast-RAM kommen Host, VMware und Reserven. 32 GiB physischer RAM reichen damit nicht zuverlässig für die 30-GiB-Sitzung. Bei wenig Speicher zuerst [ohne VMs üben](README.md#simulation), danach kürzere Sitzungen planen. Die Tabelle gilt **nach** der Grundinstallation. Für Änderungen an den Richtlinien wird zusätzlich JUMP01 benötigt. Arbeitsspeicher, freie Plattenkapazität und Zeitabweichungen vor jeder Erweiterung prüfen.

<a name="baufolge"></a>

## In sechs Phasen aufbauen

```mermaid
flowchart TD
    A["1 · Workstation und FW01"] --> B["2 · DC01 und DC02"]
    B --> C["3 · Konten, JUMP01 und ADCS01"]
    B --> D["4 · FILE01 und SQL01"]
    C --> E["5 · WS01, WS02 und WS03"]
    D --> E
    E --> F["6 · SIEM01 und WEB01"]
    G["Getrennt · AUSWERT01 und PROBE01"] -. "Nur Prüfergebnisse" .-> H["Abnahme"]
    F --> H
```

*Leserichtung · Pfeile beschreiben die Reihenfolge der Arbeit. Der gestrichelte Pfeil steht für den manuellen Vergleich im Prüfbericht. Es gibt keine Netzverbindung aus dem Offline-Bereich.*

<a name="grundnetz"></a>

### 1 · VMware und Firewall

- [Medien und Workstation einrichten](VMware.md). Virtuelle Netze vor dem ersten Start anlegen. Hostadapter, DHCP und NAT einzeln prüfen.
- [FW01 installieren](Netzwerk.md#fw01). Die sieben Adapter zuordnen. Bevor du die Standardregeln einschränkst, die Konsole und den Verwaltungsweg vom Host prüfen.
- **Haltepunkt** · Verwechslungen zwischen dem Heimnetz und einem Laboradapter sind ausgeschlossen. Das Wartungs-NAT bleibt im Normalbetrieb getrennt. Es gibt keine Portweiterleitung.

<a name="domaene"></a>

### 2 · Identität und Namensauflösung

- [DC01](Identitaet.md#dc01) erstellt `firma.test`. Erst wenn die Dienstsuche und SYSVOL funktionieren, [DC02](Identitaet.md#dc02) hinzufügen.
- Replikation in beide Richtungen prüfen. Verzeichnis und DNS auf beiden Servern vergleichen. Zwei laufende Server allein belegen keine Redundanz.
- **Haltepunkt** · Systemstatus sichern. Für den SQL-Versuch jetzt bereits die [KDS-Voraussetzung](Dienste.md#sql01) prüfen. Die Wartezeit kann parallel zu den weiteren Übungen ablaufen.

<a name="zertifikate"></a>

### 3 · Verwaltung und PKI

- [OUs und Gruppen](Identitaet.md#konten) einrichten. Die Unter-OUs für Pilot, Vergleich und Support jetzt anlegen.
- [JUMP01](Identitaet.md#jump01) nach LaborAdmin aufnehmen und den Konsolenzugang vor der Anmeldebeschränkung testen.
- [ADCS01](Identitaet.md#adcs01) nach LaborServer aufnehmen, CA und Vorlage vorbereiten. In Abschnitt D pausieren, bis die Clients beigetreten sind.
- **Haltepunkt** · Die CA veröffentlicht nur die vorgesehene Vorlage. Die Gruppe für die automatische Registrierung ist noch leer.

<a name="freigabe"></a>

### 4 · Anwendungen bereitstellen

- [FILE01](Dienste.md#file01) und [SQL01](Dienste.md#sql01) in LaborServer aufnehmen. Freigabepfad und Datei vorbereiten. Den Kontenvergleich nach dem Clientbeitritt durchführen.
- Den Dienstkontenabruf auf SQL01 begrenzen. Die Datenbank auf derselben SQL-Server-Instanz unter einem zweiten Namen wiederherstellen.
- **Haltepunkt** · FILE01 zeigt die richtige ACL. SQL01 startet unter dem vorgesehenen Dienstkonto und die wiederhergestellte Datenbank enthält den Testdatensatz.

### 5 · Clientversuche durchführen

- [Windows-Grundinstallation und Zuordnung](Clients.md) für alle drei Arbeitsplätze abschließen. Erst dann auf WS01 den Datei- und den Zertifikatstest durchführen.
- [WS01](Clients.md#ws01) in Pilot, [WS02](Clients.md#ws02) in Vergleich und [WS03](Clients.md#ws03) in Support prüfen. Die Anmeldung an JUMP01 bleibt den zuständigen Administratoren vorbehalten.
- [Windows LAPS](Clients.md#laps) erst nach Sicherung und mit eindeutigem Pilotbereich aktivieren. Temporäre CA-Regeln entfernen.
- **Haltepunkt** · Datei, Zertifikat, Gruppenrichtlinien und Ablaufzeitpunkt lassen sich je Zielcomputer erklären. WEB01 und das Dashboard folgen jetzt.

<a name="wazuh"></a>
<a name="ausbau"></a>

### 6 · Ereignisse prüfen und den Aufbau wiederherstellen

- [SIEM01](Monitoring.md#siem01) installieren und den Pilotagenten registrieren. Die kurze Archivmessung erst starten, sobald die Testquellen bereit sind.
- [WEB01](Web.md#web01) in der DMZ einrichten. Den erlaubten Aufruf von WS03 und den blockierten Weg von WS01 mit der Firewall korrelieren. Archivmessung beenden.
- Unabhängig davon [AUSWERT01](Uebungsnetz.md#auswert01) und [PROBE01](Uebungsnetz.md#probe01) ohne Uplink prüfen. Die Namen stehen für zwei Lernaufgaben.
- **Haltepunkt** · Die [Prüfliste](Abnahme.md) enthält tatsächliche Beobachtungen, eigene Messzeiten und offen gebliebene Punkte. Ein fehlerfreier Start ersetzt keine Wiederherstellung.

## Normalbetrieb und kontrollierter Neustart

1. **Starten** · FW01 ohne Wartungsnetz, DC01 und DC02. DNS, Zeit und Replikation prüfen. Danach SIEM01 für die Aufzeichnung, die benötigten Dienste und zuletzt die jeweiligen Arbeitsplätze starten. JUMP01 nur zur Verwaltung einschalten.
2. **Beenden** · Messungen abschließen. Clients herunterfahren. Datenbanken sauber beenden und Anwendungsserver über das Gastbetriebssystem herunterfahren. SIEM01 erst nach den letzten Ereignissen, dann die beiden DCs nacheinander und zuletzt FW01 abschalten.
3. **Wiederherstellen** · Wiederherstellungsnetz vor dem Einschalten trennen. Zuerst Netzgrenze, danach Identität und DNS, dann CA, Anwendungsdaten und Arbeitsplätze prüfen. Die Wiederherstellung eines vollständigen AD-Forests erfordert ein gesondertes Verfahren. Nutze dafür die im [DC-Kapitel](Identitaet.md#dc02) verlinkte Herstelleranleitung.

[Zur Installation](VMware.md) · [Zur Abnahme](Abnahme.md) · [Zurück zum Einstieg](README.md)
