# Abnahmeprotokoll · Enterprise Security Lab

[Übersicht](README.md) · [Aufbau](Nachbau.md) · [Leseprüfung](Test-Labor.ps1)

**Vorlage für die eigene Laborumgebung** · Alle Ergebnisse bleiben offen, bis die entsprechende Prüfung tatsächlich durchgeführt wurde. Nur Testidentitäten und bereinigte Nachweise verwenden.

| Rahmen | Eintrag |
| --- | --- |
| Datum, Uhrzeit und Zeitzone | offen |
| VMware-Version, Gastversionen und Build | offen |
| Aktive Gäste und Netzsegmente | offen |
| Letzter funktionierender Zustand | offen |

## A. Grundaufbau und Dateizugriff

| ID | Durchführung | Soll | Ist / Nachweis |
| --- | --- | --- | --- |
| A1 | Adapter aller drei Gäste kontrollieren | Je ein Adapter am selben LAN-Segment, kein Gateway | offen |
| A2 | Auf PC1 SRV-Eintrag der Domäne abfragen | DC1 wird gefunden | offen |
| A3 | Mit test-leser anmelden und das Skript für Leser ausführen | Vier positive Prüfschritte, Inhalt LABOR-01 | offen |
| A4 | Als Leser im Freigabeordner über den Explorer eine leere Testdatei anlegen | Zugriff verweigert | offen |
| A5 | Vollständig abmelden und als test-gast den Gasttest ausführen | Dienst erreichbar, Lesen abgewiesen | offen |
| A6 | Erneut als Leser testen | Lesetest bleibt erfolgreich | offen |

Ein verschwundener Server ist keine bestandene Sperrprüfung. Bei einem Fehler in A3 oder A6 bleibt A5 unklar. Gelingt A4 unerwartet, den Dateinamen notieren, die Testdatei durch den Laboradministrator entfernen lassen und die effektiven Rechte korrigieren.

## B. Zertifikate und Ereignisse

| ID | Durchführung | Soll | Ist / Nachweis |
| --- | --- | --- | --- |
| B1 | Computerkonto PC1 fordert ein Testzertifikat an | Passender Name, Aussteller und Gültigkeit | offen |
| B2 | Ein anderes, nicht berechtigtes Computerkonto prüft die Vorlage | Keine Registrierung über die Testvorlage möglich | offen |
| B3 | Direkte interaktive Anmeldung an PC1 protokollieren | 4624, Typ 2, passendes Testkonto und Rechner | offen |
| B4 | Wazuh im gleichen Zeitfenster prüfen | Rechner, Konto, Ereignis-ID und Zeit passen zu B3 | offen |

**Beispiel für einen Diagnoseweg** · Das Ereignis ist lokal vorhanden, im Dashboard fehlt es. Zuerst Zeitzone und Zeitfilter prüfen, dann Agentstatus und Security-Kanal. Festhalten, ob ein Ereignisarchiv oder ausschließlich ein Alarmindex durchsucht wurde. Das Beispiel enthält keinen gemessenen Befund.

## C. Netzgrenzen und Wiederanlauf

| ID | Durchführung | Soll | Ist / Nachweis |
| --- | --- | --- | --- |
| C1 | Testseite auf WEB1 aus dem erlaubten Clientnetz öffnen | Zertifikat und Testinhalt stimmen | offen |
| C2 | Gleichen laufenden Dienst aus einem gesperrten Netz testen | Kein Zugriff, passender Regel-Treffer auf GW1 | offen |
| C3 | Virtuelle Adapter im Übungsnetz prüfen | Kein Uplink, keine Route nach außen | offen |
| C4 | Ausgeschalteten Laborclient isoliert auf Prüfpunktsicherung zurückführen | Keine doppelte Identität gleichzeitig am Netz, Grundprüfungen erneut bestanden | offen |

## Prüfbericht

Pro Abweichung die betroffene VM, erwartetes Verhalten, tatsächlichen Befund, **eine** Änderung und die Wiederholungsprüfung dokumentieren. Lokale Protokolle enthalten Konten, Adressen und Kennungen. Für öffentliche Nachweise eine eigene, anonymisierte Zusammenfassung erstellen.

[Zurück zum Einstieg](README.md#schnellstart)
