# Windows PowerShell 5.1 auf PC1. Nur fuer das dokumentierte Testnetz.
# Testet Lesezugriff. Erstellt weder Dateien noch Freigaben.
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Leser','Gast')]
    [string]$Rolle
)
$ErrorActionPreference = 'Stop'
if ($env:COMPUTERNAME -ne 'PC1' -or $env:USERDNSDOMAIN -ne 'firma.test') {
    throw 'Bitte nur auf PC1 mit einem Konto der Testdomaene firma.test starten.'
}
$konto = if ($Rolle -eq 'Leser') {'test-leser'} else {'test-gast'}
if ($env:USERNAME -ne $konto) { throw 'Falsche Testrolle. Vollstaendig abmelden und passendes Testkonto verwenden.' }
$dns = Get-DnsClientServerAddress -AddressFamily IPv4 | Where-Object { $_.ServerAddresses -contains '172.22.10.10' }
if (-not $dns) { throw 'Die erwartete DNS-Adresse von DC1 fehlt.' }
$srv = Resolve-DnsName -Name '_ldap._tcp.dc._msdcs.firma.test' -Type SRV -DnsOnly
if (-not ($srv | Where-Object { $_.NameTarget -match '^dc1\.firma\.test\.?$' })) {
    throw 'Der erwartete SRV-Eintrag von DC1 fehlt.'
}
Write-Output 'OK 01 - DC1 per DNS gefunden'
if (-not (Test-ComputerSecureChannel)) { throw 'Vertrauensstellung pruefen.' }
Write-Output 'OK 02 - Vertrauensstellung der Arbeitsstation'
$ip = Resolve-DnsName -Name 'file1.firma.test' -Type A -DnsOnly
if (-not ($ip | Where-Object { $_.IPAddress -eq '172.22.10.30' })) {
    throw 'FILE1 hat nicht die erwartete Laboradresse.'
}
if (-not (Test-NetConnection -ComputerName 'file1.firma.test' -Port 445 -InformationLevel Quiet)) {
    throw 'TCP 445 zu FILE1 nicht erreichbar. Kein Urteil ueber die Rechte moeglich.'
}
Write-Output 'OK 03 - FILE1 und SMB erreichbar'
$pfad = '\\file1.firma.test\Lesen\Probe.txt'
try {
    $text = [System.IO.File]::ReadAllText($pfad)
} catch [System.UnauthorizedAccessException] {
    if ($Rolle -ne 'Gast') { throw }
    Write-Output 'OK 04 - Gast wurde abgewiesen. Mit positivem Lesertest abgleichen.'
    return
}
if ($Rolle -eq 'Gast') { throw 'Unerwartet: Gast konnte die Testdatei lesen.' }
if ($text.Trim() -ne 'LABOR-01') { throw 'Datei lesbar, aber falscher Testinhalt.' }
Write-Output 'OK 04 - Leser konnte den erwarteten Text lesen.'
