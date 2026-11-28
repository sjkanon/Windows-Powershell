<#
.SYNOPSIS
    Installeert een netwerkprinter (TCP/IP, RAW 9100) met driver op deze Windows-pc.

.DESCRIPTION
    - Maakt een Standard TCP/IP-poort aan naar het opgegeven IP (RAW, poort 9100, SNMP aan).
    - Driver, in deze volgorde:
        1. -Download: de M477-modeldriver (Microsoft Update Catalog) of met -Driver UPD de HP Universal
           Print Driver (ftp.hp.com); SHA-256 gecontroleerd.
        2. -DriverPath: map met een uitgepakte driver (HP UPD of de modeldriver).
        3. Een driver die al op de pc staat met een van de namen uit -DriverNamen.
        4. Terugval: de ingebouwde "Microsoft PCL6 Class Driver" (printen werkt, minder opties).
      Bij 1 en 2 gebeurt alles in een nieuwe map in %TEMP% die alleen Administrators/SYSTEM mogen gebruiken
      (na afloop weg). De .cat-bestanden moeten geldig ondertekend zijn door HP of Microsoft; alleen
      printer-INF's (Class=Printer) gaan met pnputil in de driverstore, bij een bekende download alleen het
      verwachte INF-bestand.
    - Voegt de printer toe en zet de standaard op kleur, enkelzijdig (aan te passen met -ZwartWit en
      -Dubbelzijdig); optioneel standaardprinter en testpagina.
    Draaien als administrator. Een bestaande printer met dezelfde naam wordt alleen aangepast met -Force.

    Intune (Win32-app, installatie als System):
    - Herstart zichzelf in 64-bit PowerShell (Intune start 32-bit; pnputil bestaat alleen 64-bit).
    - Als SYSTEM logt het naar %ProgramData%\Microsoft\IntuneManagementExtension\Logs\Printer-Installeren.log
      (of naar -Log).
    - Exitcodes: 0 = gelukt, 3010 = gelukt maar herstart nodig, 1 = mislukt.
    - Installeren:   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Printer-Installeren.ps1 -IP <printer-ip> -Download -Force
      Verwijderen:   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Printer-Installeren.ps1 -Verwijderen
      Detectie:      Printer-Detectie.ps1 (naam/IP bovenin invullen).
    - Een printer die als SYSTEM wordt toegevoegd, is er voor alle gebruikers van de pc. -Standaard werkt dan
      niet (standaardprinter is per gebruiker).

.PARAMETER IP
    IPv4-adres van de printer. Verplicht, behalve bij -Verwijderen.

.PARAMETER Verwijderen
    Printer -Naam verwijderen, en zijn poort als geen andere printer die gebruikt. De driver blijft staan.

.PARAMETER Log
    Logbestand (transcript). Als SYSTEM standaard in de logmap van de Intune Management Extension.

.PARAMETER Naam
    Naam van de printer in Windows.

.PARAMETER Download
    De driver (zie -Driver) zelf downloaden, SHA-256 controleren en gebruiken. Alleen x64.

.PARAMETER Driver
    Welke driver -Download haalt:
      M477 (standaard): HP's eigen modeldriver "HP Color LaserJet Pro MFP M477 PCL-6" (V4, 8.0.1326.3536)
                        uit de Microsoft Update Catalog. Alle opties van deze printer.
      UPD:              HP Universal Print Driver PCL 6 (8.2.0.26778) van ftp.hp.com, voor andere HP-modellen.

.PARAMETER DownloadUrl
    Andere URL voor de driver (.zip of .cab). Altijd samen met -DownloadSha256.

.PARAMETER DownloadSha256
    Verwachte SHA-256 van de zip; klopt hij niet, dan wordt er niets geinstalleerd.

.PARAMETER DriverPath
    Map met een uitgepakte driver (bijv. HP UPD PCL 6 x64).

.PARAMETER DriverNamen
    Drivernamen om te proberen als er geen driver gedownload of meegegeven is.

.PARAMETER SnmpCommunity
    SNMP-community voor statusmeldingen van de poort (standaard 'public').

.PARAMETER ZwartWit
    Standaard zwart-wit afdrukken in plaats van kleur.

.PARAMETER Dubbelzijdig
    Standaard dubbelzijdig (lange zijde) in plaats van enkelzijdig. Alleen voor printers met duplex-eenheid.

