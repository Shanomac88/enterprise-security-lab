# 02 · FW01 mit OPNsense

[Übersicht](README.md) · [Vor dem Start](VMware.md#netze) · [Inventar](Nachbau.md) · [Abnahme](Abnahme.md)

<a name="fw01"></a>

## FW01 · Die Grenze zwischen den Netzen

**Frage** · WS01 erreicht die Dateifreigabe. Warum erreicht derselbe Client die Datenbank nicht? Auf FW01 entscheidest du abhängig von Quelle, Ziel und Dienst. Wenn zwei Gäste denselben virtuellen Switch verwenden, sieht FW01 deren direkte Verbindung allerdings nie.

**Voraussetzungen** · VMware-Netze aus [Kapitel 1](VMware.md), ein geprüftes OPNsense-amd64-Installationsmedium, Zugriff auf die VM-Konsole. Für das Beispiel 2 vCPU, 4 GiB RAM und 40 GiB virtuelle Disk. Für aufwendige Auswertungen zusätzliche Ressourcen planen. Die Werte sind Vorschläge. Eine zweite, bereits eingerichtete OPNsense im Heimnetz wird hier nicht berührt.

![Virtuelle Kabel vom WAN bis zum abgetrennten Reserveadapter](Adapter.svg)

*Jede Zeile steht für eine virtuelle Netzwerkkarte, nicht für ein 802.1Q-Tag. Die Labornetze benötigen weder einen physischen Trunk noch VLAN-Unterinterfaces.*

### Die Adapter sicher zuordnen

1. Die VM nach [VMware → Gast erstellen](VMware.md#gast) vorbereiten. Im ausgeschalteten Zustand unter **VM Settings → Add → Network Adapter** sechs zusätzliche Karten anlegen. Bei jeder Karte die Zuordnung **Custom** kontrollieren. Für den dokumentierten Aufbau sind VMXNET3-Adapter vorgesehen. Die Modellwahl hängt von Gastprofil und Workstation-Version ab. Wenn ein anderes unterstütztes Modell vorliegt, die Abweichung im Abnahmebogen dokumentieren. Keine Gerätebezeichnungen aus einem anderen Hypervisor übernehmen.
2. Unter **Advanced** die generierte MAC jeder Karte lokal in einer Zuordnungstabelle festhalten. Keine MAC-Adressen veröffentlichen. Adapter 1 bis zum Wartungsfenster getrennt lassen. Bei Adapter 7 sowohl **Connected** als auch **Connect at power on** abwählen. Die Netze sind auch bei ausgeschaltetem WAN vollständig nutzbar.
3. Das entpackte DVD-ISO am virtuellen Laufwerk anschließen. Von diesem Medium starten. In der Konsole die im Installer angezeigten Schnittstellen mit der Liste vergleichen. Falls unklar, in der Konsole die Linkzustände ansehen und genau eine unkritische Laborkarte verbinden oder trennen. Keine fremden Adapter anfassen.

| Adapter | VMware | OPNsense | IPv4 | Zustand während des Normaltests |
| --- | --- | --- | --- | --- |
| 1 | VMnet8 | WAN | DHCP, nur Wartung | getrennt |
| 2 | VMnet1 | LAN / SERVER | 172.22.10.1/24 | aktiv |
| 3 | VMnet2 | CLIENT | 172.22.20.1/24 | aktiv |
| 4 | VMnet3 | ADMIN | 172.22.30.1/24 | aktiv |
| 5 | VMnet4 | LOG | 172.22.40.1/24 | aktiv |
| 6 | VMnet5 | DMZ | 172.22.50.1/24 | aktiv |
| 7 | VMnet6 | Reserve | keine | getrennt und nicht zugewiesen |

### Vom Installer bis zur Weboberfläche

1. Im Live-System den Installer laut [OPNsense-Installationsanleitung](https://docs.opnsense.org/manual/install.html) aufrufen. Tastaturlayout prüfen, eine geführte Installation auf die **eine neue virtuelle 40-GiB-Disk** wählen. Für das Beispiel genügt UFS. Zielgröße und Gerätenamen nochmals prüfen. Bei mehreren unbekannten Datenträgern abbrechen. Eigenes Administrationskennwort festlegen.
2. Nach Abschluss das virtuelle Medium auswerfen. Von der Festplatte starten. Im Konsolenmenü **Assign interfaces** wählen. Keine LAGGs oder VLANs anlegen. Die ermittelten Karten für WAN und LAN explizit zuweisen. Die verbleibenden aktiven Karten in Tabellenreihenfolge als optionale Interfaces ergänzen. Adapter 7 nicht aufnehmen. Den Hostnamen FW01 später im Assistenten setzen.
3. Über **Set interface IP address** die LAN-Adresse 172.22.10.1 mit Präfix 24 festlegen. Kein Upstream-Gateway auf LAN. Keine interne DHCP-Verteilung, keinen Wechsel auf HTTP. Für diese IPv4-Übung keine IPv6-Routerankündigungen oder IPv6-Durchleitung einrichten. Die Windows-Gäste benötigen dafür keine Deaktivierung ihres IPv6-Stacks.
4. Vom Host am Adapter 172.22.10.254 die Weboberfläche über `https://172.22.10.1` öffnen. Geräteidentität und Zertifikat über einen vertrauenswürdigen lokalen Weg vergleichen. Bei Abweichung anhalten. Im Wizard Systemnamen und Zeitzone setzen. Der WAN-Port darf erst im Wartungsfenster eine Adresse beziehen. Kein Fernzugriff über WAN.
5. Unter **Interfaces → Assignments** die vier aktiven optionalen Karten anhand ihrer MAC bestätigen. Jedes Interface öffnen, aktivieren, Beschreibung aus der Tabelle vergeben, IPv4 auf Static setzen und die jeweilige .1 mit Präfix 24 speichern. Keines erhält ein Upstream-Gateway. **Apply** ausführen. Die Gateway-Auswahl für die internen Interfaces bleibt leer.
6. Unter **Interfaces → Settings** die von OPNsense empfohlenen Einstellungen für virtuelle Adapter prüfen. Hardware-Offloading insbesondere vor einem IDS-Versuch mit der Anleitung vergleichen. Unter **Services** kontrollieren, dass weder Dnsmasq noch Kea oder ein anderer DHCP-Dienst in den Laborsegmenten Adressen verteilt.
7. Unter **System → Configuration → Backups** einen geschützten Export der Grundkonfiguration außerhalb des Git-Verzeichnisses sichern. Die Konsole offen behalten. Auf **LAN** vor dem Entfernen einer breiten voreingestellten Pass-Regel erst eine explizite Verwaltungsregel von 172.22.10.254 zur LAN-Adresse auf TCP 443 anlegen, anwenden und in einer zweiten Sitzung testen. Die Schutzregel gegen Aussperren kann weitere LAN-Teilnehmer zulassen. Das bleibt eine dokumentierte Ausnahme des gemeinsamen Servernetzes. Die GUI ausschließlich auf LAN binden. Keine Berechtigung aus dem Clientnetz ableiten.

### Ein Regelsatz, den man prüfen kann

Unter **Firewall → Aliases** die Adressen aus dem [Inventar](Nachbau.md) übernehmen. Typ Hosts für einzelne Systeme oder Gruppen, Typ Ports für Dienstlisten. Nicht den gesamten Serverbereich als Ziel einsetzen, wenn ein Dienst nur auf zwei Adressen liegt.

| Alias | Inhalt |
| --- | --- |
| DC_PAIR | 172.22.10.10, 172.22.10.11 |
| WS_ALL | 172.22.20.21, 172.22.20.22, 172.22.20.23 |
| PILOT | 172.22.20.21 |
| CA_HOST, FILE_HOST, SQL_HOST | drei getrennte Aliase mit 172.22.10.40, 172.22.10.30 und 172.22.10.50 |
| PAW, SIEM, WEB | drei getrennte Aliase mit 172.22.30.10, 172.22.40.10 und 172.22.50.10 |
| AD_TCP | 53, 88, 135, 389, 445, 464, 3268, 49152:65535 |
| AD_UDP | 53, 88, 123, 389, 464 |
| CA_RPC | 135, 49152:65535 |

Unter **Firewall → Rules** das **eingehende** Interface wählen. Die Reihenfolge gilt pro Interface. Für jede Tabellenzeile nur die genannten Ziele freigeben. Bei mehreren Protokollen getrennte Regeln anlegen. IP-Version IPv4, Quellport beliebig, Zielport wie angegeben. Keine Gateway-Gruppe und kein internes NAT auswählen. Eindeutige Beschreibungen wie `CLIENT-WS-FILE-SMB` und für den Test Logging setzen.

| Eingang | Quelle | Ziel | Dienst und Bedingung |
| --- | --- | --- | --- |
| LAN | Host .254 | LAN-Adresse | TCP 443 für die lokale Verwaltung |
| CLIENT | WS_ALL | DC_PAIR | AD_TCP und AD_UDP |
| CLIENT | WS_ALL | FILE_HOST | TCP 445 für die SMB-Gegenprobe |
| CLIENT | PILOT, zusätzlich WS02 während der Gegenprobe | CA_HOST | CA_RPC zur Anforderung, WS02 danach entfernen |
| CLIENT | WS03 | SIEM | TCP 443 nur zur Einsicht in das Dashboard |
| CLIENT | WS03 | WEB | TCP 443 für die interne DMZ-Probe |
| CLIENT | PILOT | SIEM | TCP 1514, zusätzlich 1515 nur zur Registrierung |
| ADMIN | PAW | DC_PAIR | AD_TCP, AD_UDP und TCP 9389 für AD-Webdienste |
| ADMIN | PAW | CA_HOST | CA_RPC nur bei Bedarf für die PKI-Verwaltung |
| LAN | ausgewählte Windows-Agenten | SIEM | TCP 1514, temporär TCP 1515, nur bei erweitertem Rollout |
| LAN, CLIENT, ADMIN, LOG, DMZ | sonstige Quellen | beliebig | übrige Verbindungen blockieren und im Test gezielt protokollieren |
| WAN | beliebig | interne Ziele | keine Freigaben, keine NAT-Portweiterleitungen |

**Warum die höheren Ports?** RPC beginnt am Endpoint Mapper auf TCP 135. Erst danach wird der dynamische Zielport ausgehandelt. Nur DNS und Kerberos zuzulassen genügt für den vollständigen Beitritt oder die Zertifikatsregistrierung nicht. Die dynamische Portspanne gilt für die hier gewählten Windows-Versionen. Nur für die erforderlichen Zielhosts öffnen. LDAPS und verschlüsselter globaler Katalog auf 636 und 3269 sind getrennte Dienste. Nur bei eingerichteter TLS-Vertrauenskette und nachgewiesenem Bedarf hinzufügen. Den kompletten Anwendungsfall anhand der [Microsoft-Dienstmatrix](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/config-firewall-for-ad-domains-and-trusts) abprüfen.

**Wichtig für Nachbauer** · Die Verwaltung über RSAT erfolgt auf JUMP01, die lokale SQL-Einrichtung auf SQL01. Die Oberfläche des SIEM kann für die Übung über die lokale Konsole einer eigens freigegebenen Station geöffnet werden. Für den hier beschriebenen Browserzugriff allein WS03 → SIEM TCP 443 erlauben und zusätzlich den Empfang am Linux-Host begrenzen. Weder der SQL-Dienst noch die Wazuh-API werden im gesamten Clientnetz freigegeben. Die Verwaltungsstation für die Domäne dient nicht zum allgemeinen Surfen.

Das Syslog von FW01 an SIEM01 wird auf der Firewall selbst erzeugt. Es ist kein weitergeleitetes Paket von einem Client. Als Quelladresse die LOG-Adresse 172.22.40.1 verwenden und am Empfänger ausschließlich diese Adresse zulassen. Für die DMZ-Probe den Testnamen auf WS03 über einen auf DC01 angelegten DNS-Eintrag auflösen. WEB01 benötigt dafür keinen Zugriff auf die Domäne.

### Kontrolliertes Wartungsfenster

Für die Installation bevorzugt Offline-Medien verwenden. Falls ein Paketdienst Internet benötigt, vorübergehend am Eingang seines Netzes nur den betroffenen Gast zum festgelegten Paketspiegel und dessen DNS- und Zeitquelle freigeben. Lokale, vorgeschaltete, private, Link-Local- und VPN-Netze einschließlich des eigenen Hosts als Ziele sperren. Keine Regel „alle nach überall“. Für wechselnde Herstellerziele einen kontrollierten Paketproxy oder eine lokale Paketquelle verwenden. Die Wartungsregel gehört vor die Standardsperre und nach die Schutzregeln.

Erst dann **Adapter 1** mit VMnet8 verbinden. WAN-Lease, Default Route, automatische ausgehende NAT-Regel und Zeit prüfen. NAT kann eine private WAN-Adresse liefern. Die Sicht auf das vorgelagerte Netz bleibt eingeschränkt. Nach dem Update Regel entfernen, nur die zugehörigen Zustände schließen und Adapter 1 trennen. Erneut DNS, SMB und Webzugriff im Labor prüfen. VMnet6 bleibt während des gesamten Vorgangs getrennt.

### Regeln prüfen, bevor man sie für wirksam hält

```mermaid
flowchart TD
    A["WS01 fordert Datei an"] --> B{"Gleiches VMnet wie das Ziel?"}
    B -->|Ja| C["Direkter Weg · Firewall des Gastes prüfen"]
    B -->|Nein| D["FW01 · eingehende Regel auf CLIENT"]
    D --> E{"Ziel FILE01 und TCP 445 erlaubt?"}
    E -->|Nein| F["Block im Live View mit Zeit und Regel"]
    E -->|Ja| G["Verbindungszustand und Serverfirewall"]
    G --> H["SMB-Freigabe und NTFS-Rechte"]
```

*Abbildung 2. Die Netzwerkfreigabe erlaubt die Verbindung. Wer die Datei lesen darf, entscheidet FILE01.*

1. Direkt nach der Installation vom Host `Test-NetConnection 172.22.10.1 -Port 443` ausführen. Vom Client später denselben Test wiederholen. Der Host soll verbinden, der Client scheitern. Unter **Firewall → Log Files → Live View** nach Clientadresse filtern, Ziel und auslösende Sperrregel notieren.
2. Wenn FILE01 bereit ist, auf WS01 `Test-NetConnection file01.firma.test -Port 445` prüfen. Danach den Gasttest im [Dateikapitel](Dienste.md#file01) durchführen. Ein verweigerter Dateizugriff trotz offenem Port ist die beabsichtigte Unterscheidung.
3. Bei laufendem WEB01 vom freigegebenen WS03 TCP 443 prüfen. Gleich danach vom WS01 dieselbe IP und denselben Port testen. Nur die erste Verbindung darf zustande kommen. Alte Browser-Sitzungen schließen und für den Folgetest einen neuen Verbindungsaufbau verwenden.
4. Für SQL01 auf dem Server lokal die Datenbankbereitschaft nachweisen. Vom WS01 bleibt TCP 1433 gesperrt. Die Sperrregel in FW01 muss zum Versuch passen. Ein fehlender SQL-Listener wäre keine ausreichende Gegenprobe.
5. **Isolationsprüfung** nur anhand der Hardwareliste, lokalen Adresskonfiguration und Routen aus [Übungsnetz](Uebungsnetz.md) vornehmen. Es gibt keinen Testverkehr aus der Übungszone in die übrigen Segmente.

### Fehlerbild und Rückweg

| Beobachtung | Erst nachsehen | Weiteres Vorgehen |
| --- | --- | --- |
| GUI nach Zuordnung unerreichbar | VMnet1, Host .254, LAN .1 und Masken | VM-Konsole öffnen, Zuordnung gegen lokale MAC-Liste korrigieren |
| AD-Beitritt klappt nur im Servernetz | SRV, Uhrzeit, Firewall-Treffer | dynamisches RPC ausschließlich zu DC_PAIR und erforderliche Windows-Regel prüfen |
| Trotz neuer Sperre funktioniert der Zugriff | laufender Zustand oder gleiches Segment | neue Sitzung aufbauen, nur den passenden Laborzustand prüfen, Gastfirewall heranziehen |
| Nach WAN-Trennung kein lokaler Name | DNS des Clients und AD-Zone | externe Abhängigkeit beseitigen, beide DCs einzeln prüfen |

**Sicherung und Wiederherstellung** · Nach erfolgreicher Probe Export mit Versionsstand und Schnittstellenzuordnung verschlüsselt ablegen. Ein Snapshot der ausgeschalteten Firewall ist ein kurzfristiger Rückweg. Eine vollständige Wiederherstellungsprobe erfolgt in einem zweiten isolierten Satz virtueller Netze, ohne verbundenes WAN. Eine kompatible Neuinstallation starten, Export unter Configuration → Backups einlesen, Interfaces anhand der neuen MACs zuordnen, GUI-Zugang und die drei Gegenproben wiederholen. Die alte und neue Firewall nie gleichzeitig im selben Segment mit .1 betreiben.

[Weiter zu DC01](Identitaet.md#dc01) · [OPNsense und Virtualisierung](https://docs.opnsense.org/manual/virtuals.html) · [Regelverarbeitung](https://docs.opnsense.org/manual/firewall.html) · [Aliase](https://docs.opnsense.org/manual/aliases.html) · [Konfigurationssicherungen](https://docs.opnsense.org/manual/backups.html)
