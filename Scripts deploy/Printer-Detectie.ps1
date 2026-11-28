<#
.SYNOPSIS
    Intune-detectiescript voor Printer-Installeren.ps1.

.DESCRIPTION
    Intune geeft detectiescripts geen parameters mee: vul hieronder naam, IP en driver in en upload een kopie
    van dit bestand bij de Win32-app (Detectieregels > Aangepast detectiescript; "32-bits proces" = Nee).
    Gevonden = tekst op stdout + exitcode 0. Niet gevonden = geen uitvoer + exitcode 1.
    Zet geen klantgegevens terug in deze (publieke) repo.
#>

# --- Invullen per klant ---
$Naam       = 'HP Color LaserJet Pro MFP M477'   # zelfde als -Naam bij installeren
$IP         = ''                                 # bijv. het IP van de printer; leeg = niet controleren
$DriverDeel = 'M477'                             # deel van de drivernaam; 'Universal' bij -Driver UPD

$p = Get-Printer -ErrorAction SilentlyContinue | Where-Object Name -eq $Naam
if (-not $p) { exit 1 }
if ($DriverDeel -and $p.DriverName -notlike "*$DriverDeel*") { exit 1 }
if ($IP) {
    $poort = Get-PrinterPort -ErrorAction SilentlyContinue | Where-Object Name -eq $p.PortName
    if (-not $poort -or $poort.PrinterHostAddress -ne $IP) { exit 1 }
}
Write-Output "Printer '$Naam' gevonden ($($p.DriverName), $($p.PortName))"
exit 0