.PARAMETER Standaard
    Printer als standaardprinter instellen. Geldt per gebruiker: werkt alleen als de ingelogde gebruiker
    zelf het script (verhoogd) draait, niet met een ander beheeraccount of als SYSTEM.

.PARAMETER Testpagina
    Testpagina afdrukken na installatie.

.PARAMETER Force
    Een bestaande printer met dezelfde naam omzetten naar deze poort en driver.

.EXAMPLE
    .\Printer-Installeren.ps1 -IP <printer-ip> -Download -Testpagina

.EXAMPLE
    .\Printer-Installeren.ps1 -IP <printer-ip> -Naam "HP kantoor" -DriverPath C:\Temp\HP-UPD -Standaard
#>
[CmdletBinding()]
param(
    # Gewoon IPv4 zonder voorloopnullen (.NET leest 10.0.0.010 als octaal = 10.0.0.8).
    [ValidatePattern('^((25[0-5]|2[0-4]\d|1\d\d|[1-9]?\d)\.){3}(25[0-5]|2[0-4]\d|1\d\d|[1-9]?\d)$')]
    [string]$IP,

    [string]$Naam = 'HP Color LaserJet Pro MFP M477',

    [switch]$Download,
    [ValidateSet('M477', 'UPD')]
    [string]$Driver = 'M477',
    [string]$DownloadUrl,
    [string]$DownloadSha256,

    [string]$DriverPath,

    [string[]]$DriverNamen = @(
        'HP Color LaserJet Pro MFP M477 PCL-6',
        'HP Color LaserJet Pro MFP M477 PCL 6',
        'HP Universal Printing PCL 6',
        'HP Universal Printing PS'
    ),

    [string]$SnmpCommunity = 'public',
    [switch]$ZwartWit,
    [switch]$Dubbelzijdig,
    [switch]$Standaard,
    [switch]$Testpagina,
    [switch]$Force,
    [switch]$Verwijderen,
    [string]$Log
)

$ErrorActionPreference = 'Stop'

function Schrijf([string]$Tekst, [string]$Kleur = 'Gray') { Write-Host $Tekst -ForegroundColor $Kleur }

# --- 64-bit? Intune start installers als 32-bit proces; dan opnieuw starten in 64-bit PowerShell. ---
if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) {
    $ps64 = Join-Path $env:SystemRoot 'Sysnative\WindowsPowerShell\v1.0\powershell.exe'
    $q = { param($v) "'" + ("$v" -replace "['\u2018\u2019\u201A\u201B]", '$0$0') + "'" }   # ook gekrulde quotes
    # SNMP-community niet op de opdrachtregel (komt anders in de transcriptkop): via omgevingsvariabele.
    if ($PSBoundParameters.ContainsKey('SnmpCommunity')) { $env:PRINTER_INSTALLEREN_SNMP = $SnmpCommunity }
    $doorgeven = foreach ($k in $PSBoundParameters.Keys) {
        if ($k -eq 'SnmpCommunity') { continue }
        $v = $PSBoundParameters[$k]
        if ($v -is [System.Management.Automation.SwitchParameter]) { if ($v.IsPresent) { "-$k" } }
        elseif ($v -is [array]) { "-$k " + (($v | ForEach-Object { & $q $_ }) -join ',') }
        else { "-$k " + (& $q $v) }
    }
    $cmd = "& $(& $q $PSCommandPath) $($doorgeven -join ' '); if (`$LASTEXITCODE -is [int]) { exit `$LASTEXITCODE } else { exit 1 }"
    & $ps64 -NoProfile -ExecutionPolicy Bypass -EncodedCommand ([Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd)))
    exit $LASTEXITCODE
}
if ($env:PRINTER_INSTALLEREN_SNMP) {
    if (-not $PSBoundParameters.ContainsKey('SnmpCommunity')) { $SnmpCommunity = $env:PRINTER_INSTALLEREN_SNMP }
    Remove-Item Env:PRINTER_INSTALLEREN_SNMP
}

# --- Logboek (als SYSTEM standaard in de Intune-logmap) ---
if (-not $Log -and [Security.Principal.WindowsIdentity]::GetCurrent().IsSystem) {
    $Log = Join-Path $env:ProgramData 'Microsoft\IntuneManagementExtension\Logs\Printer-Installeren.log'
}
if ($Log) { try { Start-Transcript -LiteralPath $Log -Append | Out-Null } catch { $Log = $null } }
Schrijf ("Parameters: " + (($PSBoundParameters.GetEnumerator() | Where-Object Key -ne 'SnmpCommunity' |
    ForEach-Object { "-$($_.Key) $($_.Value -join ',')" }) -join ' '))

