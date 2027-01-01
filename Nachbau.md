# Enterprise Security Lab mit VMware Workstation

**Projektstand** · Konzept für 14 virtuelle Maschinen. Der folgende Aufbau ist ein Übungsplan. Alle Adressen, Rollen und Testkonten sind Beispiele. Für die vollständige Installation und die Abnahme liegen keine Ergebnisse vor.

> **Ohne Installation einsteigen** · [Acht Situationen lokal simulieren](README.md#simulation). Die Simulation prüft die Auswertung. Für die folgenden Schritte brauchst du echte Test-VMs.

**Prüffrage** · Kann ein Mitarbeiter mit einem Laborkonto eine freigegebene Datei lesen und kann der Support den zugehörigen Anmeldevorgang im zentralen Ereignissystem nachvollziehen?

[Übersicht](README.md) · [Netzplan](Netzplan.svg) · [Grundnetz](#grundnetz) · [Domäne](#domaene) · [SMB](#freigabe) · [PKI](#zertifikate) · [Wazuh](#wazuh) · [Ausbau](#ausbau)

![Vorgesehene Netzsegmente, Maschinen und Grenzen](Netzplan.svg)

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

<a name="grundnetz"></a>

## 2. Die ersten drei VMs verbinden

**Beispieldimensionierung** · Für DC1 und FILE1 jeweils 2 vCPU, 4 GiB RAM und 60 GiB virtuelle Festplatte vorsehen. Für PC1 die Mindestanforderungen der ausgewählten Windows-Version beachten, etwa 2 vCPU, 4 GiB RAM und 80 GiB Speicher sowie die erforderlichen Firmware- und TPM-Einstellungen für Windows 11. Die Werte sind Startpunkte ohne gemessene Leistungsgarantie.

Im VMware-Assistenten für jeden Gast **Create a New Virtual Machine** wählen, ein eigenes Installationsmedium bereitstellen, Namen und Laufwerk vergeben und die Hardware vor dem ersten Start anpassen. Für die Bedienung über die grafischen Dialoge auf den Servern die Option mit Desktopdarstellung wählen. Die drei Maschinen einzeln installieren. Keine bereits eingerichteten Domänenmitglieder klonen.


1. Unter **VM Settings → Network Adapter → LAN Segments** ein Segment `LAB-BASIS` anlegen. Unter **LAN Segment** bei allen drei Gästen genau dieses Segment wählen. Keine zweite Karte, kein NAT und kein Bridged-Modus. Die Installation muss ohne Verbindung zum Heimnetz auskommen. Benötigte Pakete vorab bereitstellen.
2. DC1, FILE1 und PC1 mit genau einem Adapter an dieses Netz anschließen. Rechnernamen setzen, Tabellenadressen mit Präfix 24 statisch konfigurieren und Gateway vorerst leer lassen. DNS bei allen drei Gästen auf DC1 setzen. Uhrzeiten vergleichen. Nach Updates vor der Domäneneinrichtung eine ausgeschaltete Basiskopie jedes Gasts sichern.
Für die statische IPv4-Einrichtung in jedem Gast `ncpa.cpl` öffnen. Am Laboradapter **Eigenschaften → Internetprotokoll Version 4** wählen. Die vollständige Adresse aus der Tabelle, Subnetzmaske `255.255.255.0` und DNS `172.22.10.10` eintragen. Das Gateway bleibt im Grundnetz leer. Mit `Get-NetIPConfiguration` den aktiven Adapter vergleichen.

> **Kontrollpunkt** · Kein Gast darf eine unerwartete Standardroute oder eine Adresse vom Router des Heimnetzes besitzen. In dem Fall die VM herunterfahren und die Adapterzuordnung korrigieren.

<a name="domaene"></a>

## 3. Active Directory und DNS einrichten

1. Im Server-Manager auf DC1 **Rollen und Features hinzufügen → Active Directory-Domänendienste** mit Verwaltungstools installieren. Anschließend den Server zum Domänencontroller einer neuen Gesamtstruktur `firma.test` hochstufen. DNS mitinstallieren, Wiederherstellungskennwort sicher verwahren und neu starten.
2. Auf DC1 in **Active Directory-Benutzer und -Computer** eine OU `Labor` anlegen. Zwei gewöhnliche Benutzer `test-leser` und `test-gast` sowie die globale Sicherheitsgruppe `GG_Lesen` erstellen. Nur `test-leser` in die Gruppe aufnehmen. Keine Domänenadministration für die Testkonten.
3. Auf PC1 und FILE1 zuerst den DNS-Dienst prüfen. Danach über die Systemeigenschaften der Domäne `firma.test` beitreten, dafür ein berechtigtes Laborkonto verwenden und neu starten.

```powershell
Resolve-DnsName -Type SRV _ldap._tcp.dc._msdcs.firma.test -Server 172.22.10.10
Test-ComputerSecureChannel
whoami /groups
gpresult /r
```

Die SRV-Abfrage muss DC1 liefern. Die übrigen Befehle nach dem Beitritt auf PC1 ausführen. `Test-ComputerSecureChannel` muss dort True liefern. Bei einem Fehler zuerst DNS und Zeit prüfen.

Auf DC1 dafür `dsa.msc` öffnen. In der OU über **Neu → Gruppe** eine globale Sicherheitsgruppe erstellen. Über **Eigenschaften → Mitglieder → Hinzufügen** nur das Leserkonto aufnehmen. Bei den Konten die Anmeldenamen ausdrücklich auf die genannten Namen setzen. Nach dem Beitritt auf PC1 mit `test-leser@firma.test` anmelden. Das lokale Administratorkonto genügt für den Benutzervergleich nicht.

<details>
<summary><strong>Alternative für eine frische DC1-Installation mit PowerShell</strong></summary>

Nur auf dem neuen Laborserver mit gesetztem Namen, fester IP und lokalem Administratorkonto ausführen. Diesen Weg anstelle des Assistenten zur Erzeugung der Gesamtstruktur wählen. Der zweite Befehl erzeugt die neue Domäne und löst üblicherweise einen Neustart aus.

```powershell
Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools
Install-ADDSForest -DomainName 'firma.test' -DomainNetbiosName 'FIRMA' -InstallDns
```

Das Wiederherstellungskennwort am gesicherten Prompt eingeben. Nach dem Neustart mit `Get-ADDomain` und `Get-Service DNS,NTDS` prüfen. Danach mit der OU und den Konten in Schritt 2 fortfahren.

</details>

<a name="freigabe"></a>

## 4. Berechtigungen nachweisen

Auf FILE1 einen neuen Ordner `C:\Labor\Lesen` mit einer Textdatei `Probe.txt` anlegen. Als einzigen Text `LABOR-01` eintragen und die Datei als UTF-8 speichern. Über die erweiterte Freigabe als `Lesen` veröffentlichen. Auf Freigabeebene der Gruppe `GG_Lesen` Lesen geben. Auf NTFS-Ebene Lesen und Ausführen vergeben. Die effektiven Berechtigungen kontrollieren, breite geerbte Leserechte nur am neuen Testordner entfernen, SYSTEM und Administratoren behalten. Die Dateifreigabe in der Windows-Firewall nur für das Labornetz zulassen.

| Getrennte Anmeldung auf PC1 | Erwartung bei `\\FILE1\Lesen` |
| --- | --- |
| test-leser | Probe.txt lesbar, neue Datei kann nicht angelegt werden |
| test-gast | Zugriff verweigert |

Zwischen den Versuchen vollständig abmelden. Eine alte SMB-Sitzung kann sonst das Ergebnis verfälschen. Bei Abweichungen Gruppenmitgliedschaft, erneute Anmeldung, Freigabe und NTFS-Berechtigungen einzeln prüfen.

### Rechte mit zwei Konten kontrollieren

Auf FILE1 unter **Eigenschaften → Sicherheit → Erweitert → Effektiver Zugriff** jedes Konto einzeln auswählen. Anschließend auf PC1 die Datei zuerst mit dem Leserkonto und nach vollständiger Abmeldung mit dem Gastkonto über den Explorer öffnen. Für die Skriptvariante auf PC1 im lokalen Projektordner eine Windows PowerShell öffnen. Die zweite Zeile gehört in die neue Sitzung als Gast.

```powershell
.\Test-Labor.ps1 -Rolle Leser
.\Test-Labor.ps1 -Rolle Gast
```

Das [Skript](Test-Labor.ps1) setzt die Beispielnamen, Adressen und die Domäne exakt voraus. Falls eine lokale Richtlinie die Ausführung verhindert, die beschriebenen manuellen Prüfungen verwenden. Keine Ausführungsrichtlinie lockern. Falls der Vertrauensstellungstest mit fehlenden Rechten abbricht, den Kanal auf PC1 separat durch den Laboradministrator prüfen lassen. Den Dateitest weiter im Explorer unter dem jeweiligen Testkonto durchführen. Keine höheren Rechte an die Testkonten vergeben. Für den Schreibtest und die positive Gegenprobe das [Prüfprotokoll](Abnahme.md) verwenden.

<a name="zertifikate"></a>

## 5. Zertifikate für den Laborclient

1. CA1 als eigenen Mitgliedserver bereitstellen. Die Rolle **Active Directory Certificate Services** mit dem Rollendienst **Certification Authority** installieren. Im Assistenten für die interne Übung eine Enterprise-Stammzertifizierungsstelle mit eigenem Laborschlüssel einrichten. Die Vertrauenskette bleibt innerhalb des Labors.
2. Die Computervorlage duplizieren, Testvorlage benennen und nur einer Gruppe mit dem Computerkonto von PC1 die nötigen Lese- und Registrierungsrechte erteilen. Unter **Zertifikatvorlagen → Neu → Auszustellende Zertifikatvorlage** veröffentlichen. In `certlm.msc` auf PC1 unter Eigene Zertifikate ein neues Zertifikat anfordern. Aussteller, Name des Computers, Verwendungszweck und Gültigkeit kontrollieren.
Auf CA1 über `certtmpl.msc` die neue Vorlage kontrollieren. Auf PC1 `certlm.msc` als berechtigter Laboradministrator öffnen und **Eigene Zertifikate → Zertifikate → Alle Aufgaben → Neues Zertifikat anfordern** auswählen. Ist die Vorlage unsichtbar, zuerst Veröffentlichung, Lese- und Registrierungsrecht sowie die aktuelle Computermitgliedschaft prüfen. Die CA des Labors ausschließlich innerhalb der Testgäste verwenden.

<a name="wazuh"></a>

## 6. Eine Anmeldung lokal und in Wazuh wiederfinden

1. LOG1 für die kleine All-in-one-Variante mit 4 vCPU, 8 GB RAM und 120 GB Speicher vorbereiten. Die [Wazuh-Schnellinstallation](https://documentation.wazuh.com/current/quickstart.html) zur gewählten Version verwenden. Pakete vorab beschaffen oder während der Installation nur LOG1 einen vorübergehenden kontrollierten Ausgang geben. Zusätzlichen Adapter anschließend trennen. Dashboard-Zugangsdaten schützen und Zertifikat prüfen.
2. Im Wazuh-Dashboard **Deploy new agent** öffnen, Windows auswählen und die Laboradresse von LOG1 eintragen. Das zur installierten Version erzeugte Paket auf PC1 installieren und den Dienst starten. Nur die in dieser Version benötigten Registrierungs- und Ereignisports von PC1 zu LOG1 freigeben. Den Status **Active** prüfen.
3. Auf PC1 erfolgreiche Anmeldungen in der erweiterten Überwachungsrichtlinie aktivieren und im Agenten den Ereigniskanal **Security** kontrollieren. Für den Test die Erfassung erfolgreicher Anmeldungen sicherstellen. Bei Verwendung eines reinen Alarmindexes kann ein normales Ereignis unterhalb der Alarmschwelle bleiben. In diesem Fall vor der Übung das Ereignisarchiv und seine Indexierung gezielt für die Testumgebung einrichten.
4. Als `test-leser` an PC1 anmelden, Ort und Uhrzeit notieren. Lokal in der Ereignisanzeige **Windows-Protokolle → Sicherheit** auf Ereignis 4624 und die interaktive Anmeldung eingrenzen. Zentral denselben Computer, Benutzer, Ereignistyp und Zeitpunkt suchen. Ein verbundener Agent allein beweist die Übernahme der Anmeldung noch nicht.

Für den lokalen Nachweis innerhalb der letzten 15 Minuten auf PC1 als berechtigter Protokollleser ausführen. Den Benutzer zuerst interaktiv an der VM-Konsole anmelden. Bei Remote Desktop sind andere Anmeldetypen zu erwarten.

```powershell
$filter = @{
    LogName = 'Security'
    Id = 4624
    StartTime = (Get-Date).AddMinutes(-15)
}
Get-WinEvent -FilterHashtable $filter | ForEach-Object {
    $eventXml = [xml]$_.ToXml()
    $felder = @{}
    foreach ($eintrag in $eventXml.Event.EventData.Data) {
        $felder[$eintrag.Name] = $eintrag.InnerText
    }
    if ($felder.LogonType -eq '2' -and $felder.TargetUserName -eq 'test-leser') {
        [pscustomobject]@{
            Zeitpunkt = $_.TimeCreated
            Ereignis = $_.Id
            Rechner = $_.MachineName
            Typ = $felder.LogonType
        }
    }
}
```

Wenn kein Treffer erscheint, Zeitfenster und lokale Überwachungsrichtlinie prüfen. In Wazuh dasselbe Zeitfenster und PC1 als Quelle wählen. Die im Ereignis verfügbaren Felder für die Windows-Ereignis-ID und den Anmeldetyp auswählen. Für die Abnahme den lokalen Zeitpunkt mit dem zentralen Treffer einschließlich Zeitzone vergleichen.

[Microsoft Ereignis 4624](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4624) · [Windows-Ereigniskanäle in Wazuh](https://documentation.wazuh.com/current/user-manual/capabilities/log-data-collection/configuring-log-collection/configuration.html)

<a name="ausbau"></a>

## 7. Segmentierung und Rückbau

Erst nach erfolgreichem Grundtest weitere getrennte virtuelle Netze mit den Präfixen 20, 30 und 40 aus der Tabelle erstellen. GW1 erhält pro Netz genau einen Adapter mit der jeweiligen .1 als Gateway. Für die Basisgäste jetzt das Gateway setzen. Die Verbindungen zwischen den Bereichen zunächst sperren. Danach freigegebene Wege einzeln dokumentieren, beispielsweise PC2 zu WEB1 über HTTPS und APP1 zu DB1 über den gewählten Datenbankport. Die beiden Übungsmaschinen in Segment 50 erhalten **keinen** Adapter an GW1. Für Domänenbeitritte über Segmentgrenzen die vollständigen AD-Dienstanforderungen separat prüfen.

### In welcher Reihenfolge kommen die weiteren VMs hinzu?

1. **ADMIN1 und DC2** · ADMIN1 als normalen Mitgliedsrechner einbinden. Auf DC2 die AD-DS-Rolle installieren und im Assistenten **Domänencontroller zu einer vorhandenen Domäne hinzufügen** wählen. Die vorhandene Domäne auswählen. Danach auf DC1 `repadmin /replsummary` prüfen. **Keine zweite Gesamtstruktur** für denselben Namen anlegen.
2. **GW1 und PC2** · Drei weitere LAN-Segmente für Clients, Anwendungen und Web anlegen. GW1 erhält vier Adapter, je einen pro verbundenem Netz. Die .1-Adresse des jeweiligen Netzes wird zum Gateway. Auf der Firewall zunächst segmentübergreifende Verbindungen sperren. Lokale Verwaltung nur von ADMIN1 erlauben. Die [Microsoft-Dienstanforderungen](https://learn.microsoft.com/troubleshoot/windows-server/active-directory/config-firewall-for-ad-domains-and-trusts) für PC2 gezielt zu DC1 und DC2 freigeben, bevor PC2 beitritt.
3. **WEB1, APP1 und DB1** · Erst die Dienste im eigenen Segment lokal prüfen. Dann PC2 ausschließlich zum vorgesehenen HTTPS-Dienst von WEB1 freigeben. WEB1 erhält nur die benötigte Verbindung zu APP1. APP1 und DB1 sind im gleichen Segment. Den Datenbankzugriff daher auf DB1 selbst auf die IP von APP1 beschränken.
4. **Übungsclient und Testserver** · Eigenes LAN-Segment mit nur diesen zwei Adaptern erstellen. Keinen weiteren Adapter an GW1, keinen Hostadapter und keine Standardroute hinzufügen. Die Windows- oder Linux-Netzkonfiguration beider Systeme mit der VMware-Zuordnung abgleichen.

[Abnahmeprotokoll öffnen](Abnahme.md)

| Prüfung | Soll | Ist / Beleg |
| --- | --- | --- |
| DNS und Beitritt | DC1 per SRV, sichere Domänenverbindung | offen |
| Lesen und Schreiben | genau die angeforderten Rechte | offen |
| Zertifikat | gültig für PC1, erwarteter Aussteller | offen |
| Anmeldung | lokaler und zentraler Datensatz passen zusammen | offen |
| Trennung | keine Verbindung vom Übungsnetz zu FILE1 | offen |

Nach der Übung VMs herunterfahren, temporäre Netzwerkadapter und Testfreigaben entfernen. Für die Wiederholung nur isolierte Kopien verwenden. Bei älteren Client-Snapshots die Domänenvertrauensstellung neu prüfen. Einen Domänencontroller nicht einzeln auf einen beliebigen alten Snapshot zurücksetzen.

[Microsoft AD DS](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/deploy/install-active-directory-domain-services--level-100-) · [AD CS](https://learn.microsoft.com/en-us/windows-server/networking/core-network-guide/cncg/server-certs/install-the-certification-authority) · [Wazuh Ereigniskanäle](https://documentation.wazuh.com/current/user-manual/reference/ossec-conf/localfile.html)
