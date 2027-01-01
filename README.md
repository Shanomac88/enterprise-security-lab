<div align="center">

# Enterprise Security Lab

**Ein Windows-Unternehmensnetz in VMware Workstation aufbauen, absichern und prüfen**

[**Bauplan**](Nachbau.md) · [**Installationsmatrix mit 14 Gästen**](Installationsmatrix.md) · [**Alle 14 Gäste**](Nachbau.md#inventar) · [**Direkt ausprobieren**](#simulation) · [**Abnahme**](Abnahme.md)

</div>

Ein Benutzer kann sich an Windows anmelden, findet aber seine Datei nicht. Der Kollege am selben Rechner öffnet sie problemlos. Liegt es am DNS, am Anmeldevorgang, an der Firewall oder an den Dateirechten?

In diesem Labor baust du die beteiligten Dienste selbst auf. Du prüfst jeden Übergang mit einer erlaubten und einer abgewiesenen Anfrage. Zum Schluss verfolgst du ein Ereignis bis zur zentralen Auswertung und holst Daten aus einer Sicherung zurück.

[![Netzplan mit Firewall, den fünf verbundenen Bereichen und einem vollständig getrennten Übungsnetz](Netzplan.svg)](Netzplan.svg)

*Die Nummern führen über das [Inventar](Nachbau.md#inventar) zum jeweiligen Aufbau. Die letzten beiden Gäste bleiben offline. Ein Klick öffnet den Netzplan in voller Größe.*

> [!IMPORTANT]
> Dies ist ein defensiver **Nachbau mit 14 Gästen**. Der Build Guide v4.0 nennt 14 VMs. Seine Inventartabelle führt 14 Endsysteme und eine eigene Firewall-VM. Der [Quellenabgleich](Nachbau.md#quellen) zeigt alle Originalrollen und ihre Zuordnung zum Nachbau. Die Nummern 13 und 14 sind eigene Offline-Beispiele. Die vollständige VMware-Abnahme steht aus.

## Dein erster Durchlauf

Stell dir das Labor wie ein kleines Büro im Rechner vor. **WS01** ist der Arbeitsplatz, **DC01** prüft die Anmeldung und hilft dabei, Dienste im Netz zu finden. **FILE01** bewahrt die Datei auf. **FW01** entscheidet, ob die Verbindung zwischen zwei Netzen zustande kommt. **DC02** hält eine zweite Kopie des Verzeichnisses bereit. Eine VM ist hier ein eigener virtueller Rechner mit einer festgelegten Aufgabe.

1. **Nur ausprobieren** · Lade über **Code → Download ZIP** alle Dateien, entpacke sie und öffne PowerShell 7 im Ordner mit `Test-Labor.ps1`. Unter Windows kannst du im Explorer die Adresszeile dieses Ordners auswählen, `pwsh` eingeben und Enter drücken. Kontrolliere mit `Get-Item .\Test-Labor.ps1`, ob du im richtigen Ordner bist. Starte dann die [Simulation](#simulation). Acht erfolgreiche Fälle zeigen, dass du den erwarteten Fehlern die richtige Ursache zuordnen kannst.
2. **Den Dateifall in VMware nachbauen** · Plane zuerst fünf Gäste für den Dateitest. Richte FW01 und beide DCs ein, dann FILE01 und WS01. JUMP01 kommt bei Bedarf für die getrennte Identitätsverwaltung hinzu. Wenn weniger Speicher verfügbar ist, beginne mit den [kleineren Sitzungen](Nachbau.md#inventar). Prüfe erst DNS, dann den Verbindungsweg zum Server und zuletzt die Dateirechte. Öffne [die zwei Testanmeldungen](Abnahme.md#dateitest) erst, wenn die beteiligten VMs eingerichtet sind.
3. **Den restlichen Aufbau ergänzen** · Folge der Reihenfolge im [Bauplan](Nachbau.md#baufolge). Ergänze Zertifikatsdienst, Datenbank, weitere Arbeitsplätze, Protokollierung und Webdienst. Die [Abnahmeliste](Abnahme.md#pruefliste) zeigt, welchen Sollbefund du je Gast praktisch prüfen kannst.

Wenn der öffentliche Bauplan und die Originalunterlagen unterschiedlich zählen, hilft der [Quellenabgleich](Nachbau.md#quellen). Die Simulation und der tatsächliche VMware-Aufbau haben getrennte Prüfergebnisse.

## Inhaltsverzeichnis

| Kapitel | Was du einrichtest | Woran du erkennst, dass es funktioniert |
| --- | --- | --- |
| [00 · Planung](Nachbau.md) | Ressourcen, Startreihenfolge und sechs Bauphasen | Für jede Sitzung sind die benötigten Gäste und ihre Abhängigkeiten klar. |
| [01 · VMware Workstation](VMware.md) | Installation, virtuelle Netze, Windows und Ubuntu | Ein Gast startet mit der vorgesehenen Hardware im richtigen Netz. |
| [02 · OPNsense](Netzwerk.md#fw01) | FW01 mit sieben Adaptern, Aliassen und Filterregeln | Auf FW01 findest du die Regel zu einer konkreten Sperre. |
| [03 · Identität](Identitaet.md) | [DC01](Identitaet.md#dc01), [DC02](Identitaet.md#dc02), [Gruppen](Identitaet.md#konten), [JUMP01](Identitaet.md#jump01) und [ADCS01](Identitaet.md#adcs01) | Beide DCs replizieren. Nur der Pilot erhält das vorgesehene Zertifikat. |
| [04 · Anwendungen](Dienste.md) | [FILE01](Dienste.md#file01) mit NTFS und SMB, [SQL01](Dienste.md#sql01) mit gMSA | Die Datei ist nur für die richtige Gruppe lesbar. Ein Restore enthält den Testdatensatz. |
| [05 · Windows 11](Clients.md) | [WS01](Clients.md#ws01), [WS02](Clients.md#ws02), [WS03](Clients.md#ws03), GPOs und [Windows LAPS](Clients.md#laps) | Der Richtlinienvergleich erklärt die Unterschiede der drei Clients. |
| [06 · Monitoring](Monitoring.md#siem01) | SIEM01, Wazuh, Sysmon und Firewallmeldungen | Du findest den Testvorgang lokal und zentral wieder. |
| [07 · DMZ](Web.md#web01) | WEB01 mit nginx und TLS | WS03 erhält die Statusdatei. Der gleiche Weg ist für WS01 blockiert. |
| [08 · Offline-Übungen](Uebungsnetz.md) | [AUSWERT01](Uebungsnetz.md#auswert01) und [PROBE01](Uebungsnetz.md#probe01) | Doppelte Ereignisse und eine abweichende Dateiversion werden erkannt. |
| [09 · Abnahme](Abnahme.md) | Prüffälle, Störungsanalyse, Rückbau | Jede Aussage hat einen Prüfweg und ein Feld für die tatsächliche Beobachtung. |

<a name="simulation"></a>

## Acht Fälle ohne VMware ausprobieren

Du brauchst nur PowerShell 7 und die Datei [Test-Labor.ps1](Test-Labor.ps1). Lade das Repository über **Code → Download ZIP** herunter. Entpacke das Archiv, prüfe das Skript und öffne PowerShell im entpackten Ordner. Beachte die geltenden Ausführungsrichtlinien.

```powershell
.\Test-Labor.ps1 -Simulation
```

Der Schalter verwendet feste Beispieldaten. Es werden weder Anmeldungen ausprobiert noch Server kontaktiert. Der Test läuft auch ohne VMware. Die letzte Zeile eines erfolgreichen Durchlaufs lautet

```text
8/8 Simulationen bestanden. Keine VMware-Abnahme.
```

**Warum acht Fälle?** Schon ein fehlender DNS-Diensteintrag kann verhindern, dass die Prüfung überhaupt bis zur Datei gelangt. Eine korrekt verweigerte Berechtigung und ein nicht erreichbarer Server sind zwei verschiedene Befunde. Die [Testmatrix](Abnahme.md#simulation) zeigt die Unterscheidung.

## Schnellstart

1. **Nur den Dateifall nachbauen** · [Workstation](VMware.md) und [FW01](Netzwerk.md) einrichten. Danach [DC01 und DC02](Identitaet.md), [Testkonten](Identitaet.md#konten), [FILE01](Dienste.md#file01) und [WS01](Clients.md#ws01) vorbereiten. Die PKI- und LAPS-Abschnitte zunächst auslassen.
2. **Den Unterschied belegen** · Mit zwei getrennten Anmeldungen dieselbe Datei prüfen. Lokal auf WS01 den [Live-Test](Abnahme.md#dateitest) erst nach Kontrolle der Testdomäne ausführen.
3. **Den vollständigen Aufbau ergänzen** · Zum [Bauplan](Nachbau.md#baufolge) zurückkehren. Die übersprungenen Phasen nachholen, dann Zertifikate, SQL, Clientrichtlinien, Monitoring und DMZ zusammenführen.

[![Zuordnung der sieben virtuellen Netzadapter für OPNsense](Adapter.svg)](Netzwerk.md)

*Installationshilfe · Vergleiche die tatsächlich erkannten Adapter in VMware und OPNsense anhand der lokalen MAC-Adressen. Die Reihenfolge im Gast kann abweichen.*

## Prüfstand und Grenzen

| Status | Umfang |
| --- | --- |
| **Schritt beschrieben** | Alle 14 Positionen des öffentlichen Nachbaus mit Einrichtung, Prüfziel und Rückweg |
| **Isoliert getestet** | Acht lokale PowerShell-Simulationen mit künstlichen Eingaben |
| **Echte VMware-Abnahme ausstehend** | Installation, Datenflüsse, Rechte, Zertifikate, Protokolle und Wiederherstellungen |

Die Zeichnungen erklären die geplante Architektur. Sie sind keine Screenshots eines laufenden Systems. Verwende eigene Testidentitäten, rechtmäßig verfügbare Installationsmedien und einen getrennten Laborbereich. Keine Bridge zum Produktivnetz einrichten. Zugangsdaten, VM-Dateien, private Schlüssel und echte Ereignisse bleiben außerhalb des Repositorys.

[Heimnetz mit Proxmox und OPNsense](https://github.com/Shanomac88/proxmox-homelab) · [Weitere Projekte](https://github.com/Shanomac88)