# Elke onafgevangen fout: melden, log sluiten, exitcode 1 (Intune ziet dan 'mislukt').
trap {
    Schrijf "FOUT: $($_.Exception.Message)" 'Red'
    if ($Log) { try { Stop-Transcript | Out-Null } catch { } }
    exit 1
}

function Einde([int]$Code) {
    if ($Log) { try { Stop-Transcript | Out-Null } catch { } }
    exit $Code
}
$script:herstart = $false

# Exacte naam opzoeken (Get-Printer -Name e.d. behandelen de naam als wildcard).
function Zoek-Printer([string]$n) { Get-Printer | Where-Object Name -eq $n }
function Zoek-Poort([string]$n)   { Get-PrinterPort | Where-Object Name -eq $n }
function Zoek-Driver([string]$n)  { Get-PrinterDriver | Where-Object Name -eq $n }
function Zoek-Wmi([string]$n)     { Get-CimInstance -ClassName Win32_Printer | Where-Object Name -eq $n }

# Modelnamen uit een INF halen: regels '"Naam" = ...' en '%Token% = ...' (Token opgezocht in [Strings]).
function Lees-InfNamen([string]$Pad) {
    $regels  = Get-Content -LiteralPath $Pad
    $strings = @{}
    $inStrings = $false
    foreach ($r in $regels) {
        if ($r -match '^\s*\[(.+)\]\s*$') { $inStrings = $Matches[1] -eq 'Strings'; continue }
        if ($inStrings -and $r -match '^\s*([^=;\s]+)\s*=\s*"([^"]+)"') { $strings[$Matches[1]] = $Matches[2] }
    }
    foreach ($r in $regels) {
        if ($r -match '^\s*"([^"]+)"\s*=\s*\S') { $Matches[1] }
        elseif ($r -match '^\s*%([^%]+)%\s*=\s*\S' -and $strings.ContainsKey($Matches[1])) { $strings[$Matches[1]] }
    }
}

# Map die alleen Administrators en SYSTEM mogen lezen/schrijven, in een keer met die rechten aangemaakt
# (nieuwe willekeurige naam, dus geen bestaande map of link van een gewone gebruiker).
function Nieuwe-VeiligeMap([string]$Ouder) {
    $pad = Join-Path $Ouder ('Printer-Installeren-' + [guid]::NewGuid().ToString('N'))
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in 'S-1-5-32-544', 'S-1-5-18') {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule(
            (New-Object System.Security.Principal.SecurityIdentifier $sid), 'FullControl',
            'ContainerInherit,ObjectInherit', 'None', 'Allow')))
    }
    $acl.SetOwner((New-Object System.Security.Principal.SecurityIdentifier 'S-1-5-32-544'))
    [IO.Directory]::CreateDirectory($pad, $acl) | Out-Null
    return $pad
}

# Native programma draaien zonder dat stderr met ErrorAction Stop een kale fout wordt; geeft uitvoer terug.
function Start-Native([string]$Exe, [string[]]$Argumenten) {
    $oud = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { & $Exe @Argumenten 2>&1 | ForEach-Object { "$_" } } finally { $ErrorActionPreference = $oud }
}

