# 09 · Das Labor abnehmen

[Start](README.md) · [Inventar](Nachbau.md#inventar) · [Skript](Test-Labor.ps1) · [VM-Prüfliste](#pruefliste) · [Wiederanlauf](#wiederanlauf)

Ein Test ist bestanden, wenn sich die Beobachtung unter den angegebenen Bedingungen wiederholen lässt. Trage bei einem unerwarteten Ergebnis zuerst den Befund ein. Verändere anschließend genau eine Einstellung und wiederhole denselben Test. Bei einer Gegenprobe zunächst sicherstellen, dass der Zielservice von einer erlaubten Quelle funktioniert.

| Kennzeichnung | Bedeutung im Repository |
| --- | --- |
| Schritt beschrieben | Anleitung und Sollwert liegen vor. |
| Isoliert getestet | Die lokale Skriptlogik wurde mit künstlichen Eingaben ausgeführt. |
| Echte VMware-Abnahme ausstehend | Kein bestätigtes Ergebnis für den Aufbau in laufenden VMs. Alle folgenden leeren Kontrollkästchen bleiben offen. |

<a name="simulation"></a>

## A · Welche Fehler erkennt das Skript?

Im Ordner des entpackten Repositorys `.\Test-Labor.ps1 -Simulation` in PowerShell 7 aufrufen. Das Skript ersetzt die fünf Abfragen durch lokale Funktionen. Jede Zeile vergleicht den erwarteten mit dem tatsächlichen Ausgang.

| Fall | Eingabe in der Simulation | Richtige Entscheidung |
| --- | --- | --- |
| LESEN | Leserkonto und passender Dateiinhalt | Zugriff erfolgreich |
| SPERRE | Gast bekommt eine Zugriffsverweigerung | Nur zusammen mit der positiven Leseprobe werten |
| DNS | SRV-Eintrag für DC01 fehlt | Domänensuche prüfen |
| KANAL | Vertrauensstellung fehlerhaft | Computer und Anmeldung zuerst prüfen |
| ADRESSE | FILE01 hat eine abweichende Adresse | Ziel kontrollieren und anhalten |
| SMB | Port 445 für den Gast nicht erreichbar | Kein Urteil über Dateirechte |
| GAST | Gast kann lesen | Überberechtigung untersuchen |
| RECHTE | Leser abgewiesen | Gruppen, Anmeldung und beide Rechteebenen prüfen |

**Isoliert getestet** · Alle acht simulierten Ergebnisse stimmten im lokalen Durchlauf überein. Das Skript prüft im echten Lesepfad zusätzlich den Inhalt der Datei. Eine reale Zugriffsverweigerung muss als passender Ausnahmefall zurückkommen. Andere Fehler bleiben Fehler.

<a name="dateitest"></a>

## B · Zwei Anmeldungen im isolierten Labornetz

**Nur in der gebauten Testumgebung** · Auf [WS01](Clients.md#ws01) mit der vorgesehenen Adresse, Domäne und [Freigabe](Dienste.md#file01) arbeiten. Das Skript aus einer lokal geprüften Kopie starten. Es erzeugt keine Benutzer und wechselt keine Identität.

1. Als `FIRMA\test-leser` vollständig anmelden. Prüfe mit `whoami` lokal die Sitzung. Keine Laufwerkszuordnung mit abweichenden Anmeldedaten verwenden.
2. In einem gewöhnlichen PowerShell-Fenster ausführen.

```powershell
.\Test-Labor.ps1 -Rolle Leser
```

3. Es müssen vier OK-Meldungen erscheinen. Kontrolliert werden DC01 im DNS, der sichere Kanal, Adresse und SMB-Erreichbarkeit von FILE01 sowie der Inhalt `LABOR-01`. Die Datei wird nur gelesen. Falls die Betriebssystemrichtlinie eine Abfrage untersagt, diese gesondert durch die zuständige Administration prüfen lassen. Den Testbenutzer nicht hochstufen.
4. Über **Abmelden** die Sitzung beenden. Als `FIRMA\test-gast` am selben Client anmelden. Das Skript aus demselben lokalen Stand starten.

```powershell
.\Test-Labor.ps1 -Rolle Gast
```

5. Die ersten drei Ergebnisse müssen identisch ausfallen. Die vierte Meldung bestätigt jetzt die Zugriffsverweigerung. Eine Ausnahme über einen nicht gefundenen Pfad oder eine fehlgeschlagene DNS-Auflösung ist keine bestandene Gegenprobe. Zum Schluss das Leserkonto erneut prüfen.

### Beobachtung in einen Supportbefund übersetzen

| Befund | Damit ist eingegrenzt | Nächster Schritt |
| --- | --- | --- |
| DC-Suche scheitert | Der Dateitest wurde noch nicht erreicht. | Beide AD-Resolver einzeln nach dem SRV-Eintrag fragen. |
| Nur ein Resolver liefert die richtige Antwort | Ein Problem mit dem Namensbestand ist plausibel. | Zone und Replikationszustand beider DCs prüfen. |
| Namensauflösung stimmt, aber 445 fehlt | Der Transport ist gestört. | FW01-Treffer, Serverdienst und Gastfirewall vergleichen. |
| Leser erfolgreich, Gast abgewiesen | Die konkrete Berechtigung verhält sich wie vorgesehen. | Mit sauberer Neuanmeldung und gleicher Datei bestätigen. |
| Beide lesen | Es gibt einen unerwünschten Zugriff. | Gruppenmitgliedschaft, Freigabe und NTFS-Vererbung prüfen. |

<a name="pruefliste"></a>

## C · Checkliste für die 14 Gäste

**Echte VMware-Abnahme ausstehend.** Verwende für jede Zeile eine private Kopie des Protokolls am Ende dieser Seite. Alle Vorgänge beschränken sich auf eigene Testsysteme. Bei einer Netzabweichung den Versuch anhalten, bevor weitere Gastdienste gestartet werden.

### Fundament und Verwaltung

- [ ] **Vorprüfung** · Alle VMnet-Subnetze sind eindeutig, keine Bridge, kein Portforwarding, DHCP nur im vorgesehenen NAT-Bereich. Kein Hostadapter an VMnet2 bis 6. Für jede VM stimmen Platten, RAM und Adapterzahl mit dem Inventar überein.
- [ ] **01 [FW01](Netzwerk.md#fw01)** · Sieben Karten anhand der lokalen Zuordnung kontrolliert. Reserve und Wartung getrennt. GUI aus dem vorgesehenen Verwaltungsweg erreichbar. Regel für WS03 zu WEB01 und Sperre für WS01 anhand neuer Verbindungen und Protokoll geprüft. Gesicherte Konfiguration in einer getrennten Kopie eingelesen.
- [ ] **02 [DC01](Identitaet.md#dc01)** · DNS-Zone, SRV, NETLOGON und SYSVOL vorhanden. Abfrage gegen den fest gewählten Resolver liefert beide DCs. Systemstatus gesichert und zugehörige Wiederherstellungsinformationen verfügbar.
- [ ] **03 [DC02](Identitaet.md#dc02)** · Zweiter schreibbarer DC mit DNS und globalem Katalog. Änderungen in beiden Richtungen sichtbar. Replikationsübersicht ohne Fehler. Gegenprobe mit beiden Resolvern einzeln und nach Neustart wiederholt.
- [ ] **04 [JUMP01](Identitaet.md#jump01)** · Nur VMnet3. Beide AD-Webdienste und RSAT-Abfragen erfolgreich. Die lokale Anmeldeberechtigung stimmt mit der geplanten Gruppe überein. Kein Testbenutzer an der privilegierten Station angemeldet. Unabhängiger Notfallzugang geprüft.
- [ ] **05 [ADCS01](Identitaet.md#adcs01)** · CA-Name, Gültigkeit, Kette und Sperrlisten kontrolliert. Nur vorgesehene Vorlage aktiv. WS01 erhält das passende Zertifikat. WS02 erreicht die CA während der Gegenprobe ohne Registrierungsrecht. Befristete Regel anschließend entfernt. Schlüssel- und Datenbanksicherung getrennt geprüft.

### Anwendungen und Arbeitsplätze

- [ ] **06 [FILE01](Dienste.md#file01)** · System- und Datenvolume getrennt. Leserecht über Gruppe an SMB und NTFS. Leser, Gast, Leser nacheinander getestet. Gesicherte Datei an neuem Ort samt ACL verglichen.
- [ ] **07 [SQL01](Dienste.md#sql01)** · KDS wirksam, nur SQL01 zum Abruf berechtigt. Dienst nach Neustart unter gMSA aktiv. Lokale Verbindung funktioniert. Keine externe SQL-Freigabe. Datenbank unter neuem Namen wiederhergestellt, Inhalt und Konsistenz geprüft.
- [ ] **08 [WS01](Clients.md#ws01)** · Pilot-OU und Gruppen nach Replikation verifiziert. Anmeldung, CIFS-Ticket und signierte Verbindung geprüft. Pilotzertifikat, LAPS-Erstsicherung und Ablaufwert belegt. Keine Kennwörter im Nachweis.
- [ ] **09 [WS02](Clients.md#ws02)** · Vergleichs-OU und funktionierender Domänenzugriff. Pilot-GPOs fehlen. Vorlagenberechtigung bei erreichbarer CA geprüft. Nach Ende der Ausnahme neue RPC-Verbindung blockiert.
- [ ] **10 [WS03](Clients.md#ws03)** · Support-OU, kein privilegiertes Domänenkonto. Webstatus 200, unbekannter Pfad 404, Dashboard mit korrektem Zertifikat nur lesbar. Keine allgemeine Freigabe für SQL oder SIEM-Verwaltung.

### Beobachtung und getrennte Übungen

- [ ] **11 [SIEM01](Monitoring.md#siem01)** · Vier zentrale Dienste aktiv. WS01 sendet nach Neustart über 1514. Registrierung über 1515 wieder geschlossen. Interaktive Anmeldung und Prozessstart lokal und zentral verglichen. FW01-Meldung zugeordnet. Temporäre Vollarchivierung beendet und Aufbewahrung geprüft.
- [ ] **12 [WEB01](Web.md#web01)** · Nur DMZ-Adapter und vorgesehener Listener. DNS, Zertifikatsname, Statusdatei und negativer Pfad einzeln geprüft. WS01 wird auf FW01 blockiert, WS03 bleibt zugelassen. Neuaufbau mit neuem Testzertifikat geprüft.
- [ ] **13 [AUSWERT01](Uebungsnetz.md#auswert01)** · Ergänzte Beispielrolle. Keine Standardroute und kein Uplink. Vier künstliche Zeilen ergeben drei eindeutige Vorgänge. Auswertung nach Wiederherstellung der Eingabe erneut durchgeführt.
- [ ] **14 [PROBE01](Uebungsnetz.md#probe01)** · Ergänzte Beispielrolle. Keine Verbindung nach außen. Der geänderte Stand B weicht von der Referenz ab. Der wiederhergestellte Stand A stimmt mit der Referenz überein. Original B blieb erhalten.

<a name="wiederanlauf"></a>

## D · Wiederanlauf über mehrere Dienste

1. **Ausgangslage festhalten.** Vor dem Herunterfahren den letzten erfolgreichen Dateiabruf, Testdatensatz und letzten Zeitstempel im SIEM lokal dokumentieren. Alle Sicherungen auf Vollständigkeit und Lesbarkeit prüfen. Keine echten Protokolle veröffentlichen.
2. **Geordnet ausschalten.** Folge der [Reihenfolge im Bauplan](Nachbau.md). Speichere den Laufzustand einer VM nicht als Ersatz für das Herunterfahren. Die beiden isolierten Gäste bleiben für diesen Test aus.
3. **Zeitmessung starten.** FW01, DNS und die DCs wieder anfahren. Prüfe DNS-Abfragen und Replikation. Dann die benötigten Dienste und Clients starten. Die Zeit bis zum ersten erfolgreichen Login getrennt von der Zeit bis zum ersten Dateizugriff erfassen.
4. **Daten erneut prüfen.** Wiederhole Leser- und Gastversuch sowie den SQL-Vergleich. Überprüfe ein neues Ereignis in der Zentrale. Ein alter Dashboard-Eintrag belegt keine aktuelle Zustellung.
5. **Restore separat messen.** Nutze die im jeweiligen Kapitel beschriebenen Wiederherstellungen auf einem getrennten Ziel. Erfasse Alter der Sicherung, Zeit bis zur Gebrauchsfähigkeit und Inhalt. Ein Neustart und eine Rücksicherung bekommen getrennte Zeilen.
6. **Abschließen.** Vorübergehende Regeln, Probeausnahmen, Installationsmedien und Archivierung kontrollieren. Wartungsnetz abkoppeln. Sichere den geprüften Konfigurationsstand. Bei jeder fehlenden Beobachtung den zugehörigen Punkt offen lassen.

## E · Kopiervorlage für den eigenen Prüfbericht

| Feld | Eintrag |
| --- | --- |
| Fall, Zeitpunkt mit Zeitzone, eingesetzte Version | offen |
| Gast, Ausgangszustand und erforderliche Dienste | offen |
| Sollbefund und erwartete Gegenprobe | offen |
| Beobachteter Befund, anonymisiert | offen |
| Wo wurde der Befund bestätigt? | offen |
| Fehlerursache und einzelne Änderung | offen |
| Wiederholung und Ergebnis des Rückwegs | offen |
| Sicherungszeitpunkt und Dauer der Wiederherstellung | offen |
| Entscheidung | offen / bestanden / fehlgeschlagen / nicht ausführbar |

Ein guter Nachweis nennt Testrolle, Richtung, Ereignisart und Zeitfenster. Er enthält weder Kontodaten und Schlüssel noch Seriennummern, vollständige Ereignismeldungen oder unbereinigte Bildschirmfotos.

[Zum Bauplan](Nachbau.md) · [Zurück zur Übersicht](README.md)
