# 04 · Dateizugriff und Datenbankdienste

[Übersicht](README.md) · [Inventar](Nachbau.md) · [Gruppen](Identitaet.md#konten) · [Arbeitsplätze](Clients.md) · [Abnahme](Abnahme.md)

**Ziel** · Ein Benutzer liest eine Datei über SMB. Ein anderer erreicht denselben Server, erhält aber keinen Zugriff. Daneben startet eine SQL-Instanz mit einem von AD verwalteten Dienstkonto. Beide Dienste lassen sich aus einer Sicherung unter einem neuen Namen prüfen.

Vorausgesetzt sind [zwei gesunde DCs](Identitaet.md#dc02), die [OU-Struktur](Identitaet.md#konten) und die [Netzregeln](Netzwerk.md). Beide Gäste laufen mit Windows Server 2022 Desktopdarstellung im VMnet1, /24, Gateway 172.22.10.1, DNS 172.22.10.10 und .11. Über die jeweilige Konsole [beitreten](VMware.md), nach `LaborServer` verschieben und neu starten. Für lokale Aufgaben ein eigenes Serveradministrationskonto verwenden. Die Freigaben vom Client aus erst nach dem Clientkapitel prüfen.

<a name="file01"></a>

## FILE01 · Ein lesbares Dokument und eine echte Gegenprobe

| Rahmen | Einstellung |
| --- | --- |
| Maschine | FILE01, 172.22.10.30, 2 vCPU, 4 GiB RAM, 80 GiB System und 40 GiB Daten |
| Dienste | Dateiserver, Serverdienst LanmanServer, SMB über TCP 445 |
| Erlaubter Datenweg | WS01 bis WS03 → FILE01, Server → DCs für Domänendienste |
| Ergebnis | `\\file01.firma.test\Lesen\Probe.txt` enthält genau `LABOR-01` |

### 1 · Datenträger sicher zuordnen

1. Prüfe in den VM-Einstellungen Größe und Reihenfolge der beiden virtuellen Platten. Öffne `diskmgmt.msc`. Identifiziere die **neue leere 40-GiB-Platte** anhand Größe und Status. Falls der Installer dort bereits Partitionen zeigt, halte an.
2. Wenn das virtuelle DVD-Laufwerk D belegt, entferne das ISO, weise nur dem DVD-Laufwerk unter **Laufwerkbuchstaben ändern** einen freien anderen Buchstaben zu. Die Systempartition bleibt unverändert.
3. Initialisiere ausschließlich die neue Platte als GPT. Erstelle auf deren freiem Bereich ein einfaches NTFS-Volume mit dem Buchstaben D und der Bezeichnung LabData. Auf einer bereits eingerichteten Maschine genügt die Kontrolle.
4. Öffne **Server-Manager → Rollen und Features hinzufügen → Datei- und Speicherdienste → Datei- und iSCSI-Dienste**. Aktiviere **Dateiserver**, falls die Rolle fehlt. Installiere weder DFS noch einen weiteren Domänendienst. Kontrolliere in einer erhöhten Windows PowerShell auf FILE01.

```powershell
Get-Volume -DriveLetter D | Select-Object DriveLetter,FileSystemLabel,FileSystem,Size
Get-WindowsFeature FS-FileServer
Get-Service LanmanServer
Test-ComputerSecureChannel
Get-NetConnectionProfile | Select-Object NetworkCategory
```

Erwartet werden LabData, NTFS, installierte Rolle, laufender Dienst, `True` und das Domänenprofil. Bei öffentlichem Profil zuerst DNS, Uhrzeit und DC-Erreichbarkeit korrigieren.

### 2 · Dateirechte vor der Freigabe setzen

Erzeuge das **neue** Testverzeichnis. Stoppe, wenn der Name bereits existiert. Kontrolliere in diesem Fall zuerst seinen Inhalt.

```powershell
$ordner = 'D:\Freigaben\Lesen'
if (Test-Path -LiteralPath $ordner) { throw 'Ordner bereits vorhanden' }
New-Item -ItemType Directory -Path $ordner -ErrorAction Stop
Set-Content -LiteralPath "$ordner\Probe.txt" -Value 'LABOR-01' -Encoding Ascii -NoNewline
```

1. Öffne **Eigenschaften → Sicherheit → Erweitert** am Ordner Lesen. Deaktiviere die Vererbung **nur an diesem Ordner** und konvertiere die geerbten Rechte zunächst in explizite Rechte.
2. Prüfe zuerst, dass SYSTEM und die lokale Administratorengruppe Vollzugriff für diesen Ordner, Unterordner und Dateien behalten. Füge `FIRMA\DL_Lesen_R` mit **Lesen, Ausführen**, **Ordnerinhalt anzeigen** und **Lesen** für denselben Bereich hinzu.
3. Entferne breite zusätzliche Einträge wie Benutzer, Jeder oder Authentifizierte Benutzer ausschließlich aus der neuen Laborstruktur. Kontrolliere die Berechtigungen der Datei selbst. Sie muss die vorgesehenen Einträge des Ordners erben. Verwende kein explizites Verweigern.
4. Unter **Erweitert → Effektiver Zugriff** je Testkonto einzeln prüfen. Erwartet werden für `test-leser` Lesen ohne Schreiben und für `test-gast` kein Lesen. Diese Ansicht prüft die Dateirechte. Die nächste Ebene kommt noch hinzu.

### 3 · SMB-Freigabe anlegen

1. Wähle **Eigenschaften → Freigabe → Erweiterte Freigabe**. Gib den Ordner unter dem Namen `Lesen` frei. Füge unter **Berechtigungen** die lokale Administratorengruppe mit Vollzugriff und `FIRMA\DL_Lesen_R` mit Lesen hinzu. Entferne dort den Standardzugriff für Jeder. Speichere.
2. Öffne `wf.msc` und prüfe die eingehenden Regeln für SMB. Begrenze die wirksame SMB-Freigabe im Domänenprofil auf TCP 445 und die drei Clientadressen `172.22.20.21` bis `.23`. Eine weitere aktive umfassende Zulassungsregel würde die enge Regel wirkungslos machen. Lass SMBv1 abgeschaltet.
3. Kontrolliere Zuordnung, Rechte und SMB-Version. Vergleiche unter **Sicherheit** die Namen mit der Gruppe in der Freigabe. Ein lokales Konto ähnlichen Namens ist die falsche Identität.

```powershell
Get-SmbShare -Name Lesen | Select-Object Name,Path
Get-SmbShareAccess -Name Lesen
(Get-Acl 'D:\Freigaben\Lesen\Probe.txt').Access |
    Select-Object IdentityReference,FileSystemRights,IsInherited
Get-SmbServerConfiguration | Select-Object EnableSMB1Protocol,EnableSMB2Protocol
```

```mermaid
flowchart LR
  A["test-leser"] --> B["GG_Lesen"]
  B --> C["DL_Lesen_R"]
  C --> D["Freigabe Lesen"]
  C --> E["NTFS Lesen"]
  D --> F{"Beide erlauben Lesen?"}
  E --> F
  F -->|Ja| G["LABOR-01"]
  H["test-gast ohne Gruppenrecht"] --> F
  F -->|Nein| I["Zugriff verweigert"]
```

*Abbildung · Der Server wertet zwei Rechteebenen aus. Eine erfolgreiche TCP-Verbindung allein beantwortet die Frage nach dem Dateizugriff noch nicht.*

### 4 · Mit zwei getrennten Anmeldungen kontrollieren

Auf [WS01](Clients.md#ws01) zuerst als `test-leser` anmelden. Bei der Erstanmeldung das Startkennwort ändern. Keine administrativen Zusatzrechte vergeben.

```powershell
whoami /groups
Test-NetConnection file01.firma.test -Port 445
Get-Content '\\file01.firma.test\Lesen\Probe.txt'
Get-SmbConnection | Select-Object ServerName,ShareName,Dialect,Signed
klist
```

Prüfe den Inhalt, die SMB-Verbindung und lokal ein Dienstticket für CIFS. Verwende den DNS-Namen des Servers. Bei einem Zugriff über die IP-Adresse kann ein anderes Anmeldeverfahren zum Einsatz kommen. Beim Test der Signierung gilt ergänzend die [Richtlinie für WS01](Clients.md#ws01).

Melde dich **vollständig ab**. Melde dich auf derselben Maschine als `test-gast` an. TCP 445 bleibt erreichbar. Der Zugriff auf dieselbe Datei muss nun ausdrücklich abgewiesen werden. Ein Timeout oder ein falscher Pfad bleibt ein Fehler. Der [optionale Skripttest](Abnahme.md) unterscheidet diese Fälle.

| Fehler | Prüfung und Korrektur |
| --- | --- |
| Beide Konten dürfen lesen | Weitere Gruppenmitgliedschaften, Freigabe und geerbte NTFS-Einträge an der Datei prüfen. Vorhandene Sitzung durch Abmelden beenden. |
| Beide Konten werden abgewiesen | Den Pfad lokal prüfen. Auf DC02 rekursive Mitgliedschaft prüfen. Die Freigabe muss auf den vorbereiteten Ordner zeigen. Nach Gruppenänderung neu anmelden. |
| Port geschlossen | Serverdienst und Netzprofil, auf FW01 CLIENT-Eingang und auf FILE01 Quellbereich der Regel prüfen. Keine Rechte ändern, solange der Transport fehlt. |

### 5 · Datei und Rechte zurückholen

Installiere im Server-Manager das Feature Windows Server-Sicherung. Schließe für die Übung ein separates, geschütztes Sicherungsziel an. Unter **Lokale Sicherung → Einmalsicherung → Benutzerdefiniert** den Datenbestand auf D auswählen. Ziel darf nicht das Datenvolume sein. Dokumentiere Zeitpunkt, NTFS-Rechte und Freigabe separat. Ein Dateirestore allein erzeugt keine SMB-Freigabe.

Über **Wiederherstellung → Dateien und Ordner** die gesicherte Version des Ordners Lesen an einen **anderen, leeren Ort** zurückholen. Die Option zur Wiederherstellung der Sicherheitsberechtigungen wählen. Inhalt und `Get-Acl` mit dem Original vergleichen. Erst an einer isolierten Wiederherstellungskopie die Freigabe neu anlegen und beide Konten erneut prüfen. Bei Fehlern das Original unangetastet lassen.

[Microsoft zu SMB-Signierung](https://learn.microsoft.com/en-us/windows-server/storage/file-server/smb-signing) · [Freigaberechte abfragen](https://learn.microsoft.com/en-us/powershell/module/smbshare/get-smbshareaccess)

<a name="sql01"></a>

## SQL01 · SQL Server unter einem verwalteten Konto

**Ziel** · Die Standardinstanz startet nach einem Neustart ohne manuell hinterlegtes Dienstkennwort. Ein lokaler Testdatensatz übersteht die Wiederherstellung in eine zweite Datenbank.

| Parameter | Auswahl im Beispiel |
| --- | --- |
| Gast | SQL01, 172.22.10.50, 4 vCPU, 8 GiB RAM, 120 GiB, VMnet1 |
| Anwendung | SQL Server 2022 Developer, Datenbankmodul, SSMS lokal |
| Identität | gMSA `svcSqlLab`, nur SQL01 darf das verwaltete Kennwort abrufen |
| Datenpfad | Lokales Shared Memory. Keine externe SQL-Freigabe, kein Browser-Dienst erforderlich |

Ein **group Managed Service Account** (gMSA) ist ein AD-Konto, dessen Kennwort die Domäne verwaltet. Das berechtigte Computerkonto holt es ab. Rechte zum Starten des Dienstes, Rechte auf Datenbankdateien und Berechtigungen der SQL-Benutzer bleiben getrennt.

### 1 · Die Wartezeit früh einplanen

Auf DC01 mit autorisierter Identitätsverwaltung die AD-Replikation und den Schlüsselverteilungsdienst (KDS) prüfen. Nutze das folgende Beispiel ausschließlich in der neuen Testgesamtstruktur.

```powershell
repadmin /replsummary
Get-KdsRootKey | Select-Object KeyId,EffectiveTime
```

Existiert bereits ein wirksamer Schlüssel, weiter zu Schritt 2. Nur wenn die Abfrage fehlerfrei **keinen** Schlüssel liefert, auf einem DC einmalig `Add-KdsRootKey -EffectiveImmediately` ausführen. Bis zur Nutzung mindestens zehn Stunden und die erfolgreiche Replikation auf beide DCs abwarten. Die Zeit weder zurückdatieren noch im Gast verstellen. Inzwischen FILE01 oder die Arbeitsplätze einrichten. Später auf beiden DCs die Anzeige und im KdsSvc-Betriebsprotokoll die Schlüsselerstellung kontrollieren.

### 2 · Abruf auf ein Computerobjekt beschränken

SQL01 muss bereits als Mitgliedsserver in LaborServer sichtbar sein. Auf DC01 die eindeutige Zuordnung prüfen. Ein schon vorhandenes Konto zuerst untersuchen, ohne es erneut anzulegen.

```powershell
Import-Module ActiveDirectory
$hostkonto = Get-ADComputer -Identity SQL01
$hostkonto | Select-Object DNSHostName,DistinguishedName
Get-ADServiceAccount -Filter 'Name -eq "svcSqlLab"'
```

Nur bei freiem Namen und korrektem Computerobjekt ausführen.

```powershell
New-ADServiceAccount -Name svcSqlLab -DNSHostName svcSqlLab.firma.test -PrincipalsAllowedToRetrieveManagedPassword $hostkonto
Get-ADServiceAccount svcSqlLab -Server dc02.firma.test -Properties PrincipalsAllowedToRetrieveManagedPassword |
    Select-Object Name,PrincipalsAllowedToRetrieveManagedPassword
```

Warte, bis DC02 genau den Distinguished Name von SQL01 als Berechtigten anzeigt. Kein Benutzer, kein Client und keine breite Servergruppe benötigt diese Berechtigung.

Auf SQL01 in einer erhöhten **Windows PowerShell** mit den lokalen Installationsrechten das AD-Modul hinzufügen. Die AD-Webdienste sind direkt im selben Servernetz erreichbar. Nach angefordertem Neustart zuerst neu anmelden.

```powershell
Install-WindowsFeature RSAT-AD-PowerShell
Import-Module ActiveDirectory
Install-ADServiceAccount -Identity svcSqlLab
Test-ADServiceAccount -Identity svcSqlLab
```

Nur bei `True` fortfahren. Bei `False` zuerst Rechnername, Vertrauensstellung, DNS-Ziele, KDS-Wartezeit und den Abrufberechtigten auf beiden DCs prüfen. Keine Kennwörter abfragen.

### 3 · Datenbankmodul installieren

1. Bereite die lizenzierte Developer-Ausgabe **2022** für Entwicklung und Test und ein passendes [SSMS-Installationsmedium](https://learn.microsoft.com/en-us/ssms/install/install) vor. Prüfe Version und Signatur. Wenn das Downloadportal eine spätere Hauptversion anbietet, nutze für diesen Pfad ein rechtmäßig verfügbares 2022-Medium. Halte Updates auf dem freigegebenen Stand.
2. Öffne auf SQL01 **SQL Server-Installationscenter → Installation → Neue eigenständige Installation**. Wähle Developer. Bearbeite fehlgeschlagene Voraussetzungen vor dem nächsten Schritt. Lasse optionale Cloudanbindungen abgewählt.
3. Wähle nur **Datenbankmoduldienste** und die Standardinstanz `MSSQLSERVER`. In **Serverkonfiguration** als Konto des SQL-Server-Dienstes `FIRMA\svcSqlLab$` mit abschließendem Dollarzeichen angeben, Kennwort leer lassen, Start automatisch. Agent bleibt für diese Übung ausgeschaltet. Keine Mitgliedschaft des gMSA in lokalen Administratoren.
4. Wähle **Windows-Authentifizierung**. Füge das dedizierte, für diese Instanz vorgesehene SQL-Verwaltungskonto als Administrator hinzu. Gib weder dem Testleser noch dem gMSA pauschale Benutzerrechte in SQL. Dokumentiere die lokalen Standardpfade für Daten, Log und Sicherung. Genug Platz für eine zweite Datenbank lassen.
5. Prüfe die Installationszusammenfassung. Öffne nach der Installation **SQL Server-Konfigurations-Manager → SQL Server-Netzwerkkonfiguration → Protokolle für MSSQLSERVER**. Shared Memory bleibt aktiv. TCP/IP und Named Pipes bleiben für diesen lokalen Versuch deaktiviert. Bei Änderungen den Datenbankdienst kontrolliert neu starten. SQL Server Browser bleibt deaktiviert. Öffne auf FW01 keine SQL-Regel.
6. Installiere SSMS lokal. Verbinde dich als vorgesehener SQL-Administrator über das lokale Shared-Memory-Protokoll mit `lpc:.` und Windows-Authentifizierung. Keine Zertifikatsprüfung für entfernte Ziele abschalten. Bei erzwungener Verschlüsselung die Zertifikatsvorgaben prüfen. Das Clientzertifikat von WS01 eignet sich nicht als SQL-Serverzertifikat.

```powershell
Get-CimInstance Win32_Service -Filter "Name='MSSQLSERVER'" |
    Select-Object Name,State,StartName,StartMode
Get-NetTCPConnection -State Listen | Where-Object LocalPort -eq 1433
```

Sollbefund nach einem Neustart mit laufenden DCs · Dienst läuft automatisch unter dem gMSA. Kein Listener für 1433. In SSMS über **Neue Abfrage** die tatsächliche Verbindungsart und die Edition kontrollieren.

```sql
SELECT SERVERPROPERTY('Edition') AS Edition,
       SERVERPROPERTY('ProductVersion') AS Build,
       CONNECTIONPROPERTY('net_transport') AS Transport,
       ORIGINAL_LOGIN() AS Anmeldung;
GO
```

Erwartet werden Developer, eine 16.x-Version und Shared memory. Den Anmeldenamen nur lokal vergleichen. Falls später ein Dienstkonto geändert werden muss, dafür den SQL Server-Konfigurations-Manager verwenden.

### 4 · Eine Sicherung mit einem bekannten Datensatz prüfen

Führe jede Gruppe getrennt aus. Zuerst über den Objekt-Explorer sicherstellen, dass weder `LaborProbe` noch `LaborProbe_Restore` vorhanden ist. Bei bestehendem Namen stoppen. Nach einem Fehler keine weiteren Batches ausführen.

```sql
CREATE DATABASE LaborProbe;
GO
USE LaborProbe;
GO
CREATE TABLE dbo.Pruefung (Nr int PRIMARY KEY, Inhalt nvarchar(32) NOT NULL);
INSERT INTO dbo.Pruefung VALUES (1, N'LABOR-01');
SELECT Nr, Inhalt FROM dbo.Pruefung;
GO
```

1. Unter **LaborProbe → Tasks → Sichern** vollständig, nur Kopie (Copy-only), Ziel Datenträger wählen. Entferne im Dialog zusätzliche Zielpfade aus der Auswahl. Lege **einen neuen** Dateinamen im Instanz-Sicherungsordner fest. Aktiviere Prüfsumme und Überprüfung nach dem Schreiben. Der Dienst benötigt Zugriff auf das Verzeichnis. Ein Benutzer-Desktop ist dafür ungeeignet.
2. Kopiere das fertige Backup auf ein getrenntes geschütztes Sicherungsziel. Für die Probe eine lesbare Kopie bereitstellen. Öffne **Datenbanken → Datenbank wiederherstellen → Quelle Medium → Datei**. Wähle nur den gerade erstellten Sicherungssatz.
3. Trage als Ziel `LaborProbe_Restore` ein. Unter **Dateien** beide physischen Ziele kontrollieren und auf freie Namen wie `LaborProbe_Restore.mdf` und `LaborProbe_Restore_log.ldf` im jeweiligen Daten- und Logverzeichnis ändern. Kein Pfad darf auf die Quelldateien zeigen. Unter Optionen das Überschreiben ausgeschaltet lassen und Wiederherstellung mit RECOVERY wählen.
4. Nur bei eindeutig neuem Ziel starten. Nach Abschluss unter **Neue Abfrage** beide Kopien vergleichen.

```sql
USE master;
GO
SELECT name, state_desc FROM sys.databases
WHERE name IN (N'LaborProbe', N'LaborProbe_Restore');
SELECT Nr, Inhalt FROM LaborProbe.dbo.Pruefung
UNION ALL
SELECT Nr, Inhalt FROM LaborProbe_Restore.dbo.Pruefung;
DBCC CHECKDB (N'LaborProbe_Restore') WITH NO_INFOMSGS;
GO
```

**Abnahme** · Beide Datenbanken sind ONLINE. Die Abfrage zeigt zweimal genau die Zeile 1 mit LABOR-01. CHECKDB meldet keinen Fehler. Die Originaldatenbank ist weiterhin erreichbar. Eine erfolgreiche Sicherungsprüfung allein ist noch kein Wiederanlauftest.

### 5 · Fehler eingrenzen und zurückkehren

| Symptom | Nächste Kontrolle |
| --- | --- |
| Dienst startet erst nach zweitem Versuch | DC-Verfügbarkeit beim Start, DNS und lokale Dienstanmeldung prüfen. Ereignisse des Service Control Managers und SQL-Fehlerprotokoll zeitlich vergleichen. |
| Installation lehnt das Konto ab | Dollarzeichen, leeres Kennwort, lokales `Test-ADServiceAccount` und Gruppenrichtlinien für „Anmelden als Dienst“ prüfen. |
| SSMS erreicht die Instanz lokal nicht | Standardinstanz, lokales Protokoll und Dienststatus prüfen. Eine Freigabe von 1433 über die Firewall hilft dem lokalen Shared-Memory-Pfad nicht. |
| Sicherung oder Restore scheitert mit Dateizugriff | Effektive Rechte des Dienstes, belegte Dateinamen, freien Platz und Zielverzeichnis prüfen. Keine allgemeinen Schreibrechte vergeben. |

Sichere vor Änderungen auch Instanzkonfiguration, Systemdatenbanken und die Zuordnung der Anmeldungen getrennt. Für einen Wiederaufbau die passende Instanzversion vorbereiten, AD und das gMSA prüfen, den Dienst starten und die gesicherte Datenbank zuerst unter einem freien Namen testen. Eine Rückkehr zum alten VM-Zeitpunkt kann die Beziehung zur Domäne beschädigen. KDS-Schlüssel bleiben bei der Stilllegung eines Übungsdienstes erhalten.

[Microsoft · KDS-Schlüssel](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/group-managed-service-accounts/group-managed-service-accounts/create-the-key-distribution-services-kds-root-key) · [gMSA](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/group-managed-service-accounts/group-managed-service-accounts/getting-started-with-group-managed-service-accounts) · [SQL-Dienstkonten](https://learn.microsoft.com/en-us/sql/database-engine/configure-windows/configure-windows-service-accounts-and-permissions?view=sql-server-ver16) · [Installationsassistent](https://learn.microsoft.com/en-us/sql/database-engine/install-windows/install-sql-server-from-the-installation-wizard-setup?view=sql-server-ver16) · [Sichern und Wiederherstellen](https://learn.microsoft.com/en-us/sql/relational-databases/backup-restore/quickstart-backup-restore-database)

[Weiter zu den drei Clients](Clients.md) · [Prüfliste](Abnahme.md)