# Een driverpakket controleren en in de driverstore zetten; geeft de INF's terug.
# $Bron moet al in een veilige map staan. $AlleenInf: alleen dit INF-bestand (bij bekende downloads).
function Installeer-Driverpakket([string]$Bron, [string]$AlleenInf) {
    $infs = Get-ChildItem -LiteralPath $Bron -Filter *.inf -Recurse |
        Where-Object { (-not $AlleenInf -or $_.Name -eq $AlleenInf) -and
                       (Select-String -LiteralPath $_.FullName -Pattern '^\s*Class\s*=\s*Printer\s*(;.*)?$' -Quiet) }
    if (-not $infs) { throw "Geen printer-INF (Class=Printer$(if ($AlleenInf) { ", $AlleenInf" })) gevonden. Is de driver uitgepakt?" }

    foreach ($inf in $infs) {
        $m = Select-String -LiteralPath $inf.FullName -Pattern '^\s*CatalogFile(\.NTAMD64)?\s*=\s*([^;\s]+)' | Select-Object -First 1
        $catNaam = if ($m) { $m.Matches[0].Groups[2].Value }
        $cat = if ($catNaam) { Join-Path $inf.DirectoryName $catNaam }
        if (-not $cat -or -not (Test-Path -LiteralPath $cat)) { throw "Geen catalogusbestand bij $($inf.Name); niet geinstalleerd." }
        $sig = Get-AuthenticodeSignature -LiteralPath $cat
        $orgOk = $sig.SignerCertificate -and
            $sig.SignerCertificate.Subject -match '(^|, )O="?(HP Inc\.|Hewlett[- ]Packard Company|Microsoft Corporation)"?(,|$)'
        if ($sig.Status -ne 'Valid' -or -not $orgOk) {
            throw "Handtekening van $catNaam niet geldig of niet van HP/Microsoft ($($sig.Status), $($sig.SignerCertificate.Subject))."
        }
        Schrijf "Driver in driverstore: $($inf.Name) (ondertekend: $($sig.SignerCertificate.GetNameInfo('SimpleName', $false)))"
        $uit = Start-Native 'pnputil.exe' @('/add-driver', $inf.FullName)
        if ($LASTEXITCODE -notin 0, 259, 3010) { throw "pnputil faalde ($LASTEXITCODE) voor $($inf.Name):`n$($uit -join "`n")" }
        if ($LASTEXITCODE -eq 3010) { $script:herstart = $true }
    }
    return $infs
}

# --- Administrator? ---
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) { throw 'Start PowerShell als administrator en draai het script opnieuw.' }

# --- Verwijderen (uninstall-opdracht in Intune) ---
if ($Verwijderen) {
    $p = Zoek-Printer $Naam
    if (-not $p) {
        Schrijf "Printer '$Naam' staat er niet (meer); niets te doen."
        Einde 0
    }
    $poortWeg = $p.PortName
    $p | Remove-Printer
    Schrijf "Printer '$Naam' verwijderd." 'Green'
    if ($poortWeg -like 'IP_*' -and -not (Get-Printer | Where-Object PortName -eq $poortWeg)) {
        try { Remove-PrinterPort -Name $poortWeg -ErrorAction Stop; Schrijf "Poort $poortWeg verwijderd." 'Green' }
        catch { Schrijf "Poort $poortWeg niet verwijderd (in gebruik door de spooler?): $($_.Exception.Message)" 'Yellow' }
    }
    Einde 0
}

if (-not $IP) { throw 'Geef -IP mee (IPv4-adres van de printer).' }

# --- Bestaande printer? (voor er iets verandert) ---
if ((Zoek-Printer $Naam) -and -not $Force) {
    throw "Er bestaat al een printer '$Naam'. Andere -Naam kiezen of -Force om hem om te zetten."
}

# --- Bereikbaar? ---
Schrijf "Printer op $IP controleren..."
$client = New-Object System.Net.Sockets.TcpClient
try { $bereikbaar = $client.ConnectAsync($IP, 9100).Wait(2000) } catch { $bereikbaar = $false } finally { $client.Dispose() }
if ($bereikbaar) { Schrijf 'Poort 9100 bereikbaar.' 'Green' }
else { Schrijf "Let op: poort 9100 op $IP reageert niet (printer uit, ander IP of firewall). Ik ga toch door." 'Yellow' }

# --- Poort ---
$poortNaam = "IP_$IP"
$poort = Zoek-Poort $poortNaam
if ($poort -and ($poort.PrinterHostAddress -ne $IP -or $poort.PortNumber -ne 9100 -or $poort.Protocol -ne 1)) {
    Schrijf "Poort $poortNaam bestaat met andere instellingen; wordt goed gezet." 'Yellow'
    Set-PrinterPort -Name $poortNaam -PrinterHostAddress $IP -PortNumber 9100
    $poort = Zoek-Poort $poortNaam
    if ($poort.Protocol -ne 1) { throw "Poort $poortNaam staat niet op RAW; handmatig aanpassen of verwijderen." }
} elseif ($poort) {
    Schrijf "Poort $poortNaam bestaat al en klopt."
} else {
    Add-PrinterPort -Name $poortNaam -PrinterHostAddress $IP -PortNumber 9100 -SNMP 1 -SNMPCommunity $SnmpCommunity
    Schrijf "Poort $poortNaam aangemaakt." 'Green'
}

# --- Driver ophalen: downloaden of meegegeven map, altijd naar een nieuwe veilige map ---
$werk = $null
$alleenInf = $null
try {
if ($DriverPath) {
    if (-not (Test-Path -LiteralPath $DriverPath -PathType Container)) { throw "DriverPath '$DriverPath' bestaat niet." }
    $werk = Nieuwe-VeiligeMap $env:TEMP
    $kopie = Join-Path $werk 'driver'
    New-Item -ItemType Directory -Path $kopie | Out-Null
    Get-ChildItem -LiteralPath $DriverPath | Copy-Item -Destination $kopie -Recurse -Force
    $DriverPath = $kopie
} elseif ($Download) {
    if ($env:PROCESSOR_ARCHITECTURE -ne 'AMD64') { throw "De download is de x64-driver; deze Windows is $env:PROCESSOR_ARCHITECTURE." }
    # Bekende downloads; -DownloadUrl + -DownloadSha256 gaan voor.
    $bekend = @{
        # HP Color LaserJet Pro MFP M477 PCL-6 (V4, 8.0.1326.3536), Microsoft Update Catalog, x64
        M477 = @{ Url    = 'https://catalog.s.download.windowsupdate.com/d/msdownload/update/driver/drvs/2016/05/20867196_ad8f16982feadf296e383d5915dc18f79cfaced1.cab'
                  Sha256 = 'CA1E5BB807241E2189CC137AE47C5581C5D2B5E7EB02CAD10C0E9A67F48605B7'
                  Inf    = 'hpne512a4_x64.inf'; Bron = 'Microsoft Update Catalog' }
        # HP Universal Print Driver PCL 6 (8.2.0.26778), ftp.hp.com, x64
        UPD  = @{ Url    = 'https://ftp.hp.com/pub/softlib/software13/printers/UPD/upd-pcl6-win10-x64-8.2.0.26778.zip'
                  Sha256 = '0D6DE14AE6FD549B6028AC38231B625B96F6A525A585950016AD295D97E10210'
                  Inf    = 'hpcu360u.inf'; Bron = 'HP (ftp.hp.com)' }
    }
    if ([bool]$DownloadUrl -ne [bool]$DownloadSha256) { throw '-DownloadUrl en -DownloadSha256 altijd samen meegeven.' }
    $bron = 'eigen URL'
    if (-not $DownloadUrl) {
        $DownloadUrl = $bekend[$Driver].Url; $DownloadSha256 = $bekend[$Driver].Sha256
        $alleenInf = $bekend[$Driver].Inf;  $bron = $bekend[$Driver].Bron
    }

    $werk   = Nieuwe-VeiligeMap $env:TEMP
    $zip    = Join-Path $werk ([IO.Path]::GetFileName(([Uri]$DownloadUrl).AbsolutePath))
    $uitpak = Join-Path $werk 'driver'

    Schrijf "Driver downloaden ($bron): $DownloadUrl"
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $oud = $ProgressPreference; $ProgressPreference = 'SilentlyContinue'   # anders erg traag in PS 5.1
    try { Invoke-WebRequest -Uri $DownloadUrl -OutFile $zip -UseBasicParsing } finally { $ProgressPreference = $oud }
    $hash = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash
    if ($hash -ne $DownloadSha256) {
        throw "SHA-256 van de download klopt niet ($hash). Niet geinstalleerd. Nieuwe versie? Geef -DownloadUrl en -DownloadSha256 mee."
    }
    Schrijf 'Download gecontroleerd (SHA-256 klopt).' 'Green'

    New-Item -ItemType Directory -Path $uitpak | Out-Null
    if ($zip -like '*.cab') {
        $uit = Start-Native 'expand.exe' @('-F:*', $zip, $uitpak)
        if ($LASTEXITCODE -ne 0) { throw "Uitpakken van de cab mislukt ($LASTEXITCODE):`n$($uit -join "`n")" }
    } else {
        Expand-Archive -LiteralPath $zip -DestinationPath $uitpak -Force
    }
    $DriverPath = $uitpak
}

# --- Driver ---
$driver = $null
$probeer = {
    param([string]$n, [string]$inf)
    if (-not $inf -and (Zoek-Driver $n)) { return $true }
    try {
        if ($inf) { Add-PrinterDriver -Name $n -InfPath $inf -ErrorAction Stop } else { Add-PrinterDriver -Name $n -ErrorAction Stop }
        return $true
    } catch {
        Write-Verbose "Driver '$n' niet toegevoegd: $($_.Exception.Message)"
        return $false
    }
}

if ($DriverPath) {
    $infs = Installeer-Driverpakket $DriverPath $alleenInf
    # Eerst de namen uit het meegegeven pakket, met dat INF, zodat precies deze versie gebruikt wordt.
    :zoek foreach ($inf in $infs) {
        # Fabrikantregel (%OEM% = "HP") eruit: modelnamen hebben altijd een spatie.
        $namen = @(Lees-InfNamen $inf.FullName | Where-Object { $_ -match ' ' } | Select-Object -Unique)
        $volgorde = @($namen | Where-Object { $_ -in $DriverNamen }) + @($namen | Where-Object { $_ -notin $DriverNamen })
        foreach ($n in $volgorde) { if (& $probeer $n $inf.FullName) { $driver = $n; break zoek } }
    }
    if (-not $driver) { throw "Geen bruikbare printerdriver in het pakket. Gebruik -Verbose voor details." }
}
} finally {
    # Werkmap opruimen; de driver staat dan al in de driverstore van Windows.
    if ($werk -and (Test-Path -LiteralPath $werk)) { Remove-Item -LiteralPath $werk -Recurse -Force -ErrorAction SilentlyContinue }
}

