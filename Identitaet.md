# Active Directory, Verwaltung und Zertifikate

[Start](README.md) · [Netz](Netzwerk.md) · [Abnahme](Abnahme.md)

[DC01](#dc01) · [DC02](#dc02) · [Konten](#konten) · [JUMP01](#jump01) · [ADCS01](#adcs01)

Die folgende Variante beschreibt einen isolierten Nachbau. Die Prüfungen nennen erwartete Befunde. Eine Abnahme auf laufenden VMs steht aus. Arbeite über die VM-Konsole. Die Beispiele verwenden Windows PowerShell als Administrator im jeweils genannten Gast. Zugangsdaten, Schlüssel, Sicherungen und vollständige Protokolle bleiben außerhalb des Repositorys.

## Voraussetzungen

[VMware und Windows vorbereiten](VMware.md), dann [FW01 und Segmentregeln einrichten](Netzwerk.md). Drei Server mit Windows Server 2022, deutscher Desktopdarstellung und eine Verwaltungsstation mit Windows 11 Pro verwenden je UEFI, 2 vCPU, 4 GiB RAM und 80 GiB Festplatte. JUMP01 erhält zusätzlich Secure Boot und ein vTPM. Jede VM hat genau einen Adapter. Alle Netze verwenden die Maske `255.255.255.0`.

| Gast | Netz | Adresse | Gateway | Aufgabe |
| --- | --- | --- | --- | --- |
| DC01 | VMnet1 | 172.22.10.10 | 172.22.10.1 | Erste Domäne, DNS |
| DC02 | VMnet1 | 172.22.10.11 | 172.22.10.1 | Zweiter schreibbarer DC, DNS |
| JUMP01 | VMnet3 | 172.22.30.10 | 172.22.30.1 | Verwaltung der Identitätsdienste |
| ADCS01 | VMnet1 | 172.22.10.40 | 172.22.10.1 | Unternehmensstammzertifizierungsstelle |

Ein Domänencontroller (DC) verwaltet die Identitäten und veröffentlicht seine Dienste im DNS. Ein Mitglied muss deshalb die DNS-Server der Testdomäne fragen. Die Adresse des Gateways ist dafür ungeeignet. Im gemeinsamen VMnet1 passieren direkte Verbindungen zwischen Servern die Firewall FW01 nicht. Lasse die Windows-Firewalls aktiv.

<a name="dc01"></a>

## DC01 · Die erste Domäne einrichten

### Vor dem Hochstufen

1. Starte ausschließlich den frisch installierten DC01 und FW01. Benenne den Server vor der Rolleninstallation in `DC01` um. Starte neu und melde dich mit dem lokalen Einrichtungskonto an.
2. Öffne `ncpa.cpl` und trage in den IPv4-Eigenschaften die Tabellenwerte ein. Setze als **einzigen DNS-Server** `172.22.10.10`. Erst der nächste Schritt installiert dort den DNS-Dienst.
3. Prüfe mit `hostname`, `Get-NetIPConfiguration` und `Get-Date` den Namen, den aktiven Adapter und die Uhrzeit. Prüfe auch die Zeitzone. Eine Datumskorrektur nach der Ausstellung von Zertifikaten erschwert die Fehlersuche.
4. Lege für diese neue Gesamtstruktur ein eigenes, zufälliges Wiederherstellungskennwort für den Verzeichnisdienst-Wiederherstellungsmodus (DSRM) bereit. Verwahre es im privaten Notfallzugang. Das spätere Kennwort von DC02 muss davon unabhängig sein.

### Gesamtstruktur erstellen

1. Öffne **Server-Manager → Verwalten → Rollen und Features hinzufügen**. Wähle die rollenbasierte Installation und kontrolliere den Zielserver DC01.
2. Markiere **Active Directory-Domänendienste**, übernimm die angebotenen Verwaltungstools und wähle **Installieren**. Öffne anschließend über die Benachrichtigungsflagge **Server zu einem Domänencontroller heraufstufen**.
3. Wähle **Neue Gesamtstruktur hinzufügen** und gib `firma.test` als Stammdomäne ein. Für Server 2022 ist Windows Server 2016 die höchste angebotene Gesamtstruktur- und Domänenfunktionsebene. DNS-Server und globaler Katalog bleiben aktiv. Gib das DSRM-Kennwort im Dialog ein.
4. Im isolierten Netz gibt es keine verwaltete übergeordnete DNS-Zone `test`. Daher wird keine Delegierung eingerichtet. Nur die dazu passende Warnung ist hier erwartbar. Halte bei abweichenden Fehlern an.
5. Kontrolliere den NetBIOS-Namen `FIRMA`, übernimm für dieses kleine Labor die Standardpfade für Datenbank, Protokolle und SYSVOL. Lies die Voraussetzungsprüfung und installiere erst nach erfolgreicher Prüfung. Nach dem Neustart erfolgt die Anmeldung mit dem Domänenkonto der Ersteinrichtung.

### Dienste einzeln abnehmen

```powershell
Get-ADDomain | Select-Object DNSRoot, NetBIOSName, PDCEmulator
Get-Service NTDS, DNS, Netlogon, DFSR
Get-SmbShare -Name SYSVOL, NETLOGON
Resolve-DnsName dc01.firma.test -Type A -Server 172.22.10.10
Resolve-DnsName _ldap._tcp.dc._msdcs.firma.test -Type SRV -Server 172.22.10.10
dcdiag /test:Advertising /test:SysVolCheck /test:NetLogons
dcdiag /test:DNS /DnsBasic
w32tm /query /status
```

Erwarte `firma.test`, `FIRMA` und DC01 als PDC-Emulator. Die vier Dienste laufen. SYSVOL enthält unter anderem Gruppenrichtlinien, NETLOGON stellt den Anmeldeskriptpfad bereit. Beide Freigaben müssen existieren. Der A-Eintrag zeigt auf `172.22.10.10`, der LDAP-Diensteintrag auf DC01 mit Port 389. Die DNS-Basisprüfung benötigt keine öffentliche Namensauflösung.

Öffne `dnsmgmt.msc` und prüfe unter **Forward-Lookupzonen** die Zonen `firma.test` und `_msdcs.firma.test`. Prüfe AD-Integration und sichere dynamische Updates. Fehlen die Diensteinträge, kontrolliere DNS-Client, Netlogon und die Ereignisprotokolle **DNS-Server**, **Verzeichnisdienst** und **DFS-Replikation**. Lege fehlende SRV-Einträge oder SYSVOL-Freigaben nicht von Hand an.

Der erste PDC-Emulator ist die Zeitreferenz der Domäne. Bei vollständig isoliertem Betrieb kann ihm eine externe Referenz fehlen. Halte diesen Befund fest, gleiche die Laborzeit vor dem Start ab und prüfe die Abweichung erneut nach Pausen. Für länger laufende Tests eine autorisierte Zeitquelle für den PDC einplanen. Mitglieder folgen der Domänenhierarchie. Bei Zeitsprüngen zunächst die Synchronisierung korrigieren.

**Haltepunkt** · Erst bei funktionierendem DNS, veröffentlichten Diensten und verfügbaren Freigaben zu DC02 wechseln. Für den Rückweg eine Systemstatussicherung nach dem nächsten Abschnitt erstellen.

Microsoft beschreibt die [AD-DS-Installation](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/deploy/install-active-directory-domain-services--level-100-), die [DNS-Clientkonfiguration](https://learn.microsoft.com/en-us/troubleshoot/windows-server/networking/best-practices-for-dns-client-settings) und die [Einzelprüfungen von dcdiag](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/dcdiag).

<a name="dc02"></a>

## DC02 · Eine zweite Kopie des Verzeichnisses aufbauen

1. Bereite einen frisch installierten Server `DC02` mit der Tabellenadresse vor. Setze als DNS vorerst **ausschließlich** `172.22.10.10`. Vergleiche Datum und Uhrzeit mit DC01. Die allgemeine Beitrittsprüfung für zwei DNS-Server ist erst nach diesem Kapitel möglich.
2. Frage auf DC02 den LDAP-Diensteintrag aus dem vorherigen Abschnitt über DC01 ab. Teste `Test-NetConnection dc01.firma.test -Port 445`. Bei einem Fehler prüfe beide Gastfirewalls, VMnet1 und den DNS-Client.
3. Installiere auf DC02 im Server-Manager die Rolle **Active Directory-Domänendienste** samt Verwaltungstools. Starte die Hochstufung direkt aus der Arbeitsgruppe. Wähle **Domänencontroller zu einer vorhandenen Domäne hinzufügen**, gib `firma.test` ein und verwende im Anmeldedialog ein dafür berechtigtes Domänenadministratorkonto. Dafür ist kein separater Beitritt als gewöhnlicher Mitgliedsserver erforderlich.
4. Aktiviere DNS und globalen Katalog. Lasse **Schreibgeschützter Domänencontroller** ausgeschaltet. Wähle den vorhandenen Standort, setze ein eigenes DSRM-Kennwort und wähle als Replikationsquelle DC01. Prüfe die Pfade und Voraussetzungen und starte die Installation.
5. Prüfe nach dem Neustart die DNS-Clientkonfiguration von DC02. DC01 bleibt bis zum Nachweis der Replikation der Resolver. Warte die erste Synchronisierung von Verzeichnis und SYSVOL ab. Führe die folgenden Befehle auf einem DC aus.

```powershell
Get-ADDomainController -Filter * |
    Select-Object HostName, IPv4Address, IsGlobalCatalog, IsReadOnly
repadmin /replsummary
repadmin /showrepl DC01
repadmin /showrepl DC02
dcdiag /e /test:Advertising /test:SysVolCheck /test:NetLogons /test:Replications
foreach ($dns in '172.22.10.10','172.22.10.11') {
    Resolve-DnsName _ldap._tcp.dc._msdcs.firma.test -Type SRV -Server $dns
    Resolve-DnsName dc01.firma.test -Type A -Server $dns
    Resolve-DnsName dc02.firma.test -Type A -Server $dns
}
```

**Erwartung** · Zwei schreibbare globale Kataloge. Beide DNS-Server liefern beide DCs mit den richtigen Adressen. Jeder DC zeigt erfolgreiche eingehende Replikation vom jeweils anderen, auch für die DNS-Verzeichnispartitionen. In der Zusammenfassung stehen null Fehler. Kontrolliere auf beiden DCs außerdem `Get-SmbShare -Name SYSVOL, NETLOGON`. Die AD-Replikationsübersicht allein bestätigt keine erfolgreiche SYSVOL-Synchronisierung.

Erst nach positiver Prüfung die DNS-Reihenfolge setzen. DC01 fragt zuerst `172.22.10.11` und dann `172.22.10.10`. DC02 fragt zuerst `172.22.10.10` und dann `172.22.10.11`. Alle späteren Mitglieder verwenden `172.22.10.10` und `172.22.10.11` in dieser Reihenfolge. Wiederhole die Abfragen nach der Änderung. Prüfe bei Fehlern auf DC02 zusätzlich `w32tm /query /source` und das DFS-Replikationsprotokoll. Verzichte auf erzwungene Synchronisierung, solange die Ursache ungeklärt ist.

### Sicherung und Wiederanlauf

- Installiere auf beiden DCs über **Rollen und Features hinzufügen → Features** die Windows Server-Sicherung. Öffne `wbadmin.msc`, wähle **Einmalsicherung → Andere Optionen → Benutzerdefiniert → Elemente hinzufügen → Systemstatus**. Sichere jeden DC auf ein eigenes geschütztes Ziel außerhalb der Systemplatte. Verwahre zusätzlich eine getrennte Sicherung der für einen vollständigen Serverneubau benötigten Daten. Prüfe den Erfolgsstatus und die Sicherungsversionen mit `wbadmin get versions`.
- Wiederhole die Sicherung nach wesentlichen Änderungen. Dokumentiere DC, Zeitpunkt, erfolgreiche Prüfung und den privaten Ablageort getrennt vom öffentlichen Prüfbericht. Übe die Wiederherstellung in einem vollständig getrennten Netz.
- Falls eine der beiden VMs ausfällt, prüfe zuerst DNS, SYSVOL, Replikationsstand und Rollen des gesunden DCs. Einen noch erreichbaren fehlerhaften DC bei Bedarf regulär herabstufen und neu bereitstellen. Bei endgültigem Ausfall vor einem Ersatz die Rolleninhaber und erforderliche Metadatenbereinigung klären. Einen alten VM-Stand nicht einzeln in die laufende Domäne zurücksetzen.
- Bei Ausfall der gesamten Domäne beide Originale isolieren. Nach dem Wiederherstellungsplan einen vertrauenswürdigen schreibbaren DC aus geeigneter Sicherung wiederherstellen, SYSVOL und DNS prüfen und den zweiten anschließend neu hochstufen. Ohne belastbare Sicherung das entbehrliche Labor kontrolliert neu aufbauen.

Die Microsoft-Anleitungen erläutern die [Systemstatussicherung](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-backing-up-system-state) und die [Wiederherstellung einer Gesamtstruktur](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-guide).

<a name="konten"></a>

## Konten · Organisationseinheiten und Dateirechte vorbereiten

### Organisationseinheiten anlegen

1. Öffne auf DC01 **Server-Manager → Tools → Active Directory-Benutzer und -Computer** (`dsa.msc`). Wähle **Domänencontroller ändern** und kontrolliere DC01 als Arbeitsziel.
2. Rechtsklick auf `firma.test` → **Neu → Organisationseinheit**. Lege die fünf direkt eingerückten Organisationseinheiten (OUs) aus dem Baum an. Aktiviere jeweils den Schutz vor versehentlichem Löschen.
3. Erstelle erst danach unter `LaborClients` die drei eingerückten Unter-OUs. Die angezeigten Computernamen geben die spätere Zuordnung an. Lege vor dem Beitritt keine gleichnamigen Platzhalter an.

```text
firma.test
├── Domain Controllers       DC01, DC02 (vorhanden)
├── LaborBenutzer            test-leser, test-gast
├── LaborGruppen             GG_Lesen, DL_Lesen_R, GG_Zertifikat
├── LaborServer              ADCS01, FILE01, SQL01
├── LaborClients
│   ├── Pilot                WS01
│   ├── Vergleich            WS02
│   └── Support              WS03
└── LaborAdmin               JUMP01
```

Behalte die DCs in **Domain Controllers**. ADCS01 zählt trotz seines Standorts in `LaborServer` zur besonders geschützten Identitätsverwaltung. Delegiere die OU daher nicht pauschal an den Dateiserver-Support. Halte Richtlinien für FILE01 und SQL01 von ADCS01 fern.

### Zwei verschiedene Benutzer und drei Sicherheitsgruppen

1. Wähle **LaborBenutzer → Neu → Benutzer**. Erstelle `test-leser` und `test-gast` jeweils mit passendem Anmeldenamen und Suffix `@firma.test`. Vergib getrennte zufällige Startkennwörter. Wechsle sie bei der ersten interaktiven Anmeldung am Laborclient, bevor du die Dateiprüfung beginnst. Beide Konten bleiben gewöhnliche Domänenbenutzer. `test-gast` ist ein eigenes Testkonto. Das integrierte Gastkonto bleibt deaktiviert.
2. Lege über **LaborGruppen → Neu → Gruppe** die drei Gruppen aus der Tabelle mit dem Typ **Sicherheit** an. Die Reichweite bestimmt, welche Mitglieder aufgenommen werden können.
3. Öffne jeweils **Eigenschaften → Mitglieder → Hinzufügen**, prüfe die aufgelösten Namen und bestätige. Halte die Mitgliedschaft in `GG_Zertifikat` zunächst leer.

| Gruppe | Bereich | Direktes Mitglied | Zweck |
| --- | --- | --- | --- |
| `GG_Lesen` | Global | `test-leser` | Benutzer mit Lesebedarf |
| `DL_Lesen_R` | Domänenlokal | `GG_Lesen` | Leserecht am späteren Ziel auf FILE01 |
| `GG_Zertifikat` | Global | Erst später `WS01$` | Automatische Computerregistrierung |

Das Muster **AGDLP** ordnet Konten globalen Gruppen zu, fasst diese in einer domänenlokalen Gruppe zusammen und weist dieser die Berechtigung zu. Auf FILE01 erhält `FIRMA\DL_Lesen_R` später Leserechte an Freigabe und NTFS-Ordner. Breite Leserechte anderer Gruppen würden die Gegenprobe entwerten. Ein explizites Verweigern für `test-gast` würde eine solche Fehlkonfiguration verdecken.

### Kontrolle am zweiten DC

```powershell
Get-ADOrganizationalUnit -Filter 'Name -like "Labor*"' -Server dc02.firma.test |
    Select-Object DistinguishedName
Get-ADGroupMember DL_Lesen_R -Server dc02.firma.test
Get-ADGroupMember DL_Lesen_R -Recursive -Server dc02.firma.test
Get-ADGroupMember GG_Zertifikat -Server dc02.firma.test
```

Prüfe die drei Unter-OUs zusätzlich in `dsa.msc`. Die direkte Abfrage von `DL_Lesen_R` muss `GG_Lesen` ergeben. Rekursiv darf nur `test-leser` erscheinen. Die Zertifikatsgruppe liefert noch keine Einträge. Bei einer Abweichung die Mitgliedschaft am Ausgangs-DC und anschließend die Replikation prüfen. Ein geändertes Benutzertoken erhältst du nach vollständigem Ab- und Anmelden.

**Rückweg** · Bei falscher Zuordnung nur die fehlerhafte Mitgliedschaft entfernen und erneut prüfen. Zum Beenden des Versuchs die Testkonten deaktivieren. Lösche keine OU mit weiteren Objekten.

Die [Microsoft-Übersicht der Sicherheitsgruppen](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/understand-security-groups) erklärt die Gruppenbereiche.

<a name="jump01"></a>

## JUMP01 · Ausschließlich die Identitätsdienste verwalten

Diese Station verwaltet die Domäne und die Zertifizierungsstelle. Wer ihre Administratorsitzung kontrolliert, kann die Identitäten des Labors beeinflussen. Sie gehört damit zum höchsten Schutzbereich, hier **Tier 0**. Der VMware-Host bleibt eine gemeinsame Vertrauensgrenze.

### Station einrichten

1. Prüfe bei ausgeschalteter VM **Settings → Network Adapter**. Nur VMnet3 ist verbunden. Entferne keine Adapter anderer Gäste. Halte gemeinsame Ordner, gemeinsame Zwischenablage, Netzbrücken und Internetfreigabe ausgeschaltet. Verwende ausschließlich die VMware-Konsole. Remote Desktop bleibt deaktiviert.
2. Richte Windows 11 Pro als `JUMP01` mit `172.22.30.10/24`, Gateway `172.22.30.1` und den beiden AD-DNS-Servern ein. Prüfe `Get-NetIPConfiguration` und `Get-NetRoute -DestinationPrefix '0.0.0.0/0'`. Es gibt genau einen aktiven Laborpfad über FW01.
3. Bereite ein eigenes, personenbezogen zugeordnetes **Labor-Verwaltungskonto** für Tier 0 vor. Verwende keine der beiden Testidentitäten. Weise nur die für den jeweiligen Auftrag nötigen Rechte zu. Halte einen eigenen, getesteten lokalen Notfallzugang zur Konsole bereit. Melde dich auf der Station weder als Benutzer der Testclients noch als Administrator von FILE01, SQL01 oder WS03 an.
4. Folge dem [Domänenbeitritt](VMware.md). Verwende für diesen geschützten Gast ein dafür autorisiertes Konto derselben Vertrauensstufe. Verschiebe das Computerobjekt `JUMP01` nach `LaborAdmin`. Prüfe den sicheren Kanal, starte neu und melde dich mit der Tier-0-Identität an.
5. Installiere über die Windows-Suche **Optionale Features → Features anzeigen** die RSAT-Werkzeuge für **AD DS und AD LDS** und die **Gruppenrichtlinienverwaltung**. Für eine Offline-Installation nutze das zur Windows-Version, Architektur und Sprache passende Microsoft-Medium für Features bei Bedarf. Verwende bei Bedarf das zugehörige Quellverzeichnis mit `Add-WindowsCapability -Online -Name <ermittelter Name> -Source <Quellordner> -LimitAccess`. Die Platzhalter sind durch die lokalen Werte zu ersetzen. Für die beschriebene CA-Einrichtung genügt deren eigene Konsole.

```powershell
Get-WindowsCapability -Online |
    Where-Object Name -Match '^Rsat\.(ActiveDirectory|GroupPolicy)' |
    Select-Object Name, State
Test-NetConnection dc01.firma.test -Port 9389
Test-NetConnection dc02.firma.test -Port 9389
Get-ADDomain -Server dc02.firma.test | Select-Object DNSRoot
Get-ADComputer JUMP01 | Select-Object DistinguishedName
```

Beide Features müssen `Installed` melden. TCP 9389 dient den AD-Webdiensten. Erst eine erfolgreiche Verzeichnisabfrage belegt, dass die Verwaltung tatsächlich funktioniert. Bei Fehlern kontrolliere FW01, die Gastfirewalls und den Dienst **Active Directory-Webdienste** auf dem betroffenen DC. Öffne `dsa.msc` und `gpmc.msc`. Die Domäne muss in beiden sichtbar sein. Verwalte FILE01 und SQL01 an deren eigenen Konsolen.

### Den Anmeldebereich begrenzen

1. Prüfe in `lusrmgr.msc` die lokale Gruppe **Administratoren**. Entferne vor dem Test unerwartete Mitgliedschaften kontrolliert. Stelle sicher, dass der autorisierte Tier-0-Betreuer und der lokale Notfallzugang die nötigen Rechte besitzen. Teste beide vor der Einschränkung an der Konsole. Halte die unabhängige DC-Konsole als Rückweg verfügbar.
2. Öffne in `gpmc.msc` **Gesamtstruktur → Domänen → firma.test → Gruppenrichtlinienobjekte**. Erstelle das zunächst unverknüpfte Objekt `LAB-T0-Konsole`. Ändere keine der beiden Standardrichtlinien.
3. Wähle **Bearbeiten → Computerkonfiguration → Richtlinien → Windows-Einstellungen → Sicherheitseinstellungen → Lokale Richtlinien → Zuweisen von Benutzerrechten**. Konfiguriere **Lokal anmelden zulassen** nur für die integrierte lokale Gruppe **Administratoren** (`S-1-5-32-544`). Diese Einstellung ersetzt die bisherige Liste. Prüfe auch vorhandene Verweigerungen. Ein Verweigern hat Vorrang. Sperre niemals pauschal alle Domänenbenutzer, da auch berechtigte Administratorkonten Mitglied sein können.
4. Verknüpfe das Objekt ausschließlich mit `LaborAdmin`. Prüfe vorher, dass dort nur JUMP01 steht. Führe auf JUMP01 `gpupdate /target:computer /force` und `gpresult /scope computer /r` aus. Öffne `rsop.msc` und prüfe das wirksame Benutzerrecht. Kontrolliere die Anmeldung des vorgesehenen Administrators nach einem Neustart. Keine Testanmeldung mit einem Konto einer niedrigeren Stufe durchführen.
5. Prüfe später auf WS01 und WS02, dass `LAB-T0-Konsole` dort fehlt. Umgekehrt darf die folgende Zertifikatsrichtlinie auf JUMP01 nicht angewendet werden. Diese lokale Anmelderegel begrenzt die Konsole. Der Verzicht auf privilegierte Anmeldungen an niedriger eingestuften Rechnern bleibt eine eigene Betriebsregel.

**Rückweg** · Bei unerwarteter Einschränkung über die unabhängige DC-Konsole nur die Verknüpfung von `LAB-T0-Konsole` deaktivieren. Die frühere Rechtezuweisung anhand der vorher dokumentierten Liste gezielt wiederherstellen, da Sicherheitseinstellungen fortwirken können. Die Richtlinien über den Notfallzugang aktualisieren und die wirksamen Rechte erneut prüfen.

Microsoft erläutert [geschützte Verwaltungsstationen](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/implementing-secure-administrative-hosts), die [RSAT-Installation](https://learn.microsoft.com/en-us/windows-server/remote/remote-server-administration-tools) und das Benutzerrecht [Lokal anmelden zulassen](https://learn.microsoft.com/en-us/windows/security/threat-protection/security-policy-settings/allow-log-on-locally).

<a name="adcs01"></a>

## ADCS01 · Ein Computerzertifikat nur für den Piloten

Die Unternehmensstammzertifizierungsstelle `LAB-ROOT-CA` stellt im isolierten Labor selbst Zertifikate aus. Ihr privater Schlüssel ist damit online. Diese Vereinfachung dient dem Lernversuch. Eine produktive PKI braucht eine eigene Planung für Schlüsselverwahrung, Sperrlisten und Ausfallsicherheit.

### A · Server anbinden und Standardvorlagen begrenzen

1. Richte ADCS01 mit `172.22.10.40/24`, Gateway `172.22.10.1` und beiden AD-DNS-Servern ein. Folge dem [Beitritt als Mitgliedsserver](VMware.md), verschiebe den Computer nach `LaborServer` und prüfe `Test-ComputerSecureChannel`. Der endgültige Name muss vor der CA-Installation feststehen. Der Server bleibt Mitglied und erhält keine DC-Rolle.
2. Prüfe auf der Konsole `hostname`, `w32tm /query /source` und `Resolve-DnsName adcs01.firma.test`. Behebe falsche Namen oder eine abweichende Uhrzeit vor der Schlüsselerstellung.
3. Erstelle auf dem frisch installierten Server **vor der ersten CA-Konfiguration** im Windows-Verzeichnis die Textdatei `CAPolicy.inf`. Öffne den Editor als Administrator und speichere mit Dateityp **Alle Dateien** und Codierung ANSI. Eine vorhandene Datei zunächst prüfen und nicht überschreiben. Diese Minimalfassung verhindert, dass die neue Unternehmens-CA automatisch die Standardvorlagen zur Ausstellung anbietet.

```ini
[Version]
Signature="$Windows NT$"

[Certsrv_Server]
LoadDefaultTemplates=0
```

Prüfe mit `Get-Content "$env:windir\CAPolicy.inf"` den Inhalt und die tatsächliche Dateiendung. Die [Microsoft-Planungshinweise zu CAPolicy.inf](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/pki-design-considerations) erläutern die Funktion.

### B · Zertifizierungsstelle installieren

1. Verwende für die Ersteinrichtung an der Konsole von ADCS01 ein dafür autorisiertes Tier-0-Konto mit den erforderlichen Rechten als Organisations- und Domänenadministrator der Stammdomäne. Beende die privilegierte Sitzung nach der Einrichtung und nimm temporäre Zuweisungen zurück.
2. Wähle im **Server-Manager → Rollen und Features hinzufügen → Active Directory-Zertifikatdienste** als Rollendienst ausschließlich **Zertifizierungsstelle** samt erforderlichen Verwaltungstools. Webregistrierung und weitere Rollendienste bleiben abgewählt.
3. Öffne über die Benachrichtigung **Active Directory-Zertifikatdienste konfigurieren**. Wähle **Unternehmenszertifizierungsstelle → Stammzertifizierungsstelle → Neuen privaten Schlüssel erstellen**. Für diesen Versuch verwende den Microsoft Software Key Storage Provider für RSA, 3072 Bit und SHA-256.
4. Setze den allgemeinen Namen auf `LAB-ROOT-CA`. Wähle fünf Jahre Gültigkeit für das CA-Zertifikat, kontrolliere die Datenbankpfade und bestätige. Halte den CA-Namen getrennt vom DNS-Namen des Servers fest.
5. Prüfe `Get-Service CertSvc` und öffne `certsrv.msc`. Kontrolliere unter **Zertifikatvorlagen**, dass keine unerwarteten Vorlagen angeboten werden. Bei Abweichungen die Ausstellung vor dem Pilotversuch anhalten und die Konfiguration überprüfen. Lösche keine Vorlagen aus dem Verzeichnis.
6. Prüfe über **Eigenschaften → Erweiterungen** die Verteilungspunkte der Sperrliste (CDP) und die Ausstellerinformationen (AIA). Für diese Domänenübung müssen die internen LDAP-Pfade erreichbar sein. Kontrolliere in `pkiview.msc` die veröffentlichten Objekte und die Gültigkeit der Sperrliste. Fehlt sie, veröffentliche unter **Gesperrte Zertifikate → Alle Aufgaben → Veröffentlichen** eine neue Sperrliste und prüfe nach der AD-Replikation erneut. Stelle keine öffentlichen Ersatzadressen ein.

Die [Microsoft-Anleitung zur CA-Installation](https://learn.microsoft.com/en-us/windows-server/networking/core-network-guide/cncg/server-certs/install-the-certification-authority) beschreibt den Assistenten und die erforderlichen Berechtigungen.

### C · Die Vorlage LAB-Computer erstellen

Öffne `certtmpl.msc` auf ADCS01. Rechtsklick auf **Computer → Vorlage duplizieren**. Bearbeite ausschließlich die Kopie.

| Register | Einstellung für diese Übung |
| --- | --- |
| Kompatibilität | Zertifizierungsstelle Windows Server 2016, Empfänger Windows 10 oder die entsprechende neueste angebotene Stufe für diese Systeme |
| Allgemein | Anzeigename und interner Vorlagenname `LAB-Computer`. Beide Felder einzeln kontrollieren. Gültigkeit sechs Monate, Erneuerungszeitraum vier Wochen |
| Antragstellername | Aus Active Directory erstellen. Als Antragstellernamen den allgemeinen Namen wählen und den DNS-Namen in den alternativen Antragstellernamen aufnehmen. Keine freie Eingabe im Antrag |
| Anforderungsverarbeitung | Privaten Schlüssel nicht exportierbar machen. Keine Schlüsselarchivierung oder interaktive Bestätigung verlangen |
| Kryptografie | RSA mit mindestens 2048 Bit, kompatibler Microsoft-Softwareanbieter |
| Erweiterungen | Unter **Anwendungsrichtlinien** nur **Clientauthentifizierung** beibehalten. Keine Serverauthentifizierung, keine beliebige Verwendung, keine CA-Berechtigung |
| Ausstellungsanforderungen | Für diese automatische Laborregistrierung keine zusätzliche Managerfreigabe und keine autorisierten Signaturen verlangen |
| Sicherheit | `GG_Zertifikat` erhält Lesen, Registrieren und Automatisch registrieren. Breite Gruppen wie Domänencomputer erhalten keine Registrierung. Authentifizierte Benutzer dürfen lesen, damit auch die CA die Vorlage findet. Verwaltungs- und Eigentümerrechte gesondert prüfen und erhalten |
| Abgelöste Vorlagen | Leer lassen |

1. Speichere die Kopie. Kontrolliere sämtliche effektiven Registrierungsrechte einschließlich geerbter oder über weitere Gruppen erteilter Rechte. Für den Versuch darf kein weiterer gewöhnlicher Client die Vorlage beantragen. Vermeide pauschale Verweigerungen, die auch den Piloten treffen.
2. Warte die Replikation ab. Öffne `certsrv.msc`, erweitere `LAB-ROOT-CA` und wähle **Zertifikatvorlagen → Neu → Auszustellende Zertifikatvorlage → LAB-Computer**. Das Anlegen im Verzeichnis und das Veröffentlichen an der CA sind zwei getrennte Schritte.
3. Kontrolliere die Liste an der CA und die weiterhin leere Gruppe `GG_Zertifikat`. Dokumentiere den Vorlagennamen und ihre Objekt-ID für den späteren Vergleich, falls ein Client nur die ID anzeigt.

Microsoft beschreibt [Vorlagenverwaltung und eingeschränkte Registrierung](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/manage-certificate-templates).

### D · Computerrichtlinie nur an Pilot verknüpfen

1. Erstelle auf JUMP01 in `gpmc.msc` das Gruppenrichtlinienobjekt `LAB-Pilot-Zertifikat`. Öffne **Computerkonfiguration → Richtlinien → Windows-Einstellungen → Sicherheitseinstellungen → Richtlinien für öffentliche Schlüssel**.
2. Öffne **Zertifikatdiensteclient – Automatische Registrierung**. Wähle **Aktiviert**. Aktiviere beide Optionen für die Erneuerung und Bearbeitung bestehender Zertifikate sowie die Aktualisierung vorlagenbasierter Zertifikate. Die Benutzerkonfiguration bleibt unverändert.
3. Verknüpfe die Richtlinie ausschließlich mit `firma.test → LaborClients → Pilot`. Prüfe die Verknüpfungen, Vererbung und Sicherheitsfilter. Der Geltungsbereich der OU steuert die automatische Anforderung. Die Rechte der Vorlage steuern die Ausstellung. Ändere keine Standardrichtlinie.
4. Falls die Arbeitsplätze noch nicht beigetreten sind, halte hier an. Setze den Versuch nach dem Beitritt von WS01 und WS02 bei Abschnitt E fort.

Die [Microsoft-Anleitung zur automatischen Registrierung](https://learn.microsoft.com/en-us/windows-server/networking/core-network-guide/cncg/server-certs/configure-server-certificate-autoenrollment) erläutert die beiden Optionen. Der Geltungsbereich ist hier auf eine Computer-OU begrenzt.

### E · WS01 zulassen und WS02 als Gegenprobe verwenden

1. Kontrolliere auf JUMP01 `Get-ADComputer WS01 -Properties DNSHostName` und entsprechend WS02. WS01 (`172.22.20.21`) muss in `Pilot` stehen, WS02 (`172.22.20.22`) in `Vergleich`. Die DNS-Namen lauten `ws01.firma.test` und `ws02.firma.test`. WS03 (`172.22.20.23`) bleibt in `Support`.
2. Prüfe an beiden Clients unter `certlm.msc` den Zertifikatspeicher **Lokaler Computer → Eigene Zertifikate → Zertifikate**. Halte vorab fest, ob bereits ein Zertifikat dieser Vorlage existiert. Prüfe unter **Vertrauenswürdige Stammzertifizierungsstellen** die Übungs-CA. Vergleiche deren Fingerabdruck lokal mit dem Original auf ADCS01. Bei fehlendem Vertrauen zuerst Replikation und Richtlinienverarbeitung untersuchen.
3. Füge nun in `dsa.msc` unter **GG_Zertifikat → Eigenschaften → Mitglieder → Hinzufügen → Objekttypen → Computer** ausschließlich `WS01` hinzu. Das Konto erscheint als `WS01$`. Prüfe `Get-ADGroupMember GG_Zertifikat -Server dc02.firma.test`. Warte, bis nur dieses Computerkonto erscheint. Starte WS01 anschließend neu, damit die Computermitgliedschaft wirksam wird.
4. Erlaube gemäß [Netzplan](Netzwerk.md) für die Gegenprobe vorübergehend auch WS02 den CA-RPC-Pfad. Führe in einer erhöhten Konsole **auf beiden Clients** die folgenden Schritte aus. Verwende dafür die jeweiligen lokalen Administrationskonten. Melde hier kein Tier-0-Konto an.

```powershell
Resolve-DnsName adcs01.firma.test
certutil -config "adcs01.firma.test\LAB-ROOT-CA" -ping
gpupdate /target:computer /force
gpresult /scope computer /r
certutil -pulse
```

5. Warte auf die Verarbeitung. Aktualisiere `certlm.msc`. Prüfe auf ADCS01 in `certsrv.msc` zusätzlich **Ausgestellte Zertifikate**. Vergleiche Antragsteller, Vorlage, Seriennummer und Ausgabezeitpunkt lokal. Der Befehl `-pulse` stößt die Verarbeitung lediglich an.
6. Auf WS02 im Computerspeicher **Eigene Zertifikate → Alle Aufgaben → Neues Zertifikat anfordern** öffnen. Wähle die Active-Directory-Registrierungsrichtlinie und lasse auch nicht verfügbare Vorlagen anzeigen. Prüfe die Begründung zur Vorlage. Bei verfügbarer Registrierung den Test als Fehler markieren und abbrechen. Bei fehlender Vorlage die Publikation und die effektiven Berechtigungen der Vorlage für WS02 gesondert prüfen. Das bloße Fehlen eines Zertifikats liefert keinen Nachweis für eine wirksame Zugriffsbeschränkung.
7. Hebe nach dem Vergleich die befristete CA-Regel für WS02 auf, schließe nur die zugehörigen Zustände auf FW01 und kontrolliere das Regelprotokoll. Prüfe, dass WS01 weiterhin die CA erreicht.

| Befund | WS01 | WS02 |
| --- | --- | --- |
| CA-RPC während des Vergleichs | Erreichbar | Erreichbar |
| `LAB-Pilot-Zertifikat` angewendet | Ja | Nein |
| Direkte Mitgliedschaft in `GG_Zertifikat` | Ja | Nein |
| Registrierungsrecht auf `LAB-Computer` | Ja | Nein |
| Neu ausgestelltes Zertifikat dieser Vorlage | Genau das Pilotzertifikat prüfen | Keines |

**Auf WS01 prüfen** · Das Zertifikat befindet sich im Computerspeicher, hat einen zugeordneten privaten Schlüssel, enthält `ws01.firma.test` als DNS-Namen, wurde von `LAB-ROOT-CA` ausgestellt und erlaubt Clientauthentifizierung. Prüfe die aktuelle Gültigkeit und den Zertifizierungspfad. Exportiere bei Bedarf ausschließlich den öffentlichen Teil als `WS01.cer` in einen privaten Prüfordner und führe dort `certutil -verify -urlfetch .\WS01.cer` aus. Prüfe zuvor, dass die eingetragenen Abrufpfade zum Labor gehören. Fehler bei der Sperrlistenprüfung separat dokumentieren. Keine Zertifikatsprüfung deaktivieren.

**Wenn die Ausstellung ausbleibt** · Vergleiche die wirksame Computerrichtlinie, den letzten Neustart nach der Gruppenänderung, die Vorlagenrechte und die Veröffentlichung auf der CA. Suche im Anwendungsprotokoll des Clients nach **CertificateServicesClient-AutoEnrollment** und auf der CA nach fehlgeschlagenen Anforderungen. Ein erfolgreicher DNS-Test beweist keine RPC-Verbindung. Ein erfolgreicher RPC-Test bestätigt noch keine Berechtigung. Microsoft dokumentiert die [Prüfbefehle von certutil](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/certutil).

### F · Sicherung und kontrollierter Rückbau

- Sichere über **Zertifizierungsstelle → Alle Aufgaben → Zertifizierungsstelle sichern** den privaten CA-Schlüssel mit CA-Zertifikat sowie Datenbank und Protokolle an einem separaten, geschützten Ziel. Bewahre das Sicherungskennwort getrennt auf. Sichere zusätzlich die CA-Konfiguration, `CAPolicy.inf`, die Liste der veröffentlichten Vorlagen und die zugehörigen Richtlinien. Die Vorlagen selbst liegen in AD. Beziehe sie in die Verzeichnissicherung ein. Prüfe eine Wiederherstellung nur isoliert.
- Zum Beenden der Übung zuerst die Pilot-Verknüpfung deaktivieren, WS01 aus der Gruppe nehmen, die Replikation abwarten und den Client neu starten. Entferne bei Bedarf nur die Veröffentlichung der Vorlage auf dieser CA. Das löscht weder die Vorlage im Verzeichnis noch bereits ausgestellte Zertifikate.
- Soll das Pilotzertifikat seine Gültigkeit verlieren, identifiziere es über die Seriennummer auf der CA, sperre es mit passendem Grund, veröffentliche die neue Sperrliste und prüfe die Sperrung nach Aktualisierung der Verteilung. Entferne erst danach das ausgewählte Laborzertifikat aus dem Client. Setze die CA nicht per Einzel-Snapshot zurück.
- Halte in der [Abnahme](Abnahme.md) je Rolle Prüfzeit, tatsächlich beobachteten Befund, offene Abweichung und Ergebnis des Rückwegs fest. Die [Microsoft-Anleitung zur CA-Sicherung](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority) benennt alle getrennt benötigten Bestandteile.

[Start](README.md) · [Netz](Netzwerk.md) · [Abnahme](Abnahme.md)
