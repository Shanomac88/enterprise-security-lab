# 01 · VMware Workstation und die Grundinstallation

[Start](README.md) · [Inventar](Nachbau.md) · [Firewall](Netzwerk.md) · [Abnahme](Abnahme.md)

**Ziel** · Die Gäste teilen sich den Rechner, aber nur die vorgesehenen virtuellen Netzwerkkarten verbinden sie. Vor der ersten Domäneninstallation kannst du jedes Netz einer Funktion zuordnen und den Aufbau wieder zurücknehmen. Diese Anleitung beschreibt einen neuen Laborhost unter Windows x64. Die Menübezeichnungen orientieren sich an der englischen Oberfläche von Workstation Pro.

![Zuordnung der sieben virtuellen Netzwerkkarten und Schalter im Virtual Network Editor](Adapter.svg)

*Abbildung 1. Lesebeispiel für den Virtual Network Editor und die Hardwareliste von FW01. Es ist eine beschriftete Zeichnung, kein Screenshot einer abgenommenen Installation.*

## Vor dem Download

1. **Hardware prüfen.** Im Task-Manager unter Leistung → CPU muss die Virtualisierung aktiviert sein. Unter Systeminformationen Windows-Version, Architektur und verfügbaren Speicher festhalten. Bei fehlender Unterstützung die Anleitung des PC-Herstellers prüfen. Sicherheitsfunktionen des Hosts bleiben aktiv. Bei einer inkompatiblen Kombination aus Hypervisor und Gast zuerst die Kompatibilität der konkreten Workstation-Version prüfen.
2. **Speicher planen.** Im [Inventar](Nachbau.md) nur die gleichzeitig benötigten Gäste addieren. Die virtuelle Größe einer dünn bereitgestellten Disk ist ihre mögliche Größe. Updates, Ereignisarchive und Snapshots brauchen zusätzlichen realen Platz. Nie alle Maschinen auf einmal starten, wenn der Host dann auslagert. Ein durch Speicherdruck stehender DC sieht im Client häufig wie ein DNS-Fehler aus.
3. **Medien beschaffen.** Workstation Pro aus dem Broadcom-Portal, OPNsense als amd64-DVD-Image, [Windows Server 2022](https://www.microsoft.com/en-us/evalcenter/evaluate-windows-server-2022) mit Desktopdarstellung, [Windows 11](https://www.microsoft.com/en-us/evalcenter/evaluate-windows-11-enterprise) in einer domänenfähigen Edition, [Ubuntu Server 24.04 LTS](https://ubuntu.com/download/server) und SQL Server Developer für Entwicklung und Test vorbereiten. Nur rechtmäßig nutzbare, noch gültige Medien einsetzen. Die beiden Übungsmaschinen verwenden hier ebenfalls Ubuntu Server. Die Version der VM-Hardware, Buildnummern der Gäste und Ablauftermine der Evaluierungen privat festhalten.
4. **Herkunft prüfen.** Bei vom Anbieter veröffentlichten Prüfsummen den exakten Dateinamen und die richtige Version abgleichen. Unter Windows im Downloadordner etwa `Get-FileHash .\Medium.iso -Algorithm SHA256` mit dem echten Dateinamen aufrufen. Bei signierten Programmen Eigenschaften → Digitale Signaturen öffnen. Beschädigte oder unerwartet signierte Dateien ersetzen.
5. **Arbeitsordner trennen.** Für ISOs, VMs und Wiederherstellungen separate Verzeichnisse auf einem geeigneten lokalen Datenträger anlegen. Pro VM ein eigener Ordner. Laufende VM-Dateien gehören weder in ein synchronisiertes Verzeichnis noch in Git. Wiederherstellungsschlüssel für verschlüsselte VMs getrennt sichern. Die Disk allein ist bei einem virtuellen TPM kein vollständiger Wiederanlaufplan.

## Workstation einrichten

1. Auf dem eigenen Testhost den signaturgeprüften Workstation-Pro-Installer öffnen, Voraussetzungen und Lizenz lesen, Standardkomponenten der Desktopinstallation auswählen. Wenn ein Neustart erforderlich ist, erst danach fortfahren.
2. Workstation Pro starten. Unter **Help → About** die Version erfassen. Unter **Edit → Preferences → Workspace** den lokalen VM-Ordner auswählen. Automatisches Starten der Labor-VMs vermeiden.
3. Unter **Edit → Virtual Network Editor → Change Settings** die bestehenden Einträge prüfen. Vorhandene virtuelle Netze können bereits von anderen VMs benutzt werden. In diesem Fall einen eigenen freien Laborhost verwenden oder die Nummern durchgängig neu zuordnen. Kein „Restore Defaults“ auf einem belegten Host.
4. Vor der Anlage der Netze `Get-NetRoute -AddressFamily IPv4` und `Get-NetIPConfiguration` nur lokal ansehen. Bei Überschneidungen mit Heimnetz, VPN, Docker oder VMnet8 neue freie Bereiche wählen und **alle** Verweise einschließlich Prüfschema entsprechend anpassen. Die Skripte und Beispiele gehen von den hier dokumentierten Standardwerten aus.

<a name="netze"></a>

## Die sieben Netze vorbereiten

**VMnet8** bleibt das vorhandene NAT-Netz von VMware mit DHCP. Nur der WAN-Adapter von FW01 wird hier angeschlossen. Kein Portforwarding anlegen. Für den vollständig internen Aufbau kann der WAN-Adapter zunächst getrennt bleiben. NAT allein verhindert keinen ausgehenden Zugriff auf das Heimnetz.

Unter **Add Network** jeweils das freie VMnet auswählen. **Host-only** einstellen, die Subnetzadresse und Maske `255.255.255.0` setzen. **Use local DHCP service** ausschalten. **Connect a host virtual adapter to this network** nur für VMnet1 aktivieren. Dann **Apply** und die Zuordnung erneut ablesen. Ein Netz ohne Hostadapter kann in der Liste als Custom erscheinen.

| Virtuelles Netz | Netzadresse | Hostadapter | VMware-DHCP | Teilnehmer |
| --- | --- | --- | --- | --- |
| VMnet1 | 172.22.10.0/24 | ja, .254 | aus | FW01, DC01, DC02, ADCS01, FILE01, SQL01 |
| VMnet2 | 172.22.20.0/24 | nein | aus | FW01 und drei Windows-Clients |
| VMnet3 | 172.22.30.0/24 | nein | aus | FW01 und JUMP01 |
| VMnet4 | 172.22.40.0/24 | nein | aus | FW01 und SIEM01 |
| VMnet5 | 172.22.50.0/24 | nein | aus | FW01 und WEB01 |
| VMnet6 | 172.22.60.0/24 | nein | aus | nur die zwei Übungsgäste. Adapter 7 an FW01 bleibt physisch getrennt |
| VMnet8 | vom Host vorgegeben | VMware-Standard | an | nur FW01-WAN als Labor-VM |

**Adresskonflikt vermeiden.** Im Host über `ncpa.cpl` ausschließlich den virtuellen Adapter für VMnet1 öffnen. In dessen IPv4-Eigenschaften die freie Adresse `172.22.10.254` mit der Maske oben setzen. Gateway und DNS leer lassen. `.1` ist für die Firewall reserviert. Kein Bridging, keine Internetverbindungsfreigabe und kein Routing zwischen Hostadaptern. Der Host hat damit direkten Zugang zum Serversegment. Beschränke ihn mit der Gastfirewall und verwende ausschließlich einen vertrauenswürdigen Laborhost.

```powershell
Get-NetAdapter | Where-Object InterfaceAlias -like '*VMnet*' |
    Select-Object Name, Status, InterfaceDescription
Get-NetIPAddress -AddressFamily IPv4 |
    Where-Object InterfaceAlias -like '*VMnet*' |
    Select-Object InterfaceAlias, IPAddress, PrefixLength
```

**Soll** · VMnet1 hat .254/24. Für VMnet2 bis 6 existiert kein Hostadapter. Bei abweichenden Namen die grafische Zuordnung prüfen. Ein zusätzlicher virtueller Adapter für ein fremdes Projekt wird nicht verändert. Hostzugriff auf VMnet1 ist eine bewusste Ausnahme. Die Trennung von VMnet6 ist im Editor und anschließend nochmals in der VM-Hardwareliste zu prüfen.

<a name="gast"></a>

## Einen Gast erstellen

1. **File → New Virtual Machine → Custom** wählen. Eine Hardwarekompatibilität einsetzen, die der installierte Host unterstützt. **I will install the operating system later** verhindert automatische Benutzervorgaben des Assistenten.
2. Das passende Gastbetriebssystem wählen. Für OPNsense orientiert sich die FreeBSD-64-Bit-Auswahl an der Basisversion des Images. Für Windows die konkrete Edition, für Linux Ubuntu 64-bit auswählen. Name und Ordner exakt nach [Inventar](Nachbau.md) setzen.
3. Einen virtuellen Prozessor mit der angegebenen Kernanzahl und den angegebenen RAM wählen. Eine neue virtuelle Festplatte erstellen, keinesfalls ein physisches Laufwerk einbinden. Die Zusatzplatte von FILE01 erst nach der OS-Installation anschließen. Für einen Pilotaufbau keine verschachtelte Virtualisierung aktivieren.
4. Unter **Customize Hardware → Network Adapter → Custom: Specific virtual network** das richtige VMnet setzen. Für jeden Gast außer FW01 genau eine Netzwerkkarte. Keiner dieser Gäste erhält NAT oder Bridged. Unter **CD/DVD** das geprüfte ISO auswählen und **Connect at power on** setzen. Gemeinsame Ordner, nicht benötigte USB-Geräte, Zwischenablage und Drag-and-drop für die Übungsmaschinen deaktivieren.
5. Für Windows 11 UEFI, Secure Boot und virtuelles TPM 2.0 verwenden. Je nach Workstation-Version muss zuerst unter **Options → Access Control** die erforderliche Verschlüsselung eingerichtet werden. Den Wiederherstellungsschlüssel sicher hinterlegen. Dann **Hardware → Add → Trusted Platform Module** prüfen. Fehlt die Option, Kompatibilität und Firmware prüfen, keine Installationsprüfung umgehen.
6. Vor dem Einschalten die Konfiguration mit dem Inventar vergleichen. Nach der Installation das ISO auswerfen und einen Neustart von der virtuellen Platte kontrollieren. Für Windows VMware Tools über **VM → Install VMware Tools** aus dem virtuellen Laufwerk installieren und neu starten. Für Ubuntu das Paket `open-vm-tools` aus den zugelassenen Paketquellen verwenden. In den isolierten Gästen nur zuvor bereitgestellte Medien nutzen.

<a name="vmx-pruefung"></a>

### Vor dem Start prüfen, welches virtuelle Kabel steckt

Die virtuelle Netzwerkkarte, das VMware-Netz und die IP-Adresse des Gasts sind drei getrennte Einstellungen. Ein Gast mit der richtigen Adresse im falschen VMnet erreicht sein Gateway nicht. Ein privates IP-Präfix allein belegt keine Isolation.

```mermaid
flowchart TD
  A[VM-Einstellungen: Custom und erwartetes VMnet] --> B[Virtual Network Editor: Subnetz, Hostadapter und DHCP]
  B --> C[Im Gast: Adresse, Maske und Gateway]
  C --> D{Eigener Testpfad erreichbar?}
  D -->|Ja| E[Erlaubte und gesperrte Verbindung getrennt prüfen]
  D -->|Nein| F[Zuordnung abgleichen, bevor Regeln geändert werden]
```

1. Fahre die betroffene Labor-VM ordentlich herunter. Öffne in Workstation ihre Einstellungen und notiere für jede Netzwerkkarte die zugewiesene Verbindung. Ein gewöhnlicher Gast wie WS01 hat eine Karte. FW01 hat sieben Karten. Bei FW01 bleiben WAN und Reserve im Normaltest abgekoppelt. Vergleiche die Ansicht mit dem [Adapterplan](Netzwerk.md#fw01).
2. Vergleiche das VMnet mit der Tabelle oben. Für WS01 gehört die Karte an **Custom → VMnet2**, VMware-DHCP ist dort aus und der Host hat dort keinen virtuellen Netzwerkadapter. Nutze das konkrete VMnet und den vorgesehenen Startzustand. Prüfe reservierte Adressen, bevor du den Gast einschaltest.
3. Wenn du zusätzlich die gespeicherte Zuordnung lesen möchtest, öffne PowerShell im Ordner deiner ausgeschalteten **WS01-Labor-VM**. Der folgende Aufruf zeigt ausschließlich ausgewählte Adaptereigenschaften. Er verändert die Datei nicht. Passe den Dateinamen an, falls die VMX-Datei unter einem anderen Namen gespeichert wurde.

```powershell
$vmx = Get-Item -LiteralPath '.\WS01.vmx' -ErrorAction Stop
Select-String -LiteralPath $vmx.FullName -Pattern '^\s*ethernet\d+\.(present|connectionType|vnet|startConnected)\s*=' |
    ForEach-Object { $_.Line.Trim() }
```

Bei manueller Custom-Zuweisung kann die Ausgabe für WS01 beispielsweise so aussehen. Je nach Workstation-Fassung können Standardwerte in der Datei fehlen. Für den verlässlichen Startzustand prüfe deshalb zusätzlich das Kästchen **Connect at power on** in der Oberfläche.

```text
ethernet0.present = "TRUE"
ethernet0.connectionType = "custom"
ethernet0.vnet = "VMnet2"
```

| Beobachtung | Konkreter nächster Schritt |
| --- | --- |
| Die Karte ist auf `bridged` oder auf dem allgemeinen NAT-Netz eingestellt. | In den VM-Einstellungen auf das für diesen Gast vorgesehene Custom-Netz korrigieren. WAN von FW01 gesondert nach dessen Anleitung zuweisen. |
| `vnet` zeigt auf VMnet1, obwohl hier WS01 liegen soll. | Nur die betroffene Gastkarte auf VMnet2 umstellen. Die Zuordnung im Editor anschließend erneut ablesen. |
| Karte und VMnet stimmen, der Gast zeigt aber eine andere Adresse. | Im Gast die IPv4-Adresse, die Maske und das Gateway aus dem Inventar eintragen. Prüfe auch, ob eine zweite Karte aktiv ist. |
| Das Übungsnetz erscheint als Custom, hat aber einen Hostadapter. | Im Virtual Network Editor prüfen, ob der Hostadapter für VMnet6 deaktiviert wurde. Bei FW01 kontrollieren, dass seine Reservekarte weder zur Laufzeit noch beim Start verbunden ist. |

Die VMX-Ausgabe belegt nur, was für die VM gespeichert wurde. Sie prüft weder DHCP und Host-Routing noch die tatsächliche Firewallwirkung. Starte die Gäste erst nach dem Abgleich und notiere reale Befunde in der [Abnahme](Abnahme.md#pruefliste). Technischer Hintergrund zur Custom-Zuordnung steht im [Broadcom-Forum zu VMware-Workstation-Netzen](https://community.broadcom.com/vmware-cloud-foundation/communities/community-home/digestviewer/viewthread?CommunityKey=fb707ac3-9412-4fad-b7af-018f5da56d9f&GroupId=7171&MessageKey=52c17b7d-3b13-4a8f-ace9-4479f8d91b03).

## Windows-Grundzustand vor dem Beitritt

1. Windows Server im Installer als **Desktopdarstellung** installieren. Auf dem Windows-Client eine lizenzierte Pro- oder Enterprise-Edition mit einem unterstützten betrieblichen Einrichtungsweg verwenden. Für eine Edition, die bei der Einrichtung eine Onlineverbindung benötigt, die Bereitstellung vor der Aufnahme ins isolierte Labor nach Herstellervorgabe abschließen. Keine persönlichen Konten oder produktiven Mandanten in das Lab übernehmen.
2. Nur die neue leere virtuelle Systemplatte auswählen. Ein eindeutiges lokales Administratorkonto absichern, aktuelle Sicherheitsupdates aus einer vertrauenswürdigen Quelle installieren und ausstehende Neustarts abschließen. Danach über `sysdm.cpl` unter Computername → Ändern den Namen der VM festlegen und neu starten. Noch in der Arbeitsgruppe bleiben.
3. Unter `ncpa.cpl` am **einzigen** Laboradapter Eigenschaften → Internetprotokoll Version 4 → Eigenschaften. Vollständige Tabellenadresse, Maske `255.255.255.0` und das Gateway des Segments eintragen. DC01 vor seiner Hochstufung auf seine eigene statische Adresse als DNS setzen. DC02 vor seinem Beitritt ausschließlich auf DC01. Erst nach geprüfter Replikation beide DCs bei den Mitgliedern eintragen. Kein öffentlicher DNS als Ausweichserver für Domänenmitglieder.
4. `hostname`, `Get-NetIPConfiguration`, `Get-Date` und `Get-NetConnectionProfile` prüfen. Zeit und Zeitzone angleichen. Eine automatisch vergebene Adresse mit 169.254 am Anfang oder ein zweiter Standardweg ist ein Abbruchgrund. Windows-Firewall für alle Profile aktiv lassen. Vor dem ersten Rollenwechsel eine ausgeschaltete Basiskopie mit Namen und Datum sichern.

<a name="beitritt"></a>

## Gemeinsamer Domänenbeitritt

**Gilt für** JUMP01, ADCS01, FILE01, SQL01, WS01, WS02 und WS03. DC01 erzeugt die Domäne. Für DC02 gilt die eigene [Anleitung zur Replikation](Identitaet.md#dc02). WEB01, SIEM01 und die beiden isolierten Gäste bleiben außerhalb der Domäne.

1. Firewall und DCs starten, die [Konten und OUs](Identitaet.md#konten) vorbereiten. Als lokaler Administrator des neuen Mitglieds die drei Prüfungen ausführen.

```powershell
Resolve-DnsName -Type SRV _ldap._tcp.dc._msdcs.firma.test -Server 172.22.10.10
Resolve-DnsName -Type SRV _ldap._tcp.dc._msdcs.firma.test -Server 172.22.10.11
Test-NetConnection dc01.firma.test -Port 445
```

2. Beide DNS-Server sollen die Domänendienste ausweisen. `TcpTestSucceeded` muss für SMB wahr sein. Das ist eine Vorprüfung. Ein offener Port allein beweist weder einen Beitritt noch eine funktionierende Gruppenrichtlinie.
3. Über `sysdm.cpl` → Computername → Ändern → Domäne `firma.test` eintragen. Ein für den Beitritt der konkreten Maschine autorisiertes Laborkonto verwenden. Dialog bestätigen, Neustart abwarten. In `dsa.msc` den Computer anhand des Namens prüfen und in die Ziel-OU aus dem [Inventar](Nachbau.md) verschieben. Für Clients unbedingt die richtige Unter-OU wählen.
4. Am Mitglied mit dem vorgesehenen Konto anmelden. Als berechtigter lokaler Administrator `gpupdate /force` ausführen. Nach einem weiteren Neustart kontrollieren.

```powershell
(Get-CimInstance Win32_ComputerSystem).Domain
Test-ComputerSecureChannel
gpresult /scope computer /r
w32tm /query /source
```

**Soll** · Domäne `firma.test`, Kanal `True`, nur Richtlinien des passenden Bereichs und eine plausible Zeitquelle. Bei fehlender Berechtigung die Prüfung unter dem dafür vorgesehenen lokalen Administratorkonto wiederholen. Keine Testnutzer hochstufen. Bei Fehler zuerst Adapter, SRV-Auflösung, Uhrzeit und [RPC-Regeln](Netzwerk.md) prüfen. Vorhandene Computerobjekte weder ungeprüft löschen noch wiederverwenden.

## Ubuntu-Grundzustand

Ubuntu Server 24.04 LTS per ISO starten, Sprache und Tastatur wählen, die einzige Schnittstelle über **Edit IPv4 → Manual** konfigurieren. Im Feld Subnet steht die Netzadresse mit Präfix, bei Address die Hostadresse. Bei SIEM01 und WEB01 das jeweilige Gateway und für Installationspakete einen freigegebenen Resolver über die begrenzte Wartungsregel verwenden. Bei den zwei isolierten Gästen bleiben Gateway, DNS und Proxy leer. Installation ohne Spiegel fortsetzen, wenn nur das Installationsmedium zur Verfügung steht.

Nur die neue leere virtuelle Platte verwenden. Maschinenname nach Tabelle, separates Laborkonto, keine unnötigen Serverrollen oder automatisch importierten Schlüssel. Nach dem Neustart `ip -br address`, `ip route`, `hostnamectl` und `timedatectl` prüfen. Unter **VM Settings** das ISO trennen. Bei fehlenden Paketen ein genehmigtes Offline-Medium bereitstellen. Die Isolationsgrenze bleibt bestehen.

## Sicherung vor der ersten Rolle

Eine ausgeschaltete VM über **VM → Snapshot → Take Snapshot** eindeutig benennen, etwa `WS01-vor-Beitritt`. Ein Snapshot hängt von seiner Basiskette ab. Für ein Backup die vollständig heruntergefahrene Maschine einschließlich VM-Konfiguration, Datenträgerkette und benötigtem TPM-/Schlüsselmaterial getrennt sichern. Wiederherstellung zuerst ohne verbundenen Netzwerkadapter in einem anderen Ordner testen. Niemals Original und Kopie mit derselben Identität gleichzeitig starten. Bei AD, PKI und SQL haben die rollenbezogenen Sicherungen Vorrang.

**Weiter** · [FW01 installieren und Regeln setzen](Netzwerk.md)

### Nachschlagen

[Broadcom zur Installation](https://community.broadcom.com/vmware-cloud-foundation/blogs/jahnin-rajamoni/2026/12/01/installing-vmware-workstation-pro) · [Virtual Network Editor](https://community.broadcom.com/vmware-cloud-foundation/blogs/jahnin-rajamoni/2026/12/02/using-the-virtual-network-editor-in-vmware-workstation) · [Windows 11 als Gast](https://community.broadcom.com/vmware-cloud-foundation/blogs/jahnin-rajamoni/2026/12/02/installing-windows-11-as-a-guest-os-on-vmware-workstation-pro-player-and-fusion) · [Domänenbeitritt](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/join-computer-to-domain)
