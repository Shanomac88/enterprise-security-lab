# 05 · Drei Arbeitsplätze und ein messbarer Richtlinienversuch

[Start](README.md) · [Domänenbeitritt](VMware.md) · [Zertifikate](Identitaet.md#adcs01) · [Dateifreigabe](Dienste.md#file01) · [Prüfliste](Abnahme.md)

**Versuchsfrage** · Warum erhält der erste Client ein Zertifikat und ein verwaltetes lokales Administratorkennwort, während der zweite Client dieselbe Domäne verwendet und beides im Versuch ausbleibt? Der dritte Arbeitsplatz prüft ausschließlich die dafür vorgesehenen Weboberflächen.

## Gemeinsame Installation

Für **jeden Gast getrennt** Windows 11 Pro aus dem lizenzierten Medium installieren. Je 2 vCPU, 4 GiB RAM, 80 GiB, UEFI mit Secure Boot und vTPM. Die [VMware-Anleitung](VMware.md) beschreibt Verschlüsselung, Edition und Installation. Keine bereits beigetretene Windows-Installation kopieren. Für jeden Gast ein eigenes lokales Einrichtungskonto und eine dokumentierte Möglichkeit zum Konsolenzugriff vorhalten.

| Computer | VMnet2, Maske /24 | Ziel unter LaborClients | Funktion |
| --- | --- | --- | --- |
| WS01 | 172.22.20.21 | Pilot | Richtlinien und Ereignisse prüfen |
| WS02 | 172.22.20.22 | Vergleich | Wirkung von Gruppenzuordnung und OU trennen |
| WS03 | 172.22.20.23 | Support | Webdienst und Überwachung einsehen |

1. Alle drei Adapter auf **Custom → VMnet2** setzen. Gateway jeweils 172.22.20.1. In `ncpa.cpl` für DNS ausschließlich 172.22.10.10 und 172.22.10.11 eintragen. IPv6 nicht pauschal deaktivieren. Die Segmentgrenzen für beide Protokollfamilien berücksichtigen.
2. Jeden Gast vor dem Beitritt passend umbenennen und neu starten. Sicherheitsupdates und VMware Tools vorbereiten. Uhrzeit und Profil kontrollieren. Für diese Übung muss auf den Clients die integrierte Windows-LAPS-Funktion vorhanden sein.
3. [Domänenbeitritt](VMware.md) einzeln durchführen. Auf JUMP01 im AD-Verwaltungswerkzeug jeden Rechner aus dem Standardcontainer Computers in die richtige Unter-OU verschieben. Warten, bis beide DCs dieselbe Zuordnung anzeigen. Kein privilegiertes Domänenkonto an den Clients anmelden.
4. Über JUMP01 mit den AD-Verwaltungstools kontrollieren. Die Ausgabe nach Name und **vollständigem OU-Pfad** vergleichen.

```powershell
foreach ($dc in 'dc01.firma.test','dc02.firma.test') {
    foreach ($pc in 'WS01','WS02','WS03') {
        Get-ADComputer -Server $dc -Identity $pc |
            Select-Object Name,DistinguishedName
    }
}
```

5. Nach Neustart an jeder Konsole den Ausgangsstand in erhöhter Windows PowerShell erfassen. Die Bezeichnung des lokalen Administrators kann je Sprache oder Umbenennung variieren.

```powershell
hostname
Get-NetIPConfiguration
Test-ComputerSecureChannel
w32tm /query /source
gpresult /scope computer /r
Get-LocalUser | Where-Object { $_.SID.Value -match '-500$' } |
    Select-Object Name,Enabled
Get-Command Invoke-LapsPolicyProcessing
```

Der sichere Kanal muss `True` sein. Die Richtlinie `LAB-T0-Konsole` darf auf keinem dieser Rechner stehen. Bleibt ein Client im falschen Bereich, zuerst den OU-Pfad und die Replikation berichtigen. Erst danach die Sicherheitsfilter untersuchen.

<a name="ws01"></a>

## WS01 · Vom DNS-Namen bis zum signierten Dateizugriff

**Voraussetzungen** · FW01, beide DCs, FILE01 und ADCS01 sind eingeschaltet. Windows-Dienste für Gruppenrichtlinien, Netlogon und Arbeitsstation laufen. Für die spätere Protokollübung wird SIEM01 benötigt.

### Schritt 1 · Anmeldeweg verstehen

```mermaid
sequenceDiagram
    participant W as WS01
    participant D as DC mit DNS und KDC
    participant F as FILE01
    W->>D: SRV-Abfrage der Domänendienste
    D-->>W: DNS-Namen der DCs
    W->>D: Kerberos-Anmeldung im Labor
    D-->>W: Ticket für den Ticketdienst
    W->>D: Dienstticket für CIFS auf FILE01
    D-->>W: Dienstticket
    W->>F: SMB-Sitzung und Zugriff auf Probe.txt
    F-->>W: Inhalt oder Zugriff verweigert
```

*Abbildung · Vereinfachter Sollablauf ohne vorhandene Tickets. DNS lokalisiert die Dienste. FILE01 entscheidet anhand der Gruppen und der Rechte über den Zugriff.*

1. Auf WS01 als `test-leser` den [Lesetest](Dienste.md#file01) über den DNS-Namen ausführen. In derselben Sitzung `klist` aufrufen und nach dem CIFS-Dienstticket für FILE01 suchen. Keine vollständige Ticketausgabe weitergeben.
2. Nach vollständiger Abmeldung als `test-gast` denselben Test wiederholen. Einen blockierten TCP-Port getrennt von einer Ablehnung im Dateisystem behandeln.
3. Die beiden Ergebnisse vor Änderungen an den Richtlinien sichern. Für die folgenden Schritte zurück zum jeweils autorisierten lokalen Administrationskonto wechseln.

### Schritt 2 · SMB-Signierung im Pilotbereich verlangen

1. Prüfe auf WS01 und WS02 mit `Get-SmbClientConfiguration | Select-Object RequireSecuritySignature` den Ausgangswert. Manche Windows-Versionen verlangen das Signieren bereits ab Werk. Halte dies als Ausgangsbefund fest.
2. Erstelle auf JUMP01 in `gpmc.msc` die neue GPO `LAB-Pilot-SMB`. Öffne **Computerkonfiguration → Richtlinien → Windows-Einstellungen → Sicherheitseinstellungen → Lokale Richtlinien → Sicherheitsoptionen**. Aktiviere **Microsoft-Netzwerkclient · Kommunikation digital signieren (immer)**. Prüfe die Beschreibung der Clientoption, damit du nicht versehentlich das Serververhalten änderst.
3. Verknüpfe nur die OU Pilot. Belasse die Standardrichtlinien unverändert. Kontrolliere die Leseberechtigung und das Recht zur Anwendung für die Zielcomputer. Erzwinge keine Verknüpfung an der Domänenwurzel.
4. Auf WS01 `gpupdate /target:computer /force` ausführen. Anschließend neu starten, als Leser die Datei erneut öffnen. In dieser Benutzersitzung `Get-SmbConnection | Select-Object ServerName,ShareName,Dialect,Signed` abfragen. Die Sitzung zu FILE01 soll signiert sein. Falls der verwendete Build das Feld nicht liefert, die Anzeige als ungeklärt vermerken und die ausgehandelte Sitzung mit den passenden SMB-Diagnosewerkzeugen kontrollieren.
5. In der erhöhten Sitzung zusätzlich `gpresult /scope computer /r` und den Clientwert aus Schritt 1 prüfen. Eine standardmäßig signierte Verbindung auf WS02 ist zulässig. Die GPO muss dort fehlen.

**LDAP als getrennten Versuch behandeln** · Vor einer Verschärfung der DC-Richtlinien die Ereignisse des Verzeichnisdienstes prüfen, insbesondere die Zusammenfassung 2887 zu unsicheren Bindungen. Beobachtungszeitraum und betroffene Anwendungen klären. Die Abwesenheit eines Eintrags in einem kurzen Zeitfenster beweist keine vollständige Kompatibilität. Diese Anleitung ändert keine domänenweiten LDAP-Einstellungen.

### Schritt 3 · Computerzertifikat erhalten

```mermaid
flowchart TD
    A["WS01 in Pilot"] --> B["GPO startet automatische Registrierung"]
    C["WS01 in GG_Zertifikat"] --> D["Vorlage erlaubt Registrierung"]
    B --> E["Anfrage an ADCS01"]
    D --> E
    E --> F["LAB-Computer im Computerspeicher"]
    G["WS02 in Vergleich"] --> H["Bei aktiver Testregel ist die CA erreichbar"]
    H --> I["Vorlage erlaubt WS02 keine Registrierung"]
```

*Abbildung · Die automatische Anforderung und die Berechtigung zur Ausstellung sind zwei getrennte Prüfungen.*

Führe jetzt Schritt E aus dem [CA-Kapitel](Identitaet.md#adcs01) durch. Die Sicherung aus F jetzt erstellen. Den Rückbau aus F erst nach Abschluss der Übung auslösen. Überprüfe den privaten Schlüsselbezug im lokalen Computerspeicher und vergleiche die Seriennummer mit der CA. Danach die folgende Kennwortrichtlinie separat einrichten.

<a name="laps"></a>

## Windows LAPS · Kennwortverwaltung nur im Pilotbereich

Die integrierte Funktion verwaltet hier das Kennwort des eingebauten lokalen Administrators von WS01. Das separate lokale Einrichtungskonto steht für den Konsolenzugang zur Verfügung und wird durch diese Auswahl nicht mitverwaltet. Prüfe vorab, wie du es nach der Einrichtung sicher verwaltest. Ein deaktiviertes integriertes Konto bleibt deaktiviert. Zum Nachweis wird kein Kennwort angezeigt.

### A · Voraussetzungen prüfen und Schema vorbereiten

1. Aktualisierte DCs, JUMP01 und Clients verwenden. Auf JUMP01 in Windows PowerShell `Get-Command Update-LapsADSchema,Set-LapsADComputerSelfPermission,Find-LapsADExtendedRights` prüfen. Wenn Funktionen fehlen, Windows-Stand und Verwaltungswerkzeuge kontrollieren. Keine ältere MSI-Variante parallel einrichten.
2. Funktionsebenen sowie Sicherung und Replikation kontrollieren. Für verschlüsselte Speicherung muss die Domäne mindestens Windows Server 2016 verwenden. Fehlt diese Voraussetzung, stoppe diesen Abschnitt.

```powershell
Get-ADDomain | Select-Object DNSRoot,DomainMode
Get-ADForest | Select-Object ForestMode,SchemaMaster
$schema = (Get-ADRootDSE).schemaNamingContext
Get-ADObject -SearchBase $schema -LDAPFilter '(lDAPDisplayName=msLAPS-EncryptedPassword)'
```

3. Die Schemaerweiterung betrifft die gesamte Gesamtstruktur und bleibt dauerhaft bestehen. Sie gehört ausschließlich in die dafür vorgesehene Testgesamtstruktur. Vorher **Systemstatus sichern** und Wiederherstellung planen. Bestehende Attribute zunächst auf vollständige Vorbereitung prüfen. Bei unvorbereitetem Schema mit zeitweise autorisierten Schema-Administratorrechten einmal `Update-LapsADSchema -Verbose` ausführen und die Rückfragen lesen. Die zusätzlichen Rechte wieder entfernen. Replikation und Schemaabfrage über beide DCs kontrollieren.
4. In der GPMC prüfen, ob beim Bearbeiten lokaler Vorlagen oder ein zentraler Speicher verwendet wird. Bei vorhandenem Central Store die kompatiblen Dateien `LAPS.admx` aus `C:\Windows\PolicyDefinitions` und `LAPS.adml` aus dem passenden Sprachordner einer aktualisierten Verwaltungsstation nach Sicherung und Versionsprüfung in `\\firma.test\SYSVOL\firma.test\Policies\PolicyDefinitions` beziehungsweise den Sprachunterordner übernehmen. Keinen unvollständigen Central Store nur für LAPS anlegen.

### B · Rechte auf eine OU begrenzen

```powershell
$pilot = 'OU=Pilot,OU=LaborClients,DC=firma,DC=test'
Get-ADComputer -SearchBase $pilot -Filter * | Select-Object Name
Find-LapsADExtendedRights -Identity $pilot
```

Hier darf nur WS01 erscheinen. Vorherige Berechtigungen protokollieren. Unerwartete weitreichende Rechte vor dem Versuch untersuchen. Für diese Übung wird kein neuer Leserkreis eingerichtet.

```powershell
Set-LapsADComputerSelfPermission -Identity $pilot
Find-LapsADExtendedRights -Identity $pilot
```

Das Computerkonto braucht die Rechte für die eigene Sicherung in AD. Überprüfe die hinzugekommenen SELF-Einträge außerdem in der erweiterten Sicherheitsansicht der OU. Benutzer mit allgemeinen erweiterten Rechten und Berechtigte zur Entschlüsselung sind getrennt zu bewerten.

### C · Richtlinie und Nachweis

1. In der GPMC `LAB-Pilot-LAPS` anlegen. Unter **Computerkonfiguration → Richtlinien → Administrative Vorlagen → System → LAPS** als Sicherungsverzeichnis **Windows Server Active Directory** auswählen. Kennwortverschlüsselung aktivieren. Den zugelassenen Entschlüsselungskreis in dieser Testdomäne beim vorgesehenen Standard der Domänenadministratoren belassen.
2. Als Beispiel 20 Zeichen, Groß- und Kleinbuchstaben, Zahlen und Sonderzeichen, 30 Tage Laufzeit setzen. Die Einstellung für den Namen des Administratorkontos unkonfiguriert lassen, damit der eingebaute Administrator anhand der RID 500 verwaltet wird. Die automatische Kontoverwaltung neuerer Builds wird hier nicht verwendet.
3. Nur mit Pilot verknüpfen. Auf WS01 als lokaler Administrator die Verarbeitung anstoßen. Prüfe im aktuellen Zeitfenster die Ereignisnummern. Das Protokoll liegt unter **Anwendungs- und Dienstprotokolle → Microsoft → Windows → LAPS → Operational**.

```powershell
$beginn = Get-Date
gpupdate /target:computer /force
gpresult /scope computer /r
Invoke-LapsPolicyProcessing
Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-LAPS/Operational';StartTime=$beginn} |
    Select-Object TimeCreated,Id,LevelDisplayName
```

Beim ersten erfolgreichen Schreiben nach AD ist **10018** der wesentliche Befund. **10004** bedeutet abgeschlossene erfolgreiche Verarbeitung. Bei erneutem Lauf vor Ablauf ist keine neue Speicherung nötig. Bei 10005 das zugehörige Fehlerereignis lokal prüfen. Auf JUMP01 ausschließlich den Ablaufzeitpunkt auf beiden DCs abfragen.

```powershell
foreach ($dc in 'dc01.firma.test','dc02.firma.test') {
    Get-ADComputer WS01 -Server $dc -Properties 'msLAPS-PasswordExpirationTime' |
        Select-Object Name,'msLAPS-PasswordExpirationTime'
}
```

**Abnahme** · Nach Replikation erscheint derselbe gesetzte Zeitwert. Die zugehörige GPO wird nur auf WS01 angewandt. 10018 dokumentiert die Sicherung in AD. Die Verschlüsselungsanforderung zusätzlich über die wirksame Richtlinie kontrollieren. Die Berechtigung zur tatsächlichen Notfallentschlüsselung braucht einen eigenen geschützten Wiederherstellungstest und bleibt hier offen.

**Rückweg** · Vor Änderungen jede Pilot-GPO in der GPMC sichern. Bei einem Fehler nur die betroffene Pilotverknüpfung deaktivieren, alte wirksame Werte gezielt wiederherstellen und erneut prüfen. Kein altes lokales Kennwort voraussetzen. Bevor die Verwaltung eingestellt wird, eine andere sichere Verwaltung und den Konsolenzugang bestätigen. Nur eigens gesetzte OU-Rechte anhand der Sicherung revidieren. Kein Schema-Rollback per Snapshot.

[Microsoft · LAPS mit AD](https://learn.microsoft.com/en-us/windows-server/identity/laps/laps-scenarios-windows-server-active-directory) · [Ereignisse](https://learn.microsoft.com/en-us/windows-server/identity/laps/laps-management-event-log) · [Richtlinien](https://learn.microsoft.com/en-us/windows-server/identity/laps/laps-management-policy-settings) · [LDAP-Signierung](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/ldap-signing)

<a name="ws02"></a>

## WS02 · Die Gegenprobe richtig aufbauen

1. Stelle nach der eigenständigen Installation und dem Beitritt mit dem gemeinsamen Ablauf sicher, dass WS02 unter Vergleich steht. Verwende dieselbe Windows-Version und denselben Patchstand wie für den Piloten. Vorher Updates und Ausgangswerte abgleichen.
2. Teste als `test-leser` den identischen Dateiweg. DNS, Kerberos und SMB müssen funktionieren. Der Lesetest kontrolliert, dass der Vergleichsclient überhaupt arbeitsfähig ist.
3. Vergleiche unter dem lokalen Administrationskonto `gpresult /scope computer /r` mit WS01. Es fehlen `LAB-Pilot-SMB`, `LAB-Pilot-LAPS` und `LAB-Pilot-Zertifikat`. Prüfe in der GPMC auch Vererbung und Linkorte. Ein LAPS-Standardereignis allein weist keine Anwendung der Pilot-GPO nach.
4. Auf JUMP01 prüfen, dass WS02 nicht in `GG_Zertifikat` steckt. Für die [CA-Probe](Identitaet.md#adcs01) vorübergehend denselben RPC-Weg wie WS01 öffnen. CA-Erreichbarkeit, blockierte Registrierung und fehlende Neuausstellung getrennt erfassen. Die Ausnahmeregel danach entfernen und mit einer neuen Verbindung kontrollieren.
5. Unerwartete Richtlinie trotz Vergleichs-OU bedeutet zuerst Link, Sicherheitsfilter und Replikation prüfen. Ein vorhandenes Zertifikat kann von einem früheren Versuch stammen. Ausstellungszeit und Seriennummer prüfen und bei Fehlvergabe nach dem CA-Kapitel sperren.

**Sicherung und Wiederanlauf** · Installationsstand vor dem Beitritt getrennt sichern. Zum Neuaufbau ausschließlich diesen Gast wiederherstellen oder neu installieren, das bestehende Computerobjekt kontrolliert durch die zuständige Administration behandeln und der korrekten OU zuweisen. Kein gleichzeitig aktiver Namenszwilling. Danach Beitritt, Lesetest und Gegenprobe wiederholen.

<a name="ws03"></a>

## WS03 · Support ohne Domänenverwaltung

1. Richte diesen Gast nach dem gemeinsamen Ablauf in der OU Support ein. Verifiziere die Adresse .23 sowie die zwei AD-Resolver. Verwende für die Beobachtung ein gewöhnliches Testkonto ohne lokale Adminrechte. RSAT, Zertifikatsverwaltung und privilegierte Domänensitzungen gehören nicht auf diese Station.
2. Ergänze auf FW01 ausschließlich die im [Netzkapitel](Netzwerk.md) vorgesehenen Verbindungen von WS03 zu WEB01 und zur Wazuh-Oberfläche. Vor der Namensprüfung den DNS-Eintrag aus [WEB01](Web.md) anlegen. SIEM01 und WEB01 müssen laufen.

```powershell
Resolve-DnsName web01.firma.test -Type A
Test-NetConnection web01.firma.test -Port 443
Test-NetConnection 172.22.40.10 -Port 443
Test-NetConnection sql01.firma.test -Port 1433
```

3. Die beiden HTTPS-Ziele sollen erreichbar sein. Für die Anwendungstests zusätzlich das [Webzertifikat und den Inhalt](Web.md) sowie die [Wazuh-Anzeige](Monitoring.md) mit einem eigenen Lesekonto prüfen. Den Zugriff auf den Dashboard-Administrator nicht für die tägliche Beobachtung verwenden.
4. Der SQL-Port bleibt geschlossen. Prüfe den passenden Treffer auf FW01. Weil SQL01 lokal arbeitet, würde auch ohne Firewall ein fehlender Listener die Verbindung verhindern. Eine eindeutige Netzgegenprobe gelingt mit dem laufenden WEB01 von WS01 aus.
5. Wenn TCP funktioniert, aber die Webseite nicht öffnet, zuerst Zeit, Zertifikatskette und den aufgerufenen Namen kontrollieren. Keine Warnung überspringen. Ist eine Oberfläche von einem unerwarteten Gast erreichbar, die konkrete Regel und deren bestehende Zustände prüfen.

**Rückweg** · Nur öffentliche Laborzertifikate und eine Liste der benötigten Ziele als Konfigurationshilfe sichern. Sitzung beenden, temporäre Rechte und nicht mehr benötigte Ausnahmen zurücknehmen. Für eine Neuinstallation den gemeinsamen Ablauf wiederholen und zuerst die zwei erlaubten Wege, anschließend die Gegenprobe von WS01 kontrollieren.

[Weiter zum Monitoring](Monitoring.md) · [Abnahme für alle Gäste](Abnahme.md)