if (-not $driver) {
    foreach ($n in $DriverNamen) { if (& $probeer $n $null) { $driver = $n; break } }
}

if (-not $driver) {
    $driver = 'Microsoft PCL6 Class Driver'
    Schrijf "Geen HP-driver gevonden; terugval op '$driver'. Voor alle opties: -Download gebruiken." 'Yellow'
    if (-not (Zoek-Driver $driver)) { Add-PrinterDriver -Name $driver }
}
Schrijf "Driver: $driver" 'Green'

# --- Printer ---
if (Zoek-Printer $Naam) {
    Schrijf "Printer '$Naam' bestaat al (-Force); poort en driver worden omgezet." 'Yellow'
    Set-Printer -Name $Naam -PortName $poortNaam -DriverName $driver
} else {
    Add-Printer -Name $Naam -PortName $poortNaam -DriverName $driver
    Schrijf "Printer '$Naam' toegevoegd." 'Green'
}

# Standaard afdrukinstellingen: kleur + enkelzijdig, tenzij anders gevraagd.
$kleur  = -not $ZwartWit
$duplex = if ($Dubbelzijdig) { 'TwoSidedLongEdge' } else { 'OneSided' }
$tekst  = "$(if ($kleur) { 'kleur' } else { 'zwart-wit' }), $(if ($Dubbelzijdig) { 'dubbelzijdig' } else { 'enkelzijdig' })"
try { Set-PrintConfiguration -PrinterName $Naam -Color $kleur -DuplexingMode $duplex -ErrorAction Stop
      Schrijf "Standaard afdrukinstelling: $tekst." 'Green' }
