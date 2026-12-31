# Enterprise Security Lab mit VMware Workstation

**Projektstand** · Konzept für 14 virtuelle Maschinen. Der folgende Aufbau ist ein Übungsplan. Alle Adressen, Rollen und Testkonten sind Beispiele. Für die vollständige Installation und die Abnahme liegen keine Ergebnisse vor.

**Prüffrage** · Kann ein Mitarbeiter mit einem Laborkonto eine freigegebene Datei lesen und kann der Support den zugehörigen Anmeldevorgang im zentralen Ereignissystem nachvollziehen?

## 1. In Etappen planen

Für den Start reichen drei VMs und ein isoliertes virtuelles Netzwerk. Benötigt werden ein Rechner mit Hardwarevirtualisierung, VMware Workstation, lizenzierte oder gültige Evaluierungsversionen von Windows Server und Windows Pro oder Enterprise sowie ein von Wazuh unterstütztes Linux. Für die ersten drei Maschinen etwa 12 GiB Gast-RAM, für den Monitoring-Server weitere 8 GiB und zusätzlich genügend Arbeitsspeicher für den Host berücksichtigen.

| IDs | Rolle | Beispieladresse | Etappe |
| --- | --- | --- | --- |
| 01 | DC1 · Active Directory und DNS | 172.22.10.10 | Basis |
| 02 | PC1 · Testbenutzer | 172.22.10.21 | Basis |
| 03 | FILE1 · Dateifreigabe | 172.22.10.30 | Basis |
| 04 | CA1 · Zertifizierungsstelle | 172.22.10.40 | Zertifikate |
| 05 | LOG1 · Wazuh | 172.22.10.50 | Monitoring |
| 06 | ADMIN1 · Administration | 172.22.10.60 | Ausbau |
| 07 | GW1 · virtuelle Firewall | je Netz .1 | Segmentierung |
| 08 | DC2 · weiterer Domänencontroller | 172.22.10.11 | Replikation |
| 09 | PC2 · zweiter Client | 172.22.20.22 | Clientnetz |
| 10 | DB1 · Testdatenbank | 172.22.30.10 | Anwendungsnetz |
| 11 | APP1 · Anwendung | 172.22.30.20 | Anwendungsnetz |
| 12 | WEB1 · Weboberfläche | 172.22.40.10 | Webnetz |
| 13–14 | Übungsclient und Testserver | 172.22.50.10 und .20 | vollständig getrennt |

## 2. Die ersten drei VMs verbinden

1. Im **Virtual Network Editor** ein freies benutzerdefiniertes Host-only-Netz anlegen. Subnetz `172.22.10.0/24`, VMware-DHCP deaktiviert, keine Bridge ins Heimnetz. Den virtuellen Hostadapter für vollständige Trennung abschalten. Alternativ ein **LAN Segment** ohne Hostanschluss verwenden. Für die Ersteinrichtung Betriebssysteme und Installationspakete vorher bereitstellen.
2. DC1, FILE1 und PC1 mit genau einem Adapter an dieses Netz anschließen. Rechnernamen setzen, Tabellenadressen mit Präfix 24 statisch konfigurieren und Gateway vorerst leer lassen. DNS bei allen drei Gästen auf DC1 setzen. Uhrzeiten vergleichen. Nach Updates vor der Domäneneinrichtung eine ausgeschaltete Basiskopie jedes Gasts sichern.
3. Im Server-Manager auf DC1 **Rollen und Features hinzufügen → Active Directory-Domänendienste** mit Verwaltungstools installieren. Anschließend den Server zum Domänencontroller einer neuen Gesamtstruktur `firma.test` hochstufen. DNS mitinstallieren, Wiederherstellungskennwort sicher verwahren und neu starten.
4. Auf DC1 in **Active Directory-Benutzer und -Computer** eine OU `Labor` anlegen. Zwei gewöhnliche Benutzer `test-leser` und `test-gast` sowie die globale Sicherheitsgruppe `GG_Lesen` erstellen. Nur `test-leser` in die Gruppe aufnehmen. Keine Domänenadministration für die Testkonten.
5. Auf PC1 und FILE1 zuerst den DNS-Dienst prüfen. Danach über die Systemeigenschaften der Domäne `firma.test` beitreten, dafür ein berechtigtes Laborkonto verwenden und neu starten.

```powershell
Resolve-DnsName -Type SRV _ldap._tcp.dc._msdcs.firma.test -Server 172.22.10.10
Test-ComputerSecureChannel
whoami /groups
gpresult /r
```

Die SRV-Abfrage muss DC1 liefern. Die übrigen Befehle nach dem Beitritt auf PC1 ausführen. `Test-ComputerSecureChannel` muss dort True liefern. Bei einem Fehler zuerst DNS und Zeit prüfen.

## 3. Berechtigungen nachweisen

Auf FILE1 einen neuen Ordner `C:\Labor\Lesen` mit einer harmlosen Datei `Probe.txt` anlegen. Über die erweiterte Freigabe als `Lesen` veröffentlichen. Auf Freigabeebene der Gruppe `GG_Lesen` Lesen geben. Auf NTFS-Ebene Lesen und Ausführen vergeben. Die effektiven Berechtigungen kontrollieren, breite geerbte Leserechte nur am neuen Testordner entfernen, SYSTEM und Administratoren behalten. Die Dateifreigabe in der Windows-Firewall nur für das Labornetz zulassen.

