# 06 · Ein Ereignis von WS01 bis SIEM01 verfolgen

[Übersicht](README.md) · [FW01](Netzwerk.md) · [WS01 und WS03](Clients.md) · [Abnahme](Abnahme.md)

<a name="siem01"></a>

## SIEM01 · Wazuh als Einzelknoten

**Aufgabe** · Ein harmloser Programmstart soll auf dem Windows-Client und in der zentralen Ereignissammlung wiederzufinden sein. Eine protokollierte Sperre auf FW01 liefert eine zweite, unabhängige Quelle. Hier sind ausschließlich **Sollbefunde** beschrieben.

| Merkmal | Nachbau |
| --- | --- |
| Gast | Ubuntu Server 24.04 LTS, 4 vCPU, 8 GiB RAM, 120 GiB, VMnet4 |
| Netzwerk | 172.22.40.10/24, Gateway 172.22.40.1, kein Domänenbeitritt |
| Zentrale Komponenten | Wazuh Server, Indexer und Dashboard auf demselben Gast, Filebeat zur Weiterleitung |
| Pilot | WS01 mit Wazuh-Agent und Microsoft Sysmon |
| Beobachtung | WS03 mit schreibgeschützter Dashboard-Rolle |
| Zeitbasis | Uhr und Zeitzone auf FW01, WS01 und SIEM01 vor dem Test abgleichen. Protokollzeiten in UTC vergleichen. |

```mermaid
flowchart TD
    A["WS01 · Programmstart"] --> B["Sysmon Operational · Ereignis 1"]
    C["WS01 · Anmeldung"] --> D["Security · Ereignis 4624"]
    B --> E["Wazuh-Agent"]
    D --> E
    E -->|"TCP 1514"| F["SIEM01 · Manager"]
    G["FW01 · Sperrregel"] -->|"UDP 514 im LOG-Netz"| F
    F --> H["Zeitweiliges Ereignisarchiv"]
    F --> I["Regeltreffer mit Alarmstufe"]
    I --> J["Filebeat und Indexer"]
    J --> K["Dashboard"]
    L["WS03 · Lesekonto"] -->|"HTTPS 443"| K
```

*Abbildung · Der Manager kann ein Ereignis empfangen, obwohl im Dashboard kein Alarm erscheint. Das Archiv ist im Versuch eine zusätzliche Prüfstelle.*

### 1 · Betriebssystem und Netzwerk vorbereiten

1. Folge der [Ubuntu-Grundinstallation](VMware.md). Lege einen lokalen Betreiber mit sudo-Rechten an. Setze den Namen `siem01`. Verwende die VM-Konsole. Die statische Adresse darf sich nach der Zertifikatserstellung nicht mehr ändern.
2. Prüfe mit `ip -br address`, `ip route`, `timedatectl`, `free -h` und `df -h /` die Adresse, Standardroute, Uhr und Ressourcen. Aktiviere das begrenzte Wartungsfenster zum Paketbezug. Erlaube einen dafür freigegebenen Resolver. Stelle keinen dauerhaften Zugriff auf das Servernetz her.
3. Auf der neuen Maschine vor dem Dienststart die Gastfirewall einrichten. Die Regeln gelten für einen frischen Gast mit Konsolenzugriff. Prüfe zuerst `sudo ufw status verbose` und mögliche bereits vorhandene Regeln. Der Installer benötigt funktionierende lokale Verbindungen.

```bash
sudo apt update
sudo apt install ca-certificates curl ufw jq
sudo ufw default deny incoming
sudo ufw allow from 172.22.20.21 to 172.22.40.10 port 1514 proto tcp
sudo ufw allow from 172.22.20.21 to 172.22.40.10 port 1515 proto tcp
sudo ufw allow from 172.22.20.23 to 172.22.40.10 port 443 proto tcp
sudo ufw allow from 172.22.40.1 to 172.22.40.10 port 514 proto udp
sudo ufw enable
sudo ufw status numbered
```

4. Auf FW01 die korrespondierenden CLIENT-Regeln kontrollieren. TCP 1515 gilt nur für die Anmeldung des Agenten und wird später geschlossen. Für den Indexer, die Verwaltungs-API und die Clusterkommunikation gibt es keine Freigabe aus anderen Netzen. Auch weitere Gäste im LOG-Netz sollen keinen Zugriff erhalten.

