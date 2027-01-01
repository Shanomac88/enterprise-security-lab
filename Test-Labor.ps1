# Windows PowerShell 5.1 / PowerShell 7
# -Simulation nutzt nur feste lokale Beispieldaten.
# -Rolle ist ausschliesslich fuer WS01 in der isolierten Testdomaene vorgesehen.
[CmdletBinding(DefaultParameterSetName='Labor')]
param(
    [Parameter(Mandatory, ParameterSetName='Labor')]
    [ValidateSet('Leser','Gast')]
    [string]$Rolle,

    [Parameter(Mandatory, ParameterSetName='Offline')]
    [switch]$Simulation
)
$ErrorActionPreference = 'Stop'

function Test-LaborZugriff {
    param([string]$Kontoart, [hashtable]$Probe)

    if (-not (& $Probe.Dns)) { throw 'DNS - Der SRV-Eintrag von DC01 fehlt.' }
    Write-Output 'OK 01 - DC01 per DNS gefunden'
    if (-not (& $Probe.Kanal)) { throw 'KANAL - Vertrauensstellung pruefen.' }
    Write-Output 'OK 02 - Vertrauensstellung der Arbeitsstation'
    if (-not (& $Probe.Adresse)) { throw 'ADRESSE - FILE01 hat nicht die erwartete Laboradresse.' }
    if (-not (& $Probe.Smb)) { throw 'SMB - TCP 445 zu FILE01 nicht erreichbar. Kein Urteil ueber die Rechte moeglich.' }
    Write-Output 'OK 03 - FILE01 und SMB erreichbar'
    try {
        $text = & $Probe.Lesen
    } catch [System.UnauthorizedAccessException] {
        if ($Kontoart -ne 'Gast') { throw 'RECHTE - Leserkonto wurde abgewiesen.' }
        Write-Output 'OK 04 - Gast wurde abgewiesen. Mit positivem Lesertest abgleichen.'
        return
    }
    if ($Kontoart -eq 'Gast') { throw 'GAST - Gast konnte die Testdatei lesen.' }
    if ($text.Trim() -ne 'LABOR-01') { throw 'INHALT - Datei lesbar, aber falscher Testinhalt.' }
    Write-Output 'OK 04 - Leser konnte den erwarteten Text lesen.'
}

if ($PSCmdlet.ParameterSetName -eq 'Offline') {
    # Keine Windows-Dienste, keine Namensaufloesung und kein Dateizugriff.
    $basis = @{
        Dns = { $true }
        Kanal = { $true }
        Adresse = { $true }
        Smb = { $true }
        Lesen = { 'LABOR-01' }
    }
    $verweigert = { throw [System.UnauthorizedAccessException]::new('Test') }
    $faelle = @(
        @{ Name='Leser mit korrektem Inhalt'; Nutzer='Leser'; Soll='LESEN' }
        @{ Name='Gast ohne Leserecht'; Nutzer='Gast'; Lesen=$verweigert; Soll='SPERRE' }
        @{ Name='SRV-Eintrag fehlt'; Nutzer='Leser'; Dns={ $false }; Soll='DNS' }
        @{ Name='Vertrauensstellung gestoert'; Nutzer='Leser'; Kanal={ $false }; Soll='KANAL' }
        @{ Name='FILE01 hat falsche IP'; Nutzer='Leser'; Adresse={ $false }; Soll='ADRESSE' }
        @{ Name='Gast erreicht SMB nicht'; Nutzer='Gast'; Smb={ $false }; Soll='SMB' }
        @{ Name='Gast darf unerwartet lesen'; Nutzer='Gast'; Soll='GAST' }
        @{ Name='Leser wird abgewiesen'; Nutzer='Leser'; Lesen=$verweigert; Soll='RECHTE' }
    )
    foreach ($fall in $faelle) {
        $probe = $basis.Clone()
        foreach ($key in $basis.Keys) {
            if ($fall.ContainsKey($key)) { $probe[$key] = $fall[$key] }
        }
        try {
            $meldung = @(Test-LaborZugriff -Kontoart $fall.Nutzer -Probe $probe)
            $ist = 'UNVOLLSTAENDIG'
            if ($meldung.Count -eq 4) {
                if ($meldung[3] -like 'OK 04 - Leser*') { $ist='LESEN' }
                if ($meldung[3] -like 'OK 04 - Gast*') { $ist='SPERRE' }
            }
        } catch {
            $ist = ($_.Exception.Message -split ' - ',2)[0]
        }
        if ($fall.Soll -ne $ist) {
            throw "$($fall.Name) / Soll $($fall.Soll) / Ist $ist"
        }
        Write-Output "PASS  $ist  - $($fall.Name)"
    }
    Write-Output '8/8 Simulationen bestanden. Keine VMware-Abnahme.'
    return
}

if ($env:COMPUTERNAME -ne 'WS01' -or $env:USERDNSDOMAIN -ne 'firma.test') {
    throw 'Bitte nur auf WS01 mit einem Konto der Testdomaene firma.test starten.'
}
$konto = if ($Rolle -eq 'Leser') {'test-leser'} else {'test-gast'}
if ($env:USERNAME -ne $konto) { throw 'Falsche Testrolle. Vollstaendig abmelden und passendes Testkonto verwenden.' }
$client = @(Get-NetIPAddress -AddressFamily IPv4 -AddressState Preferred | Where-Object { $_.IPAddress -eq '172.22.20.21' -and $_.PrefixLength -eq 24 })
if ($client.Count -ne 1) { throw 'WS01 hat nicht die erwartete Laboradresse.' }
$dns = Get-DnsClientServerAddress -InterfaceIndex $client[0].InterfaceIndex -AddressFamily IPv4 | Where-Object { $_.ServerAddresses -contains '172.22.10.10' }
if (-not $dns) { throw 'Die erwartete DNS-Adresse von DC01 fehlt.' }

$live = @{
    Dns = {
        $srv = Resolve-DnsName -Name '_ldap._tcp.dc._msdcs.firma.test' -Type SRV -Server '172.22.10.10' -DnsOnly
        [bool]($srv | Where-Object { $_.NameTarget -match '^dc01\.firma\.test\.?$' })
    }
    Kanal = { Test-ComputerSecureChannel -ErrorAction Stop }
    Adresse = {
        $ip = Resolve-DnsName -Name 'file01.firma.test' -Type A -DnsOnly
        $werte = @($ip | Where-Object { $_.IPAddress } | Select-Object -ExpandProperty IPAddress -Unique)
        ($werte.Count -eq 1 -and $werte[0] -eq '172.22.10.30')
    }
    Smb = { Test-NetConnection -ComputerName 'file01.firma.test' -Port 445 -InformationLevel Quiet }
    Lesen = { [System.IO.File]::ReadAllText('\\file01.firma.test\Lesen\Probe.txt') }
}
Test-LaborZugriff -Kontoart $Rolle -Probe $live