catch { Schrijf "Afdrukinstelling ($tekst) niet gezet: $($_.Exception.Message)" 'Yellow' }

if ($Standaard) {
    $ik = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    $ingelogd = (Get-CimInstance -ClassName Win32_ComputerSystem).UserName
    if ($ingelogd -and $ingelogd -ne $ik) {
        Schrijf "Standaardprinter niet gezet: dat geldt per gebruiker en het script draait als $ik, ingelogd is $ingelogd. Laat de gebruiker hem zelf als standaard kiezen." 'Yellow'
    } else {
        $r = Invoke-CimMethod -InputObject (Zoek-Wmi $Naam) -MethodName SetDefaultPrinter
        if ($r.ReturnValue -eq 0) { Schrijf 'Ingesteld als standaardprinter.' 'Green' }
        else { Schrijf "Standaardprinter instellen mislukt (code $($r.ReturnValue))." 'Yellow' }
        $legacy = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Windows' -ErrorAction SilentlyContinue).LegacyDefaultPrinterMode
        if ($legacy -ne 1) { Schrijf "Let op: 'Windows mag mijn standaardprinter beheren' staat aan; Windows kan hem weer wijzigen." 'Yellow' }
    }
}

if ($Testpagina) {
    $r = Invoke-CimMethod -InputObject (Zoek-Wmi $Naam) -MethodName PrintTestPage
    if ($r.ReturnValue -eq 0) { Schrijf 'Testpagina verstuurd.' 'Green' }
    else { Schrijf "Testpagina mislukt (code $($r.ReturnValue))." 'Yellow' }
}

Schrijf "Klaar: '$Naam' via $IP met driver '$driver'." 'Cyan'
if ($script:herstart) { Schrijf 'Windows wil een herstart om de driver af te ronden (exitcode 3010).' 'Yellow'; Einde 3010 }
Einde 0