### 2 · Wazuh mit definierter Versionslinie installieren

Für dieses Beispiel gilt die [Anleitung zur Version 4.14](https://documentation.wazuh.com/4.14/quickstart.html). Das Skript bezieht die verfügbare Wartungsversion dieser Reihe. Vor der Installation den Unterstützungsstand, die Plattform und Sicherheitsaktualisierungen prüfen. Halte die tatsächlich installierten Paketversionen fest. Verwende durchgehend die passende Dokumentation zu deiner Version.

1. Wähle auf SIEM01 einen neuen privaten Arbeitsordner. Lade den Installationsassistenten über HTTPS vom Hersteller. Vergleiche Adresse und Installationsoptionen mit dem Quickstart. Prüfe den Inhalt und vorhandene Integritätsnachweise, bevor du mit erhöhten Rechten fortfährst.

```bash
umask 077
mkdir -m 700 ~/wazuh-labor
cd ~/wazuh-labor
curl --fail --show-error --location --proto '=https' --proto-redir '=https' -o wazuh-install.sh https://packages.wazuh.com/4.14/wazuh-install.sh
sha256sum wazuh-install.sh
less wazuh-install.sh
```

2. Nur auf der leeren Laborinstanz den Assistenten ausführen. Die Ausgabe enthält Zugangsdaten. Konsole nicht aufzeichnen. Lege die benötigten Informationen im geschützten Labortresor ab. Auch das vom Assistenten erstellte Archiv enthält vertrauliches Material.

```bash
sudo bash ./wazuh-install.sh -a
```

3. Bei erfolgreichem Abschluss die vier Dienste und die Paketstände prüfen. Bei einem Fehler den ersten fehlschlagenden Dienst im lokalen Journal untersuchen. Nicht mit Optionen zur erzwungenen Neuinstallation fortfahren.

```bash
systemctl is-active wazuh-indexer wazuh-manager filebeat wazuh-dashboard
dpkg-query -W wazuh-indexer wazuh-manager filebeat wazuh-dashboard
sudo ss -lntup
sudo /var/ossec/bin/wazuh-control status
sudo filebeat test output
```

4. Vier aktive Dienste, ein erreichbarer Indexer und ein HTTPS-Listener sind der erste Prüfpunkt. Die Installation benötigt weitere Ressourcen beim ersten Start. Beobachte freien Speicherplatz und RAM, bevor du weitere Agenten planst. Nach erfolgreicher Bereitstellung den Paketweg wieder schließen. Updates koordiniert und mit vorheriger Sicherung vornehmen.

### 3 · Dashboard sicher für die Beobachtung bereitstellen

Auf SIEM01 die tatsächlichen Pfade zu `server.ssl.certificate` und `server.ssl.key` in `/etc/wazuh-dashboard/opensearch_dashboards.yml` kontrollieren. Prüfe mit `openssl x509 -in` und dem **öffentlichen Zertifikatspfad**, gefolgt von `-noout -issuer -dates -ext subjectAltName -fingerprint -sha256`, welche Identität das Dashboard präsentiert.

- Die auf WS03 verwendete URL muss zum Subject Alternative Name passen. Für `https://172.22.40.10/` wird ein passender IP-Eintrag benötigt. Bei einem passenden DNS-Namen auf DC01 nur den vorgesehenen A-Eintrag der Testzone anlegen und den Namen nutzen. Bei Abweichung vor dem Login ein korrektes Dashboard-Zertifikat nach [Herstelleranleitung](https://documentation.wazuh.com/4.14/user-manual/wazuh-dashboard/configuring-third-party-certs/ssl.html) einrichten. Alte Konfiguration vorher sichern.
- Nur das öffentliche CA-Zertifikat über ein geprüftes Lesemedium an den vorgesehenen Laborbrowser übertragen. Fingerabdruck unabhängig an der Konsole vergleichen. Das Vertrauen auf ein eigenes, anschließend entfernbares Laborprofil mit eigenem Zertifikatsspeicher begrenzen. Keine Browserwarnung umgehen. Private Schlüssel und Installationsarchiv bleiben auf der geschützten Seite.
- Für die Ersteinrichtung eine eigene **lokale** Sitzung auf WS03 mit getrenntem temporären Browserprofil und ausschließlich für dieses SIEM vorgesehenen Rechten verwenden. Die URL und Zertifikatsprüfung müssen vorher stimmen. Den initialen Zugang sichern, danach die Administrationssitzung vollständig beenden und das temporäre Profil entfernen. Das Profil für die Beobachtung getrennt einrichten. Erstelle einen separaten Dashboard-Benutzer und ordne ihm anhand der [Rollenverwaltung](https://documentation.wazuh.com/4.14/user-manual/user-administration/rbac.html) nur Lesezugriff auf die Laborereignisse und die benötigten Agenteninformationen zu. Die Rechte des Indexers und der Wazuh-API getrennt prüfen. Die Beobachtung auf WS03 erfolgt ausschließlich mit dem Lesekonto. Fehlt ein vertrauenswürdiger Einrichtungsweg, lasse den Dashboard-Test offen und nutze die SIEM-Konsole.
- Kontrolliere mit dem Lesekonto, dass die Agentenansicht lädt, administrative Funktionen jedoch nicht verfügbar sind. Der Abruf der Startseite allein genügt nicht.

### 4 · WS01 als Pilot registrieren

1. Nutze das zur zentralen Wartungsversion passende offizielle Windows-MSI der 4.14-Reihe. Der Manager muss mindestens die Agentenversion unterstützen. Lege die geprüfte MSI auf WS01 in einem eigenen Ordner unter dem lokalen Namen `wazuh-agent.msi` bereit. Vergleiche Hersteller-Prüfsumme und digitale Signatur.
2. Öffne in diesem Ordner als lokaler Administrator Windows PowerShell. Vergewissere dich mit `hostname`, dass es WS01 ist. Schließe eine vorhandene Agenteninstallation aus. Beide Tests müssen vor der Registrierung erfolgreich sein.

```powershell
Get-AuthenticodeSignature .\wazuh-agent.msi | Select-Object Status,SignerCertificate
Test-NetConnection 172.22.40.10 -Port 1514
Test-NetConnection 172.22.40.10 -Port 1515
```

3. Bei bestätigter Signatur und vertrauenswürdigem Herausgeber die Installation in einer erhöhten **Eingabeaufforderung (cmd.exe)** im selben Ordner starten. Die automatische Registrierung ist hier auf einen einzelnen Gast im isolierten Labornetz begrenzt. Die [Windows-Installationsvariablen](https://documentation.wazuh.com/4.14/user-manual/agent/agent-enrollment/deployment-variables/deployment-variables-windows.html) beschreiben weitere Verfahren mit Zertifikatsprüfung.

```bat
msiexec.exe /i "wazuh-agent.msi" WAZUH_MANAGER="172.22.40.10" WAZUH_REGISTRATION_SERVER="172.22.40.10" WAZUH_AGENT_NAME="WS01"
```

4. Nach Abschluss in PowerShell `Start-Service WazuhSvc` und `Get-Service WazuhSvc` ausführen. Auf SIEM01 `sudo /var/ossec/bin/agent_control -l` verwenden. Erwartet wird genau ein aktiver Agent dieses Namens. Bei Namenskonflikt zuerst das bestehende Objekt und seine Zuordnung prüfen. Keinen unbekannten Eintrag entfernen.
5. Entferne auf FW01 die befristete 1515-Regel. Auf SIEM01 `sudo ufw status numbered` prüfen und nur die zugehörige Regel über `sudo ufw delete allow from 172.22.20.21 to 172.22.40.10 port 1515 proto tcp` entfernen. Nach Neustart des Agenten bleibt 1514 erreichbar, 1515 ist für neue Verbindungen gesperrt. Der Agent muss wieder aktiv erscheinen.

### 5 · Sysmon lokal nachweisen

Auf einer getrennten, dafür vorgesehenen Windows-Downloadstation das offizielle [Sysmon-Paket](https://learn.microsoft.com/en-us/sysinternals/downloads/sysmon) vorbereiten. Der Downloadbefehl steht vollständig in **einer Zeile**. Bei vorhandenem Zielverzeichnis eine neue, leere Ablage wählen.

```powershell
New-Item -ItemType Directory -Path C:\LabMedien\Sysmon -ErrorAction Stop
Invoke-WebRequest -Uri 'https://download.sysinternals.com/files/Sysmon.zip' -OutFile 'C:\LabMedien\Sysmon\Sysmon.zip' -ErrorAction Stop
Get-FileHash 'C:\LabMedien\Sysmon\Sysmon.zip' -Algorithm SHA256
```

Übertrage nur das Archiv auf ein geprüftes, schreibgeschütztes Installationsmedium. Kopiere es auf WS01 in einen neuen Ordner `C:\LabMedien\Sysmon`. Vergleiche vor dem Entpacken den SHA-256-Wert mit dem auf der Downloadstation festgehaltenen Wert. Auf dem x64-Gast ausführen.

```powershell
Set-Location C:\LabMedien\Sysmon
Get-FileHash .\Sysmon.zip -Algorithm SHA256
Expand-Archive .\Sysmon.zip -DestinationPath .\Paket -ErrorAction Stop
$signatur = Get-AuthenticodeSignature .\Paket\Sysmon64.exe
$signatur.Status
$signatur.SignerCertificate.Subject
Get-Service -Name 'Sysmon*' -ErrorAction SilentlyContinue
```

Nur bei gültiger Signatur von Microsoft, passender Architektur und ohne bereits vorhandene Sysmon-Installation fortfahren. Vorhandene integrierte oder eigenständig installierte Varianten separat bewerten. Installiere die signierte Sysinternals-Version in erhöhter PowerShell, nachdem du die Lizenzbedingungen geprüft hast.

```powershell
.\Paket\Sysmon64.exe -i
Get-Service -Name 'Sysmon*'
Get-WinEvent -ListLog 'Microsoft-Windows-Sysmon/Operational' |
    Select-Object IsEnabled,RecordCount
```

Der Kanal muss aktiv sein. Die Standardkonfiguration reicht für diesen Prozessstart. Eine weitere Erfassung von Netzwerkverbindungen ist hier nicht erforderlich.

### 6 · Ereigniskanäle verbinden

1. Sichere auf WS01 die vorhandene Datei `C:\Program Files (x86)\ossec-agent\ossec.conf` in einem geschützten Ordner außerhalb des Agentenverzeichnisses. Prüfe auch zentral verteilte Einstellungen. Ein bereits erfasster Kanal soll nicht doppelt eingetragen werden.
2. Im vorhandenen `<ossec_config>`-Bereich diesen Block für Sysmon ergänzen. Für Security den vorhandenen Eintrag kontrollieren. Er darf 4624 für die Übung nicht ausschließen. Nur wenn noch keine Security-Sammlung existiert, den zweiten Block als begrenzten Einstieg verwenden.

```xml
<localfile>
  <location>Microsoft-Windows-Sysmon/Operational</location>
  <log_format>eventchannel</log_format>
  <query>Event/System[EventID=1]</query>
</localfile>
```

```xml
<localfile>
  <location>Security</location>
  <log_format>eventchannel</log_format>
  <query>Event/System[EventID=4624]</query>
</localfile>
```

3. Starte `Restart-Service WazuhSvc`. Kontrolliere die letzten Statusmeldungen der Agentendatei `ossec.log` lokal auf Konfigurationsfehler und den aktiven Managerkontakt. Bei einem Fehler die gesicherte Fassung zurückspielen und erneut starten.
4. Prüfe die wirksame erweiterte Überwachungsrichtlinie **Anmelden/Abmelden → Anmelden überwachen → Erfolg**. Falls nötig eine eigene Computer-GPO nur an Pilot verknüpfen, Verarbeitung auf WS01 anstoßen und das Ergebnis kontrollieren. Vollständige Ereignisdetails enthalten Konten und Pfade. Verwende nur künstliche Daten.

### 7 · Eine kurze Messung statt dauerhafter Vollprotokollierung

Auf SIEM01 die Managerkonfiguration `/var/ossec/etc/ossec.conf` vor der Änderung privat sichern. Speicherplatz und Schutz der Protokolldateien kontrollieren. Im **bestehenden** Abschnitt `global` den ursprünglichen Wert von `logall_json` notieren und für das Messfenster einmalig auf `yes` stellen. Das [Ereignisarchiv](https://documentation.wazuh.com/4.14/user-manual/manager/event-logging.html) erfasst damit auch Ereignisse ohne Alarmauslösung. Nur die beiden Testquellen im isolierten Aufbau einschalten.

Für den zweiten Pfad die vorhandenen `remote`-Abschnitte prüfen. Den sicheren Agentenempfang stehen lassen und innerhalb von `ossec_config` den folgenden separaten [Syslog-Empfänger](https://documentation.wazuh.com/4.14/user-manual/capabilities/log-data-collection/syslog.html) einmal ergänzen.

```xml
<remote>
  <connection>syslog</connection>
  <port>514</port>
  <protocol>udp</protocol>
  <allowed-ips>172.22.40.1</allowed-ips>
  <local_ip>172.22.40.10</local_ip>
</remote>
```

Kontrolliere auf SIEM01 vorab, dass UDP 514 frei ist. Danach `sudo systemctl restart wazuh-manager` ausführen und sofort `systemctl is-active wazuh-manager`, `sudo ss -lunp` sowie den Agentenstatus prüfen. Bei einem Konfigurationsfehler sofort die gesicherte Datei zurückspielen und den Dienst kontrolliert neu starten. UDP liefert hier weder eine Empfangsbestätigung noch Transportverschlüsselung. Der Pfad bleibt auf das LOG-Segment begrenzt.

Unter **FW01 → System → Settings → Logging / targets** ein Ziel aktivieren. Verwende die Firewall-Filtermeldungen, IPv4 UDP, Ziel 172.22.40.10, Port 514. Prüfe, dass die Route über LOG läuft und tatsächlich 172.22.40.1 als Quelle ankommt. Speichere und übernimm. Bei anderer Quelle die Zuordnung korrigieren.

### 8 · Drei Ereignisse mit Sollbefund

**A · Interaktive Anmeldung.** Halte die Startzeit fest. Melde dich auf WS01 vollständig ab und mit einem Testbenutzer an der Konsole wieder an. Im lokalen Sicherheitsprotokoll der betreffenden Zeit unter [4624](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4624) den Anmeldetyp prüfen. Für die interaktive Online-Anmeldung ist Typ 2 erwartet. Entsperrung und zwischengespeicherte Anmeldung sind andere Fälle. Zum Lesen des Sicherheitsprotokolls nur einen dafür autorisierten lokalen Zugang verwenden.

**B · Harmloser Prozessstart.** Starte in der Testsitzung einmal den Editor, schließe ihn wieder und prüfe den lokalen Kanal. Bei einer weitergeleiteten App-Aktivierung den tatsächlich gestarteten Prozess anhand der Zeit zuordnen.

```powershell
$ab = Get-Date
Start-Process notepad.exe
Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-Sysmon/Operational';Id=1;StartTime=$ab} -MaxEvents 10 |
    Select-Object TimeCreated,Id,RecordId
```

Auf SIEM01 eine zusammengefasste Sicht auf die jüngsten Einträge des Testagenten öffnen. Die Rohdaten verbleiben auf SIEM01. Falls mehrere Prozesse beteiligt sind, Ereignisnummer des Datensatzes und Uhrzeit mit dem lokal beobachteten Eintrag vergleichen.

```bash
sudo tail -n 3000 /var/ossec/logs/archives/archives.json |
  jq -c 'select(.agent.name=="WS01") | .data.win.system as $w |
    select(($w.eventID|tostring)=="1" or ($w.eventID|tostring)=="4624") |
    {time:.timestamp,channel:$w.channel,id:$w.eventID,record:$w.eventRecordID}' |
  tail -n 15
```

**C · Firewall-Sperre.** Sobald [WEB01](Web.md) läuft, von WS03 den erfolgreichen TLS-Aufruf und von WS01 die gesperrte HTTPS-Verbindung auslösen. Im FW01-Liveprotokoll auf die protokollierte Testregel achten. Auf SIEM01 lokal Zeitfenster und Anzahl der Meldungen prüfen. Den konkreten Filtereintrag nur im geschützten Labor anhand von Aktion, Testquelle, Ziel und Port zuordnen.

```bash
sudo tail -n 3000 /var/ossec/logs/archives/archives.json |
  jq -r 'select((.location // "") | contains("172.22.40.1")) | .timestamp' |
  tail -n 5
```

Die Darstellung von `location` und dekodierten Feldern kann je Decoder abweichen. Ein leerer Filter ist zunächst ein Untersuchungsauftrag. Vergleiche den tatsächlichen Feldaufbau lokal. Für Nachrichten ohne passenden Decoder muss die Ankunft getrennt von der Auswertung dokumentiert werden.

| Was fehlt? | Von links nach rechts prüfen |
| --- | --- |
| Lokaler Prozessstart | Uhr, aktiver Kanal, Vorhandensein eines neuen Prozesses, Sysmon-Konfiguration |
| Agent im Manager | MSI-Version, Dienst, Registrierungsfenster, richtiger Name, TCP 1514 |
| Zentraler Datensatz | Zeitfenster, Kanalfilter, wirksame zentrale Konfiguration, Archiv aktiviert, Speicherplatz |
| Alarm im Dashboard | Passende Regel und Schwelle, lokales Alarmprotokoll, Filebeat, Indexer, Zeitfilter und Leserechte |
| Sperre auf SIEM01 | Firewall protokolliert die Regel, Ziel aktiviert, LOG-Quelle, UDP-Listener, Empfängerfreigabe |

### 9 · Messung beenden und Wiederanlauf prüfen

1. Setze `logall_json` auf den ursprünglichen Wert zurück. Deaktiviere das temporäre Syslog-Ziel und entferne nur den dafür angelegten Empfangsblock und die Gastregel, falls der Pfad ausschließlich für die Messung vorgesehen war. Manager neu starten, Agent erneut kontrollieren. Die Einstellung entfernt bereits erfasste Ereignisse nicht. Aufbewahrung und sichere Löschung separat regeln.
2. Sichere Konfiguration, Versionen, Agentenzuordnungen, Zertifikate und Schlüssel geschützt und getrennt. Für den Indexer eine zur Version passende Indexsicherung vorsehen. Sichere die Windows-Konfiguration separat. Ein laufender Indexer lässt sich durch Kopieren einzelner offener Dateien nicht verlässlich sichern.
3. Wiederherstellung nur auf einem vollständig getrennten Netz. Stelle zuerst die passende Version, Vertrauenskette und den Indexer samt Daten wieder her. Prüfe anschließend Manager, Filebeat und Dashboard. Verbinde allein die zugehörige isolierte WS01-Kopie. Wiederhole einen neuen Editorstart und prüfe den Empfang anhand eines neuen Zeitpunkts.
4. Falls der Pilot vollständig zurückgebaut wird, zuerst die vorherige Agentenkonfiguration wiederherstellen und die eigene Pilot-GPO lösen. Nur für die hier neu installierte Variante ist `.\Paket\Sysmon64.exe -u` aus dem Installationsordner vorgesehen. Vorhandene Überwachung unangetastet lassen.

**Optionale Vertiefung** · Die [Suricata-Integration von OPNsense](https://docs.opnsense.org/manual/ips.html) zunächst nur im Erkennungsmodus bewerten. Sichtbare Schnittstelle und Auswirkung auf Ressourcen dokumentieren. Eine Firewall-Sperre ist kein IDS-Alarm. Für diesen Nachbau reicht die Auswertung der normalen erlaubten und abgewiesenen Testverbindungen.

[Wazuh · Komponenten und Ports](https://documentation.wazuh.com/4.14/getting-started/architecture.html) · [Ereigniskanäle](https://documentation.wazuh.com/4.14/user-manual/capabilities/log-data-collection/configuration.html) · [Ubuntu-Firewall](https://ubuntu.com/server/docs/how-to/security/firewalls/) · [Weiter zu WEB01](Web.md)
