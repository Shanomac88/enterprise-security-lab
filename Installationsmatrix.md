# Security Lab · Installationsmatrix und Aufbaukontrolle

Der [Bauplan](Nachbau.md) beschreibt die Rollen und die Reihenfolge. Diese Seite dient beim Anlegen der Gäste als Arbeitsblatt. Sie verbindet Installationsmedium, Anschluss, Abhängigkeit und den ersten sinnvollen Test. Die Angaben gehören zum **öffentlichen defensiven Nachbau**. Die Adresstabelle des Original-Guides enthält 14 Endsysteme und eine eigene Firewall. Der [Quellenabgleich](Nachbau.md#quellen) erklärt diese Zählung und führt auch die drei historischen Übungsrollen auf.

## Vor dem Anlegen der ersten VM

1. Lies die [Workstation-Voraussetzungen](VMware.md). Halte passende, rechtmäßig verfügbare Installationsmedien bereit. Plane genügend Speicherplatz für die produktionsferne Übung und zusätzliche Sicherungskopien. Windows Server und Windows 11 sind unterschiedliche Medien.
2. Lege die virtuellen Netze an. Gleiche in der Darstellung unten Segmentnamen und Zweck ab. Verwende für die genauen VMnet-Zuordnungen und Adressen den [Netzplan](Netzplan.svg) und die [Adapterzuordnung](Netzwerk.md#fw01). Beim Übungsnetz bleiben Hostadapter, Uplink und Firewall-Verbindung getrennt.
3. Lege pro Gast einen Ordner an. Verwende die Namen aus der Matrix. Trage Adresse, Adapter und Festplatten vor dem ersten Start aus dem [Inventar](Nachbau.md#inventar) ein. Setze unterschiedliche Laboranmeldungen und sichere sie außerhalb dieser Anleitung.
4. Installiere und prüfe eine Phase vollständig, bevor du den nächsten Gast hinzunimmst. Beim ersten Dateitest reichen Firewall, beide DCs, FILE01 und WS01. JUMP01 kommt bei Bedarf für die getrennte Verwaltung hinzu.

```mermaid
flowchart TD
  FW[FW01 und virtuelle Netze] --> DC[DC01 und DC02: Identität und Namensauflösung]
  DC --> AD[Verwaltung und Zertifikate: JUMP01 und ADCS01]
  DC --> APP[Anwendungen: FILE01 und SQL01]
  AD --> WS[Arbeitsplätze: WS01, WS02, WS03]
  APP --> WS
  WS --> LOG[Messung: SIEM01 und WEB01]
  ISO[AUSWERT01 und PROBE01: getrennte Offline-Übungen]
  LOG --> CHECK[Abnahme und Wiederanlauf]
  ISO -. nur Prüfergebnis .-> CHECK
```

*Die Pfeile zeigen, welche Einrichtung als Nächstes folgt. Netzwerkverbindungen stehen im separaten Netzplan.*

## Die 14 Gäste einzeln vorbereiten

| Gast | Betriebssystem oder Medium | Rolle und Anschluss | Womit du beginnst und was du kontrollierst |
| --- | --- | --- | --- |
| **FW01** | OPNsense-Installationsmedium | Router und Firewall zwischen den Labornetzen. VMnet8 für Wartung, VMnet1 bis 5 für Server, Clients, Verwaltung, Protokolle und DMZ. Reserve getrennt. | Erst die Adapter anhand ihrer MAC-Adressen zuordnen. Danach eine Verbindung von der erlaubten Quelle und eine Sperre mit der dazugehörigen Live-Log-Zeile belegen. [FW01](Netzwerk.md#fw01) |
| **DC01** | Windows Server 2022 | Erstes Active Directory und DNS, VMnet1. | Statische Adresse und Uhrzeit prüfen. Nach der Hochstufung die Zone, den SRV-Eintrag und SYSVOL kontrollieren. [DC01](Identitaet.md#dc01) |
| **DC02** | Windows Server 2022 | Zweiter DC und DNS, VMnet1. | Mit DC01 als DNS aufsetzen. Nach der Hochstufung gezielt beide DNS-Adressen abfragen und Replikation in beide Richtungen prüfen. [DC02](Identitaet.md#dc02) |
| **JUMP01** | Windows 11 mit domänenfähiger Edition | Getrennte Verwaltung, VMnet3. | Mit dem vorgesehenen Administratorkonto anmelden. RSAT-Abfragen ausführen und prüfen, dass der Testleser hier keine privilegierte Sitzung bekommt. [JUMP01](Identitaet.md#jump01) |
| **ADCS01** | Windows Server 2022 | Zertifizierungsstelle, VMnet1. | Erst der Domäne beitreten. Pilotvorlage veröffentlichen und die erfolgreiche Beantragung auf WS01 mit der verweigerten Beantragung auf WS02 vergleichen. [ADCS01](Identitaet.md#adcs01) |
| **FILE01** | Windows Server 2022 | Dateifreigabe und getrenntes Datenlaufwerk, VMnet1. | System- und Datenplatte vor dem Start prüfen. Danach dieselbe Datei mit Leser und Gast öffnen. Die gesicherte Datei an einem zweiten Ort vergleichen. [FILE01](Dienste.md#file01) |
| **SQL01** | Windows Server 2022 und SQL Server Developer | Datenbank mit verwaltetem Dienstkonto, VMnet1. | KDS und gMSA nach Anleitung vorbereiten. Nach Neustart Dienstkonto und Start prüfen. Einen Testdatensatz in eine zweite Datenbank zurückspielen. [SQL01](Dienste.md#sql01) |
| **WS01** | Windows 11 mit domänenfähiger Edition | Pilotclient, VMnet2. | Eine neue lokale VM erstellen und erst nach geprüftem DNS beitreten. LAPS, Zertifikat und Datei-Lesetest nacheinander durchführen. [WS01](Clients.md#ws01) |
| **WS02** | Windows 11 mit domänenfähiger Edition | Vergleichsclient, VMnet2. | Gleiche Grundbedingungen wie WS01 herstellen. Den Unterschied bei Pilotgruppe, Richtlinie und Zertifikatsantrag am Vergleichsgerät prüfen. [WS02](Clients.md#ws02) |
| **WS03** | Windows 11 mit domänenfähiger Edition | Supportclient, VMnet2. | Den erlaubten HTTPS-Zugriff zum Webdienst anhand der Statusdatei prüfen. Dashboard-Rechte separat kontrollieren. [WS03](Clients.md#ws03) |
| **SIEM01** | Ubuntu Server 24.04 LTS | Wazuh und zentrale Protokolle, VMnet4. | Erst die zentrale Instanz prüfen. Danach WS01 registrieren und ein harmloses Ereignis über seinen Zeitstempel im zentralen Archiv wiederfinden. [SIEM01](Monitoring.md#siem01) |
| **WEB01** | Ubuntu Server 24.04 LTS | HTTPS-Testziel, VMnet5. | nginx lokal prüfen, dann aus VMnet2 mit zugelassener und gesperrter Quelle vergleichen. Nur die vorgesehene Testseite ausliefern. [WEB01](Web.md#web01) |
| **AUSWERT01** | Ubuntu Server 24.04 LTS | Offline-Auswertung, VMnet6. | Ohne Standardroute starten. Vier künstliche Zeilen in drei eindeutige Vorgänge überführen. [AUSWERT01](Uebungsnetz.md#auswert01) |
| **PROBE01** | Ubuntu Server 24.04 LTS | Prüfsumme und Dateiwiederherstellung, VMnet6. | Ohne Standardroute starten. Eine absichtliche Abweichung erkennen und Stand A aus der Referenz an einen separaten Zielort kopieren. [PROBE01](Uebungsnetz.md#probe01) |

## Den ersten Fehler am richtigen Punkt suchen

| Beobachtung | Prüfe als Nächstes | Erst danach weiter zu |
| --- | --- | --- |
| Ein Gast bekommt keine erwartete Adresse. | VMnet, verbundener Adapter, statische Konfiguration und Netzmaske. Bei der Firewall die Zuordnung mit der MAC-Adresse vergleichen. | Routing und Firewallregeln |
| Anfragen an DC01 scheitern, der Gast ist gestartet. | Den eingetragenen DNS-Server und den SRV-Eintrag explizit prüfen. Erst dann Zeitabgleich und sicheren Domänenkanal ansehen. | Domänenbeitritt oder Anmeldung |
| Anmeldung klappt, die Datei öffnet nicht. | Namensauflösung und TCP 445 zu FILE01 getrennt testen. Danach Share- und NTFS-Rechte mit separaten Logons vergleichen. | Zugriffskontrolle |
| Das Ereignis ist lokal sichtbar, zentral fehlt es. | Zeitbereich, Agentregistrierung und die vorgesehene Freigabe am Sender und Empfänger prüfen. | Zuordnung in Wazuh |
| Der Dienst ist nach einem Neustart verfügbar. | Bei einer Wiederherstellungsprüfung zusätzlich eine echte Testkopie aus der Sicherung starten oder den Datensatz separat zurückholen. | Ergebnis und Wiederanlauf dokumentieren |

Halte je Gast Datum, Softwareversion, erwarteten Befund und tatsächliche Beobachtung fest. Wiederhole eine Positiv- und Gegenprobe mit neuen Verbindungen. Sichere Daten und Serverkonfiguration abhängig von der Rolle. Die [Abnahmeliste](Abnahme.md) und die einzelnen Kapitel beschreiben, welcher Wiederherstellungsweg für den jeweiligen Dienst gilt.

[Übersicht](README.md) · [Inventar](Nachbau.md#inventar) · [Abnahme](Abnahme.md)
