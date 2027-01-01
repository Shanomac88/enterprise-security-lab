<div align="center">

# Enterprise Security Lab

**VMware Workstation · Active Directory · PKI · Netzwerksegmentierung · Wazuh**

[**Ohne VMware testen**](#simulation) · [**Schnellstart**](#schnellstart) · [**Aufbauanleitung**](Nachbau.md) · [**Prüfskript**](Test-Labor.ps1) · [**Abnahmeprotokoll**](Abnahme.md)

</div>

![Netzplan mit vier verbundenen Bereichen und einem vollständig getrennten Übungsnetz](Netzplan.svg)

> **Projektstand · Planung und Dokumentation.** Ich habe eine Umgebung mit 14 virtuellen Maschinen konzipiert. Der Netzplan zeigt eine nachbaubare Variante mit frei gewählten Laborwerten. Die vollständige Installation und der Ende-zu-Ende-Test stehen noch aus.

## Ein Fall aus dem IT-Support

**„Ich kann mich anmelden, aber ich komme nicht an die Datei.“**

Die erste Frage ist, ob der Arbeitsplatz den richtigen Server findet. Dann prüfst du die Verbindung, die Anmeldung und zuletzt die tatsächlichen Rechte. Im Lab kannst du denselben Zugriff mit zwei Testkonten vergleichen. Das eine darf eine Datei lesen, das andere muss abgewiesen werden. Anschließend suchst du den Anmeldevorgang in der zentralen Ereignisansicht.

| Versuch | Das richtest du ein | Woran du den Erfolg erkennst |
| --- | --- | --- |
| 01 · [Grundnetz](Nachbau.md#grundnetz) | Drei VMs in einem abgeschlossenen VMware-Segment | DC1, FILE1 und PC1 erreichen die freigegebenen Dienste ohne Verbindung zum Heimnetz. |
| 02 · [Domäne](Nachbau.md#domaene) | Active Directory, DNS und zwei Benutzer | PC1 findet den Domänencontroller und meldet das Testkonto an. |
| 03 · [Dateifreigabe](Nachbau.md#freigabe) | Gruppen, SMB und NTFS | Lesen erlaubt, Schreiben abgewiesen, zweites Konto ohne Lesezugriff. |
| 04 · [Zertifikate](Nachbau.md#zertifikate) | CA1 mit einer begrenzten Computervorlage | PC1 erhält ein Zertifikat mit dem richtigen Namen und Aussteller. |
| 05 · [Ereignisse](Nachbau.md#wazuh) | Wazuh-Server und Agent | Eine lokale Anmeldung lässt sich zentral wiederfinden. |
| 06 · [Ausbau](Nachbau.md#ausbau) | Zusätzliche Netzbereiche und eine virtuelle Firewall | Nur dokumentierte Verbindungen sind möglich. |
| 07 · [Abnahme](Abnahme.md) | Soll-Ist-Protokoll und Wiederanlauf | Jede Aussage hat einen Prüfweg und ein eigenes Ergebnis. |

<a name="simulation"></a>

## Acht Fälle ohne VMware ausprobieren

Du hast nur einen Laptop und PowerShell? Lade das Repository über **Code → Download ZIP** herunter, entpacke es und öffne den Ordner mit [Test-Labor.ps1](Test-Labor.ps1). Lies das Skript vor dem Start. Öffne PowerShell im selben Ordner und starte den lokalen Test.

```powershell
.\Test-Labor.ps1 -Simulation
```

Der Schalter ersetzt die DNS-, Domänen-, Netzwerk- und Dateiantworten durch feste Beispieldaten. Die Auswertung ist dieselbe wie auf PC1. Der Test benötigt keine Administratorrechte und kontaktiert keine Server. Falls eine lokale Richtlinie Skripte sperrt, lass sie unverändert und gehe die Beispiele hier durch.

**Getestet** · Alle acht Fälle liefen lokal unter PowerShell 7.7.0 durch. Unter Windows PowerShell 5.1 wurde die Syntax geprüft. Die Ausführung war dort durch die lokale Richtlinie gesperrt.

**Erwarteter Auszug**

```text
PASS  SPERRE  - Gast ohne Leserecht
...
PASS  SMB  - Gast erreicht SMB nicht
PASS  GAST  - Gast darf unerwartet lesen
PASS  RECHTE  - Leser wird abgewiesen
8/8 Simulationen bestanden. Keine VMware-Abnahme.
```

**Was bedeutet PASS bei einem Fehler?** Die Auswertung hat die vorbereitete Situation richtig erkannt. Wenn der Gast den Server gar nicht erreicht, ist die Berechtigung weiterhin unbekannt. Nur wenn der Dienst erreichbar ist, der Gast abgewiesen wird und der Leser unmittelbar davor und danach die Datei öffnen kann, ist die Gegenprobe aussagekräftig.

<details>
<summary><strong>Alle acht Fälle und ihre erwartete Diagnose</strong></summary>

| Eingabe | Diagnose | Was ich im Labor als Nächstes prüfe |
| --- | --- | --- |
| Leserkonto liest den Solltext | LESEN | Gegenprobe mit Gastkonto |
| Zugriff als Gast wird verweigert | SPERRE | Datei nochmals als Leser öffnen |
| SRV-Eintrag fehlt | DNS | DNS-Einstellung und AD-Zone |
| Vertrauensstellung gestört | KANAL | Domänenbeitritt und Uhrzeit |
| FILE1 hat eine andere IP | ADRESSE | A-Eintrag und Netzadapter |
| Gast erreicht TCP 445 nicht | SMB | Dienst und Netzwerkpfad |
| Gast kann lesen | GAST | Zu breite Gruppen- oder Ordnerrechte |
| Leser wird abgewiesen | RECHTE | Gruppenzugehörigkeit, Freigabe und NTFS |

</details>

## Schnellstart

Für den ersten Test in VMware brauchst du **drei** virtuelle Maschinen. Die restlichen elf gehören zu den späteren Übungen.

```mermaid
flowchart LR
    PC["PC1 · Arbeitsplatz"] -->|"1 · DNS und Anmeldung"| DC["DC1 · AD DS und DNS"]
    PC -->|"2 · SMB auf TCP 445"| FS["FILE1 · Freigabe Lesen"]
    PC -.->|"3 · später"| LOG["LOG1 · Wazuh"]
    classDef base fill:#133b55,color:#fff,stroke:#39b6aa
    classDef later fill:#253249,color:#fff,stroke:#b3bce0,stroke-dasharray:5 4
    class PC,DC,FS base
    class LOG later
```

1. [Netzplan in voller Größe öffnen](Netzplan.svg). In VMware ein eigenes LAN-Segment und drei Gäste einrichten. Für den Einstieg genügen zwei Windows-Server und ein domänenfähiger Windows-Client. Die [Aufbauanleitung](Nachbau.md) nennt die Laboradressen.
2. Nach dem Domänenbeitritt und dem Anlegen der Freigabe auf **PC1** als gewöhnlicher Testbenutzer anmelden.
3. [Test-Labor.ps1](Test-Labor.ps1) lokal prüfen und in einer PowerShell im Projektordner ausführen. Das Skript liest DNS, Domänenstatus und Dateizugriff. Es ändert weder Konten noch Berechtigungen.

```powershell
.\Test-Labor.ps1 -Rolle Leser
```

4. Vollständig abmelden. Als zweites Konto anmelden und `.\Test-Labor.ps1 -Rolle Gast` ausführen. Im [Prüfprotokoll](Abnahme.md) beide Ergebnisse eintragen. Das Skript kann erst in einer aufgebauten Windows-Testdomäne einen aussagekräftigen Befund liefern.

## Was verrät das Ergebnis?

| Symptom | Erste Prüfung | Darum |
| --- | --- | --- |
| Der Name von FILE1 wird nicht aufgelöst | DNS-Adresse des Clients und Host-Eintrag | Ein SMB-Recht kann einen falschen DNS-Eintrag nicht korrigieren. |
| Der Name stimmt, Port 445 bleibt zu | Serverdienst, Adapter und Firewall | Der Client erreicht die Dateifreigabe noch nicht. |
| Nur ein Konto scheitert | Gruppen im aktuellen Anmeldetoken, Freigabe und NTFS | Eine neue Gruppenmitgliedschaft wird oft erst nach erneuter Anmeldung sichtbar. |
| Das Windows-Ereignis fehlt in Wazuh | Zeitfenster, Ereigniskanal, Agent, Filter und Index | Ein laufender Agent garantiert noch keinen sichtbaren Treffer. |

<details>
<summary><strong>Welche Dateien gehören zum Projekt?</strong></summary>

| Datei | Verwendung |
| --- | --- |
| [Netzplan.svg](Netzplan.svg) | Verbindungen und Grenzen der geplanten fünf Netze |
| [Nachbau.md](Nachbau.md) | Reihenfolge, Adressplan, Einrichtung und Kontrollpunkte |
| [Test-Labor.ps1](Test-Labor.ps1) | Leseprüfung auf dem eigenen Laborclient nach der Einrichtung |
| [Abnahme.md](Abnahme.md) | Testfälle und Dokumentation der Ergebnisse |

</details>

## Grenzen des Labors

Alle Maschinen erhalten eigene Testidentitäten. Es werden keine Firmendaten oder produktiven Konten benötigt. Das [OPNsense-Heimnetz](https://github.com/Shanomac88/proxmox-homelab) ist ein separates Praxisprojekt. Die dort laufende Firewall ist kein Nachweis für eine bereits installierte Firewall im VMware-Lab.

[Zum GitHub-Profil](https://github.com/Shanomac88)
