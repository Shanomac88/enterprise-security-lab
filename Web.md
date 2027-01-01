# 07 · Eine HTTPS-Seite in einer eigenen DMZ

[Übersicht](README.md) · [FW01](Netzwerk.md) · [WS03](Clients.md#ws03) · [Ereignisabgleich](Monitoring.md) · [Abnahme](Abnahme.md)

<a name="web01"></a>

## WEB01 · Den erlaubten Weg sichtbar machen

Ein Webserver steht in einem eigenen Netz. WS03 darf genau eine Seite über TLS abrufen. WS01 darf den Namen auflösen, aber keine Verbindung zum Webserver aufbauen. Am Ende kannst du Namensauflösung, Firewall, Zertifikatsprüfung und HTTP-Antwort getrennt beurteilen.

| Baustein | Nachbau |
| --- | --- |
| Gast | Ubuntu Server 24.04 LTS, 2 vCPU, 2 GiB RAM, 32 GiB |
| Netz | Ein Adapter an VMnet5, 172.22.50.10/24, Gateway 172.22.50.1 |
| Anwendung | nginx, statische Datei, TCP 443 nur von 172.22.20.23 |
| Name | web01.firma.test über die DNS-Server der Testdomäne |
| Grenzen | Kein Domänenbeitritt, kein WAN-Portforwarding, kein Backend im Servernetz |

```mermaid
flowchart LR
    W["WS03 · .23"] -->|"DNS"| D["DC01 und DC02"]
    P["WS01 · .21"] -->|"DNS"| D
    W -->|"TCP 443"| F["FW01 auf CLIENT"]
    P -->|"TCP 443"| F
    F -->|"Nur .23"| N["WEB01 · nginx"]
    F -->|"Quelle .21"| X["Sperre protokolliert"]
    N --> H["/status.txt"]
```

*Abbildung · Der DNS-Eintrag liegt auf den DCs. WEB01 braucht für diesen Abruf keine Verbindung in die Domäne.*

### 1 · Netz und Namen testen

1. Installiere den [Ubuntu-Grundzustand](VMware.md). Kontrolliere mit `ip -br address` und `ip route` die Zuordnung zur DMZ. Es gibt keinen zweiten Adapter für Verwaltung. Nutze die VMware-Konsole.
2. Erlaube im Wartungsfenster ausschließlich die vorgesehenen Paketquellen und den dafür freigegebenen Resolver. Prüfe Zeit und Zeitzone. Ubuntu braucht während des eigentlichen Webtests keinen externen DNS-Zugriff.
3. Auf DC01 in `dnsmgmt.msc` die Forward-Lookupzone `firma.test` öffnen. Nur bei freiem Namen **Neuer Host (A oder AAAA)** wählen. `web01` und `172.22.50.10` eintragen. Das Erstellen eines PTR-Eintrags setzt eine passende Reverse-Zone voraus und ist für diesen Test optional.
4. Nach der Replikation auf WS03 und WS01 prüfen. Beide Resolver müssen **dieselbe einzelne** A-Adresse zurückgeben.

```powershell
Resolve-DnsName web01.firma.test -Type A -DnsOnly -Server 172.22.10.10
Resolve-DnsName web01.firma.test -Type A -DnsOnly -Server 172.22.10.11
```

### 2 · Betriebssystem begrenzen und Seite anlegen

Die folgenden Schritte gelten für einen neuen Gast mit direktem Konsolenzugang. Vorhandene Webserver und Regeln nicht übernehmen oder überschreiben. Schütze den Gast vor der Installation, da das Ubuntu-Paket zunächst eine Standardseite aktivieren kann.

```bash
sudo apt update
sudo apt install ufw openssl
sudo ufw default deny incoming
sudo ufw allow from 172.22.20.23 to 172.22.50.10 port 443 proto tcp
sudo ufw enable
sudo ufw status verbose
sudo apt install nginx
sudo systemctl stop nginx
sudo install -d -o root -g root -m 0755 /var/www/labor
printf 'WEB01 OK\n' | sudo tee /var/www/labor/status.txt
sudo chmod 0644 /var/www/labor/status.txt
```

Prüfe, dass nur WS03 TCP 443 erreichen darf. Entferne die befristete Wartungsregel auf FW01 und kontrolliere das Ende der Wartungsverbindungen. Die DMZ erhält keine neuen Verbindungen zu AD, SMB oder SQL.

### 3 · Testzertifikat nur für diesen Dienst erstellen

Der Versuch verwendet ein separates, kurzlebiges, selbstsigniertes Serverzertifikat. Die Datei wird für genau diesen Testaufruf als Vertrauensanker angegeben. Das Unterrichtszertifikat von WS01 ist für Clientauthentifizierung bestimmt und bleibt auf WS01.

```bash
sudo install -d -o root -g root -m 0700 /etc/nginx/labor-tls
sudo ls -la /etc/nginx/labor-tls
```

Nur bei leerem Zielverzeichnis fortfahren. Der lokale Schlüssel liegt für den unbeaufsichtigten Dienststart ohne Passphrase vor. Seine Dateirechte und der Schutz der VM-Sicherung sind deshalb entscheidend.

```bash
sudo openssl req -x509 -newkey rsa:3072 -noenc -sha256 -days 14 \
  -subj '/CN=web01.firma.test' \
  -addext 'subjectAltName=DNS:web01.firma.test' \
  -addext 'basicConstraints=critical,CA:FALSE' \
  -addext 'extendedKeyUsage=serverAuth' \
  -keyout /etc/nginx/labor-tls/web01.key \
  -out /etc/nginx/labor-tls/web01.crt
sudo chmod 0600 /etc/nginx/labor-tls/web01.key
sudo openssl x509 -in /etc/nginx/labor-tls/web01.crt \
  -noout -dates -ext subjectAltName -fingerprint -sha256
sudo sha256sum /etc/nginx/labor-tls/web01.crt
```

Kontrolliere DNS-Namen und Laufzeit. Übertrage ausschließlich `web01.crt` über einen getrennten privaten Wechseldatenträger nach WS03. Für den Export kann `sudo install -m 0644 /etc/nginx/labor-tls/web01.crt ~/web01.crt` eine Kopie im eigenen Arbeitsordner bereitstellen. Keine Netzfreigabe zur DMZ öffnen. Vergleiche den **Dateihash** auf WS03 mit der letzten Ausgabe von `sha256sum`. Der Zertifikatsfingerabdruck bezieht sich auf die Zertifikatsdaten, der Dateihash auf die gesamte PEM-Datei.

### 4 · nginx auf das Testziel begrenzen

Öffne `sudoedit /etc/nginx/sites-available/labor` und trage in der neuen Datei genau einen Serverblock ein.

```nginx
server {
    listen 172.22.50.10:443 ssl;
    server_name web01.firma.test;
    ssl_certificate /etc/nginx/labor-tls/web01.crt;
    ssl_certificate_key /etc/nginx/labor-tls/web01.key;
    ssl_protocols TLSv1.2 TLSv1.3;
    root /var/www/labor;

    location = /status.txt {
        default_type text/plain;
        try_files $uri =404;
    }

    location / {
        return 404;
    }
}
```

1. Prüfe `ls -l /etc/nginx/sites-enabled/`. Auf der frischen Installation nur den vorhandenen **symbolischen Link** `default` aus dem aktiven Verzeichnis verschieben. Die Quelldatei bleibt erhalten. Bei bereits belegten Zielnamen stoppen.
2. Aktiviere die neue Site. Erst bei erfolgreichem Konfigurationstest den Dienst starten.

```bash
sudo mv /etc/nginx/sites-enabled/default /etc/nginx/default.labor-inaktiv
sudo ln -s /etc/nginx/sites-available/labor /etc/nginx/sites-enabled/labor
sudo nginx -t
```

```bash
sudo systemctl enable --now nginx
systemctl is-active nginx
sudo ss -lntp
```

Erwartet wird nginx an der DMZ-Adresse auf TCP 443. Es darf keine aktive nginx-Standardseite auf TCP 80 geben. Nach späteren Änderungen immer zuerst `sudo nginx -t`, dann `sudo systemctl reload nginx` ausführen.

### 5 · Inhalt, TLS und Gegenprobe

Auf WS03 im Ordner mit der überprüften öffentlichen Zertifikatsdatei arbeiten. Im Beispiel wird curl mit Unterstützung für `--cacert` vorausgesetzt. Stimmt der Dateihash nicht, hier anhalten.

```powershell
Get-FileHash .\web01.crt -Algorithm SHA256
curl.exe --version
Test-NetConnection web01.firma.test -Port 443
curl.exe --noproxy "*" --cacert .\web01.crt --connect-timeout 5 --max-time 10 -i https://web01.firma.test/status.txt
curl.exe --noproxy "*" --cacert .\web01.crt --connect-timeout 5 --max-time 10 -i https://web01.firma.test/fehlt
```

Für den ersten Abruf **200** und `WEB01 OK`, für den unbekannten Pfad **404** erwarten. Bei fehlender Unterstützung für den expliziten Vertrauensanker eine freigegebene curl-Version mit passendem TLS-Backend verwenden. Den Zertifikatstest nicht abschalten. Ein Aufruf über die numerische Adresse würde die Namensprüfung verändern.

Auf WS01 danach `Test-NetConnection web01.firma.test -Port 443` durchführen. Erwartet wird `TcpTestSucceeded : False`. Auf FW01 im Live View die protokollierte Sperre auf CLIENT für .21 zur DMZ-Adresse suchen. Den erfolgreichen Abruf von WS03 unmittelbar wiederholen. Da die Gastfirewall zusätzlich schützt, ist der **Treffer auf FW01** entscheidend für den Nachweis der Segmentregel.

| Befund | Nächster Schritt |
| --- | --- |
| Falsche IP oder NXDOMAIN | A-Eintrag auf beiden DCs, Clientresolver und alte Cacheeinträge prüfen |
| Timeout von beiden Clients | Aktiver Listener, Gateway, Firewallrichtung, Quell-IP und UFW vergleichen |
| TLS-Fehler trotz offenem Port | Hostname, SAN, Zeit, Dateihash und TLS-Backend prüfen |
| 404 auf dem Sollpfad | Schreibweise, `root`, Leserechte der Datei und aktiven Serverblock kontrollieren |
| WS01 erhält eine Antwort | Regelreihenfolge und aktive Zustände kontrollieren, keine Abnahme erteilen |

### 6 · Ablauf und Wiederherstellung üben

Vor Ablauf der 14 Tage die Erneuerung planen. Sichere Serverblock, Statusdatei, Firewallregeln und den bisherigen Zertifikatsnachweis geschützt. Schlüssel ausschließlich verschlüsselt sichern oder für diese Übung bei Neuaufbau ersetzen. Eine getrennte VM-Kopie darf nie parallel mit demselben Namen und derselben Adresse im Testnetz laufen.

1. Stelle in einem isolierten Nachbau nginx in der dokumentierten Version bereit. Spiele die Statusdatei, Dateirechte und den Serverblock zurück.
2. Für den Neuaufbau einen neuen Schlüssel und ein Zertifikat mit demselben DNS-Namen erzeugen. Das neue öffentliche Zertifikat unabhängig vergleichen. Kontrolliere `nginx -t` und starte den Dienst.
3. Das bisherige Zertifikat darf bei einem neu erzeugten Schlüsselpaar allein kein Vertrauen mehr herstellen. Mit der neuen Datei 200 und 404 sowie die WS01-Sperre wiederholen. Dauer festhalten.
4. Zum Rückbau die Übungsseite stoppen, die beiden eigens gesetzten Freigaben auf FW01 und WEB01 entfernen und den Testeintrag aus der DNS-Zone erst nach Abschluss abhängiger Messungen zurücknehmen.

[Ubuntu · nginx](https://ubuntu.com/server/docs/how-to/web-services/install-nginx/) · [nginx · HTTPS](https://nginx.org/en/docs/http/configuring_https_servers.html) · [OpenSSL · Zertifikatsantrag](https://docs.openssl.org/3.0/man1/openssl-req/) · [curl · Zertifikatsprüfung](https://curl.se/docs/sslcerts.html) · [Weiter zum Offline-Labor](Uebungsnetz.md)