| Getrennte Anmeldung auf PC1 | Erwartung bei `\\FILE1\Lesen` |
| --- | --- |
| test-leser | Probe.txt lesbar, neue Datei kann nicht angelegt werden |
| test-gast | Zugriff verweigert |

Zwischen den Versuchen vollständig abmelden. Eine alte SMB-Sitzung kann sonst das Ergebnis verfälschen. Bei Abweichungen Gruppenmitgliedschaft, erneute Anmeldung, Freigabe und NTFS-Berechtigungen einzeln prüfen.

## 4. Zertifikate und zentrale Protokolle

1. CA1 als eigenen Mitgliedserver bereitstellen. Die Rolle **Active Directory Certificate Services** mit dem Rollendienst **Certification Authority** installieren. Im Assistenten für die interne Übung eine Enterprise-Stammzertifizierungsstelle mit eigenem Laborschlüssel einrichten. Die Vertrauenskette bleibt innerhalb des Labors.
2. Die Computervorlage duplizieren, Testvorlage benennen und nur einer Gruppe mit dem Computerkonto von PC1 die nötigen Lese- und Registrierungsrechte erteilen. Unter **Zertifikatvorlagen → Neu → Auszustellende Zertifikatvorlage** veröffentlichen. In `certlm.msc` auf PC1 unter Eigene Zertifikate ein neues Zertifikat anfordern. Aussteller, Name des Computers, Verwendungszweck und Gültigkeit kontrollieren.
3. LOG1 für die kleine All-in-one-Variante mit 4 vCPU, 8 GB RAM und 120 GB Speicher vorbereiten. Die [Wazuh-Schnellinstallation](https://documentation.wazuh.com/current/quickstart.html) zur gewählten Version verwenden. Pakete vorab beschaffen oder während der Installation nur LOG1 einen vorübergehenden kontrollierten Ausgang geben. Zusätzlichen Adapter anschließend trennen. Dashboard-Zugangsdaten schützen und Zertifikat prüfen.
4. Im Wazuh-Dashboard **Deploy new agent** öffnen, Windows auswählen und die Laboradresse von LOG1 eintragen. Das zur installierten Version erzeugte Paket auf PC1 installieren und den Dienst starten. Nur die in dieser Version benötigten Registrierungs- und Ereignisports von PC1 zu LOG1 freigeben. Den Status **Active** prüfen.
5. Auf PC1 erfolgreiche Anmeldungen in der erweiterten Überwachungsrichtlinie aktivieren und im Agenten den Ereigniskanal **Security** kontrollieren. Für den Test die Erfassung erfolgreicher Anmeldungen sicherstellen. Bei Verwendung eines reinen Alarmindexes kann ein normales Ereignis unterhalb der Alarmschwelle bleiben. In diesem Fall vor der Übung das Ereignisarchiv und seine Indexierung gezielt für die Testumgebung einrichten.
6. Als `test-leser` an PC1 anmelden, Ort und Uhrzeit notieren. Lokal in der Ereignisanzeige **Windows-Protokolle → Sicherheit** auf Ereignis 4624 und die interaktive Anmeldung eingrenzen. Zentral denselben Computer, Benutzer, Ereignistyp und Zeitpunkt suchen. Ein verbundener Agent allein beweist die Übernahme der Anmeldung noch nicht.

## 5. Segmentierung und Rückbau

Erst nach erfolgreichem Grundtest weitere getrennte virtuelle Netze mit den Präfixen 20, 30 und 40 aus der Tabelle erstellen. GW1 erhält pro Netz genau einen Adapter mit der jeweiligen .1 als Gateway. Für die Basisgäste jetzt das Gateway setzen. Die Verbindungen zwischen den Bereichen zunächst sperren. Danach freigegebene Wege einzeln dokumentieren, beispielsweise PC2 zu WEB1 über HTTPS und APP1 zu DB1 über den gewählten Datenbankport. Die beiden Übungsmaschinen in Segment 50 erhalten **keinen** Adapter an GW1. Für Domänenbeitritte über Segmentgrenzen die vollständigen AD-Dienstanforderungen separat prüfen.

| Prüfung | Soll | Ist / Beleg |
| --- | --- | --- |
| DNS und Beitritt | DC1 per SRV, sichere Domänenverbindung | offen |
| Lesen und Schreiben | genau die angeforderten Rechte | offen |
| Zertifikat | gültig für PC1, erwarteter Aussteller | offen |
| Anmeldung | lokaler und zentraler Datensatz passen zusammen | offen |
| Trennung | keine Verbindung vom Übungsnetz zu FILE1 | offen |

Nach der Übung VMs herunterfahren, temporäre Netzwerkadapter und Testfreigaben entfernen. Für die Wiederholung nur isolierte Kopien verwenden. Bei älteren Client-Snapshots die Domänenvertrauensstellung neu prüfen. Einen Domänencontroller nicht einzeln auf einen beliebigen alten Snapshot zurücksetzen.

[Microsoft AD DS](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/deploy/install-active-directory-domain-services--level-100-) · [AD CS](https://learn.microsoft.com/en-us/windows-server/networking/core-network-guide/cncg/server-certs/install-the-certification-authority) · [Wazuh Ereigniskanäle](https://documentation.wazuh.com/current/user-manual/reference/ossec-conf/localfile.html)
