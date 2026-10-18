<#
.SYNOPSIS
    Zet foto's en video's uit een of meer bronmappen (bijv. een restore-map en de cameramap) in de juiste mappen van
    een doelmap, en voegt ze samen met wat er al staat. Bedoeld voor OneDrive op Windows.

.DESCRIPTION
    Waar een bestand heen gaat (Indeling 'Mappen', standaard):
    - Staat er ergens in de doelmap, hoe diep ook, een map met dezelfde naam als de map van het bestand, dan gaat het
      daarin. Bijv. bron ...\Reizen\Ierland\Dublin\foto.jpg en doel <Destination>\Camera\Dublin: de foto komt in
      Camera\Dublin. Submappen gaan eronder mee: Dublin\Dag1\foto.jpg -> Camera\Dublin\Dag1\foto.jpg.
    - Lijkt een mapnaam erop maar scheelt hij een paar letters (Dublin / Dubin), dan vraagt het script bij -Uitvoeren
      één keer per mapnaam of het dezelfde map is; het antwoord geldt voor alle bronmappen met die naam. In de
      proefdraai staat dat als VRAAG in het verslag.
    - Staan er meerdere mappen met die naam, dan kiest het de map waarvan de bovenliggende mappen het meest lijken op
      die in de bron.
    - Geen gelijke map: het bestand houdt dezelfde mapstructuur als in de bron (vanaf de bronmap). Die nieuwe mappen
      worden daarna ook gebruikt door de volgende bronmap. Een bestand direct in de bronmap komt direct in de doelmap.
    - Mappen als 2023, 2023-05, DCIM of 100APPLE komen overal voor en worden daarom nooit als 'dezelfde map' gezocht;
      ze gaan wel mee in de structuur onder de map waar ze in staan.
    Indeling 'Behouden': altijd dezelfde mapstructuur als in de bron, zonder te zoeken naar gelijke mappen.

    Locatie (-Locatie):
    - Leest bij foto's zonder albummap de GPS-gegevens (JPEG/TIFF zelf, HEIC en video's via Windows) en zoekt de
      plaatsnaam op bij OpenStreetMap (Nominatim, max. 1 opzoeking per seconde, per ~1 km één keer). De plaats staat
      in het verslag.
    - Foto's zonder albummap (direct in de bron, of in DCIM, 2023, ...) met een plaats waarvoor al een map in de doel
      staat (bijv. Dublin): het script stelt die map voor en zet ze er pas in na jouw ja (één vraag per plaats bij
      -Uitvoeren; in de proefdraai als VOORSTEL in het verslag).
    - Let op: de coördinaten gaan daarvoor naar OpenStreetMap, en bij OneDrive worden foto's die alleen online staan
      gedownload om de GPS te lezen. Daarom staat het standaard uit.

    Cloud only (-CloudOnly, alleen als de doelmap in OneDrive of een gesynchroniseerde SharePoint-bibliotheek staat):
    - Na elke portie (standaard 5 GB, -BatchGB) worden de nieuwe bestanden en hun mappen op 'alleen online' gezet
      (attrib +U -P, zoals 'Ruimte vrijmaken' in de Verkenner). OneDrive uploadt ze en haalt daarna de lokale kopie weg.
    - Het script wacht tot alle bestanden van de portie echt alleen online staan (dus geüpload zijn) en gaat dan pas
      verder. Zo staat er lokaal nooit veel meer dan één portie, en weet je dat alles in de cloud staat.
    - Duurt het langer dan -WachtMinuten (standaard 120) per portie, dan gaat het toch verder; de bestanden blijven
      gemarkeerd en OneDrive maakt ze later vrij. Mappen die op 'alleen online' staan houden dat ook voor nieuwe bestanden.

    SharePoint / OneDrive met bestanden die alleen online staan:
    - Synchroniseer één map waar bron en doel allebei in staan (bijv. de hele bibliotheek), niet twee mappen apart.
      Dan is -Verplaatsen in OneDrive/SharePoint gewoon een verplaatsing: niets wordt gedownload of opnieuw geüpload.
    - Kopiëren (zonder -Verplaatsen) downloadt elk bestand dat alleen online staat en uploadt het opnieuw.
    - -Vergelijken Auto (standaard): staat een van de twee bestanden alleen online, dan telt 'zelfde grootte en zelfde
      wijzigingsdatum' als dubbel, zonder te downloaden. -Vergelijken Inhoud: altijd op inhoud (SHA-256), downloadt wel.
    - -Locatie leest de GPS alleen van foto's zonder albummap (dat downloadt die foto's).

    Klaarzetten (-Klaarzetten <map>), bijv. Restore\Move met Camera als doel:
    - Er wordt vergeleken met de doelmap (Camera), maar er komt niets in. De nieuwe foto's worden verplaatst naar de
      klaarzetmap, in precies de mappen waar ze in de doel horen (Move\Reizen\Dublin\foto.jpg = Camera\Reizen\Dublin).
      Namen zijn al uniek gemaakt tegen de doel, dus er botst niets.
    - Dubbele foto's (staan al in de doel) gaan naar '<klaarzetmap> (dubbel)', niet naar de prullenbak.
    - Klaarzetten is altijd verplaatsen. Ligt de klaarzetmap in dezelfde gesynchroniseerde bibliotheek, dan wordt er
      niets gedownload. De klaarzetmap en de dubbelmap worden nooit als bron gelezen.
    - Daarna: controleer de klaarzetmap en sleep de inhoud ervan naar de doelmap (de mappen worden samengevoegd), of:
      .\Foto-Samenvoegen.ps1 -Source <klaarzetmap> -Destination <doel> -Indeling Behouden -Verplaatsen -Uitvoeren

    Samenvoegen:
    - Staat er in de doelmap al een bestand met precies dezelfde inhoud (SHA-256), ergens in de doelmap, dan wordt
      het overgeslagen. Ook dubbele bestanden tussen de bronmappen onderling worden maar één keer overgezet.
    - Zelfde naam maar andere inhoud: het nieuwe bestand krijgt ' (1)', ' (2)', ... achter de naam. Er wordt nooit
      iets overschreven.

    Veilig:
    - Zonder -Uitvoeren is het een proefdraai: er verandert niets, je krijgt alleen het overzicht (CSV op het bureaublad).
    - Standaard kopiëren. Met -Verplaatsen worden ze verplaatst; een bronbestand dat al in de doelmap staat gaat dan
      naar de prullenbak (bij OneDrive ook naar de OneDrive-prullenbak, dus terug te halen).
    - OneDrive: zonder -Locatie worden bestanden die alleen online staan pas gedownload als het script ze moet
      vergelijken (alleen als er in de doelmap een bestand met precies dezelfde grootte staat) of moet kopiëren.

.PARAMETER Source
    Een of meer bronmappen. Weglaten: je kiest ze in een venster (meerdere achter elkaar).

.PARAMETER Destination
    De doelmap, bijv. "$env:OneDrive\Afbeeldingen". Weglaten: kiezen in een venster. Ligt de doelmap in een bronmap,
    dan wordt hij als bron altijd overgeslagen (wat er al staat, blijft staan).

.PARAMETER Klaarzetten
    Map (bijv. in de restore-map) waarin de nieuwe foto's klaargezet worden in de mapstructuur van de doel, in plaats
    van ze meteen in de doel te zetten. Zie Klaarzetten hierboven.

.PARAMETER Uitsluiten
    Mappen (in de bron of de doel) die het script overslaat: niet lezen als bron, en nooit kiezen als doelmap.
    Bijv. -Uitsluiten "$env:OneDrive\Afbeeldingen\Schermafbeeldingen", 'D:\Restore\Prullenbak'.

.EXAMPLE
    .\Foto-Samenvoegen.ps1
    Mappen kiezen in een venster, proefdraai.

.EXAMPLE
    .\Foto-Samenvoegen.ps1 -Source 'D:\Restore', "$env:OneDrive\Camera" -Destination "$env:OneDrive\Afbeeldingen" -Locatie
    Proefdraai met plaatsnamen: laat zien wat er waarheen zou gaan, welke mappen erop lijken en waar de foto's genomen zijn.

.EXAMPLE
    .\Foto-Samenvoegen.ps1 -Source 'D:\Restore' -Destination "$env:OneDrive\Afbeeldingen" -Uitvoeren
    Echt kopiëren en samenvoegen.

.EXAMPLE
    $bib = "$env:USERPROFILE\Organisatie\Site - Documenten"
    .\Foto-Samenvoegen.ps1 -Source "$bib\Restore" -Destination "$bib\Camera" -Klaarzetten "$bib\Restore\Move" -Locatie
    Proefdraai: wat uit Restore nog niet in Camera staat, komt in Restore\Move in de mappen van Camera. Met -Uitvoeren echt.

.EXAMPLE
    .\Foto-Samenvoegen.ps1 -Source 'E:\Restore' -Destination "$env:OneDrive\Afbeeldingen" -Uitvoeren -CloudOnly -BatchGB 10
    Per 10 GB kopiëren, alleen online zetten en wachten tot OneDrive klaar is: weinig lokale schijfruimte nodig.
#>
[CmdletBinding()]
param(
    [string[]]$Source,
    [string]$Destination,
    [ValidateSet('Mappen', 'Behouden')]
    [string]$Indeling = 'Mappen',
    [switch]$Verplaatsen,
    [switch]$Uitvoeren,
    [switch]$Locatie,          # GPS lezen en plaatsnaam opzoeken (OpenStreetMap)
    [int]$MaxVerschil = 2,     # letters verschil waarbij een mapnaam 'lijkt op'
    [switch]$NietVragen,       # niets vragen: mappen die erop lijken en locatievoorstellen niet gebruiken
    [string]$Klaarzetten,      # nieuwe foto's hier klaarzetten in de mappen van de doel, niet in de doel zelf
    [string[]]$Uitsluiten = @(),
    [ValidateSet('Auto', 'Inhoud')]
    [string]$Vergelijken = 'Auto',  # Auto: bestanden die alleen online staan op grootte + datum (geen download)
    [switch]$CloudOnly,        # na elke portie: alleen online zetten en wachten tot OneDrive klaar is
    [double]$BatchGB = 5,      # grootte van een portie bij -CloudOnly
    [int]$WachtMinuten = 120,  # max. wachten per portie op OneDrive
    [string[]]$Extensies = @('.jpg', '.jpeg', '.png', '.heic', '.heif', '.gif', '.bmp', '.tif', '.tiff', '.webp',
        '.dng', '.cr2', '.cr3', '.nef', '.arw', '.orf', '.rw2', '.raf',
        '.mp4', '.mov', '.m4v', '.avi', '.3gp', '.mkv', '.mts')
)

Set-StrictMode -Version 2
$ErrorActionPreference = 'Stop'
$sep = [IO.Path]::DirectorySeparatorChar

# ---------- mappen kiezen ----------
function Select-Map([string]$Titel) {
    if ([Threading.Thread]::CurrentThread.GetApartmentState() -eq 'STA') {
        Add-Type -AssemblyName System.Windows.Forms
        $d = New-Object System.Windows.Forms.FolderBrowserDialog
        $d.Description = $Titel
        $d.ShowNewFolderButton = $true
        if ($d.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { return $d.SelectedPath }
        return $null
    }
    # pwsh draait soms niet in STA: dan het venster van de Windows-shell
    $f = (New-Object -ComObject Shell.Application).BrowseForFolder(0, $Titel, 0x51, 0)
    if ($f) { return $f.Self.Path }
    return $null
}

if (-not $Source) {
    $Source = @()
    do {
        $m = Select-Map 'Kies een bronmap (bijv. de restore-map of de cameramap)'
        if ($m) { $Source += $m; Write-Host "Bron: $m" }
        $meer = if ($m) { Read-Host 'Nog een bronmap toevoegen? (j/n)' } else { 'n' }
    } while ($meer -match '^j')
}
if (-not $Destination) { $Destination = Select-Map 'Kies de doelmap' }
if (-not $Source -or -not $Destination) { throw 'Geen bron- of doelmap gekozen.' }

$Source = @($Source | ForEach-Object { (Resolve-Path -LiteralPath $_).ProviderPath.TrimEnd('\', '/') })
$Destination = [IO.Path]::GetFullPath($Destination).TrimEnd('\', '/')
if (-not (Test-Path -LiteralPath $Destination)) {
    if ($Uitvoeren) { New-Item -ItemType Directory -Path $Destination | Out-Null }
    else { Write-Host "Doelmap bestaat nog niet (wordt aangemaakt bij -Uitvoeren): $Destination" }
}
# uitgesloten mappen: de doelmap zelf (als bron) en wat met -Uitsluiten is opgegeven
$Uitsluiten = @($Uitsluiten | Where-Object { $_ } | ForEach-Object { [IO.Path]::GetFullPath($_).TrimEnd('\', '/') })
$Dubbelmap = $null
if ($Klaarzetten) {
    $Klaarzetten = [IO.Path]::GetFullPath($Klaarzetten).TrimEnd('\', '/')
    $Dubbelmap = "$Klaarzetten (dubbel)"
    if ($Klaarzetten -eq $Destination -or $Klaarzetten.StartsWith($Destination + $sep, 'OrdinalIgnoreCase') -or
        $Destination.StartsWith($Klaarzetten + $sep, 'OrdinalIgnoreCase')) { throw 'De klaarzetmap mag niet in de doelmap liggen (of andersom).' }
    $Verplaatsen = [switch]$true
    $Uitsluiten += $Klaarzetten, $Dubbelmap
    Write-Host "Klaarzetten in: $Klaarzetten (dubbel: $Dubbelmap); vergelijken met: $Destination"
}
function Get-Klaarpad([string]$Pad) {   # doelpad -> waar het nu echt komt (de klaarzetmap of de doel zelf)
    if ($Klaarzetten) { return $Klaarzetten + $Pad.Substring($Destination.Length) } else { return $Pad }
}
function Test-Uitgesloten([string]$Pad) {
    foreach ($u in $Uitsluiten) { if ($Pad -eq $u -or $Pad.StartsWith($u + $sep, 'OrdinalIgnoreCase')) { return $true } }
    return $false
}
foreach ($bron in $Source) {
    if ($Destination -eq $bron) { throw "Bron en doel zijn dezelfde map: $bron" }
    if ($Destination.StartsWith($bron + $sep, 'OrdinalIgnoreCase')) {
        Write-Host "De doelmap ligt in bronmap ${bron}: de doelmap wordt als bron overgeslagen." -ForegroundColor Yellow
    }
}
if ($Uitsluiten.Count) { Write-Host "Uitgesloten: $($Uitsluiten -join ', ')" }

# ---------- cloud only (OneDrive) ----------
if ($CloudOnly) {
    # OneDrive zelf en gesynchroniseerde SharePoint-bibliotheken (C:\Users\<naam>\<organisatie>\<site> - Documenten)
    $odRoots = @($env:OneDrive, $env:OneDriveCommercial, $env:OneDriveConsumer)
    try {
        Get-ChildItem 'HKCU:\Software\Microsoft\OneDrive\Accounts' -Recurse -ErrorAction SilentlyContinue |
            Where-Object { $_.PSParentPath -like '*\Tenants' -or $_.PSChildName -eq 'ScopeIdToMountPointPathCache' } |
            ForEach-Object {
                $k = $_
                foreach ($n in $k.GetValueNames()) {
                    if ($n -match '^[A-Za-z]:\\') { $odRoots += $n }                 # Tenants: de naam is het pad
                    $v = $k.GetValue($n); if ($v -is [string] -and $v -match '^[A-Za-z]:\\') { $odRoots += $v }
                }
            }
    } catch { }
    $odRoots = @($odRoots | Where-Object { $_ } | ForEach-Object { $_.TrimEnd('\') } | Select-Object -Unique)
    $inOd = @($odRoots | Where-Object { $Destination -eq $_ -or $Destination.StartsWith($_ + $sep, 'OrdinalIgnoreCase') }).Count
    if (-not $inOd) { throw "-CloudOnly kan alleen als de doelmap in OneDrive of een gesynchroniseerde SharePoint-bibliotheek staat. Gevonden: $($odRoots -join '; ')" }
    if (-not (Get-Process -Name OneDrive -ErrorAction SilentlyContinue)) {
        Write-Host 'Let op: OneDrive draait niet. Start OneDrive, anders wordt er niets geüpload en wacht het script tot de tijd om is.' -ForegroundColor Yellow
    }
}
$portie = New-Object 'System.Collections.Generic.List[string]'
$portieBytes = [long]0
$cloudTeller = @{ vrij = 0; wachtend = 0 }

function Invoke-CloudOnly {
    if (-not $portie.Count) { return }
    $mappen = @($portie | ForEach-Object { Split-Path $_ -Parent } | Select-Object -Unique)
    foreach ($m in $mappen) { & attrib.exe +U -P "$m" | Out-Null }
    foreach ($p in $portie) { & attrib.exe +U -P "$p" | Out-Null }
    $eind = (Get-Date).AddMinutes($WachtMinuten); $open = @($portie)
    while ($open.Count -and (Get-Date) -lt $eind) {
        $open = @($open | Where-Object { (Test-Path -LiteralPath $_) -and -not (Test-AlleenOnline $_) })
        $klaar = $portie.Count - $open.Count
        Write-Progress -Id 2 -Activity 'Wachten op OneDrive (uploaden en lokaal vrijmaken)' -Status "$klaar van $($portie.Count) alleen online" `
            -PercentComplete ([int](100 * $klaar / $portie.Count))
        if ($open.Count) { Start-Sleep -Seconds 20 }
    }
    Write-Progress -Id 2 -Activity 'Wachten op OneDrive' -Completed
    $cloudTeller.vrij += $portie.Count - $open.Count; $cloudTeller.wachtend += $open.Count
    if ($open.Count) { Write-Host "OneDrive is na $WachtMinuten min nog bezig met $($open.Count) bestand(en); ze blijven gemarkeerd en worden later vrijgemaakt." -ForegroundColor Yellow }
    $portie.Clear(); $script:portieBytes = 0
}

# ---------- bestanden in de doelmap: op grootte, hash pas als het nodig is ----------
$opGrootte = @{}   # [long] -> List[pad]
$hashes = @{}      # pad -> sha256
$bronVan = @{}     # doelpad -> bronpad (proefdraai: het doel bestaat dan nog niet)
$bezet = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)

function Get-Echt([string]$Pad) {   # het bestand dat er echt staat (in de proefdraai: de bron)
    if ($bronVan.ContainsKey($Pad) -and -not (Test-Path -LiteralPath $Pad)) { return $bronVan[$Pad] } else { return $Pad }
}
function Test-AlleenOnline([string]$Pad) {
    # RecallOnDataAccess (0x400000) of Offline (0x1000): de inhoud staat alleen in de cloud, lezen = downloaden
    try { return [bool]([int](Get-Item -LiteralPath (Get-Echt $Pad) -Force).Attributes -band 0x401000) } catch { return $false }
}
function Test-Dubbel([IO.FileInfo]$Bron, [string]$Doel) {
    # @(dubbel?, hoe) — bij 'Auto' en een bestand dat alleen online staat: grootte (al gelijk) + wijzigingsdatum
    if ($Vergelijken -eq 'Auto' -and ((Test-AlleenOnline $Bron.FullName) -or (Test-AlleenOnline $Doel))) {
        $d = Get-Item -LiteralPath (Get-Echt $Doel) -Force
        return @(([math]::Abs(($d.LastWriteTimeUtc - $Bron.LastWriteTimeUtc).TotalSeconds) -le 2), 'grootte + datum, online')
    }
    return @(((Get-Hash $Bron.FullName) -eq (Get-Hash $Doel)), 'inhoud')
}
function Get-Hash([string]$Pad) {
    if (-not $hashes.ContainsKey($Pad)) {
        $hashes[$Pad] = (Get-FileHash -LiteralPath (Get-Echt $Pad) -Algorithm SHA256).Hash
    }
    return $hashes[$Pad]
}
function Add-BestandIndex([string]$Pad, [long]$Grootte, [string]$Hash) {
    if (-not $opGrootte.ContainsKey($Grootte)) { $opGrootte[$Grootte] = New-Object 'System.Collections.Generic.List[string]' }
    $opGrootte[$Grootte].Add($Pad); [void]$bezet.Add($Pad)
    if ($Hash) { $hashes[$Pad] = $Hash }
}

# ---------- mappen in de doelmap: op naam ----------
# namen die overal voorkomen: nooit als 'dezelfde map' zoeken, wel meenemen in de structuur
$generiek = '^(?:\d{1,4}|\d{4}[-_ .]\d{2}(?:[-_ .]\d{2})?|DCIM|\d{3}[A-Z_]+)$'
$mapIndex = @{}    # mapnaam (kleine letters) -> List[pad]
$naamCache = @{}   # 'naam' -> @(doelpad of '', uitleg)   (één vraag per naam)
$matchCache = @{}  # bronmap -> @(doelpad of '', uitleg)

function Add-MapIndex([string]$Naam, [string]$Pad) {
    $k = $Naam.ToLower()
    if (-not $mapIndex.ContainsKey($k)) { $mapIndex[$k] = New-Object 'System.Collections.Generic.List[string]' }
    if (-not $mapIndex[$k].Contains($Pad)) { $mapIndex[$k].Add($Pad) }
}
function Get-Relatief([string]$Pad) {
    $r = $Pad.Substring($Destination.Length).TrimStart('\', '/')
    if ($r) { return $r } else { return '(doelmap)' }
}
function Get-Afstand([string]$a, [string]$b) {   # Levenshtein: aantal letters verschil
    $v0 = [int[]](0..$b.Length); $v1 = New-Object int[] ($b.Length + 1)
    for ($i = 0; $i -lt $a.Length; $i++) {
        $v1[0] = $i + 1
        for ($j = 0; $j -lt $b.Length; $j++) {
            $kost = [int]($a[$i] -ne $b[$j])
            $v1[$j + 1] = [math]::Min([math]::Min($v1[$j] + 1, $v0[$j + 1] + 1), $v0[$j] + $kost)
        }
        $v0 = [int[]]$v1.Clone()
    }
    return $v0[$b.Length]
}

# Zoekt een map in de doel met deze naam (of een die erop lijkt, na een ja). $Vraag: de tekst voor de vraag.
# $Pad: het bronpad, om bij meerdere mappen met dezelfde naam de best passende te kiezen.
function Find-Naam([string]$Naam, [string]$Vraag, [string]$Pad, [string]$Soort) {
    $k = $Naam.ToLower(); $sleutel = "$Soort|$k"
    if ($Naam -match $generiek -or -not $Naam) { return @('', '') }
    $kandPad = $null; $bd = 0
    if ($mapIndex.ContainsKey($k)) {
        $kand = @($mapIndex[$k])
        if ($kand.Count -eq 1) { $kandPad = $kand[0]; $extra = '' }
        else {
            $delen = $Pad.ToLower().Split([char[]]'\/')
            $kandPad = $kand | Sort-Object { - @($_.ToLower().Split([char[]]'\/') | Where-Object { $delen -contains $_ }).Count }, Length |
                Select-Object -First 1
            $extra = " (uit $($kand.Count) mappen met die naam)"
        }
        # gelijke mapnaam: meteen; een plaats uit de GPS: altijd eerst vragen
        if ($Soort -eq 'map') { return @($kandPad, "zelfde map: $(Get-Relatief $kandPad)$extra") }
    }
    if ($naamCache.ContainsKey($sleutel)) { return $naamCache[$sleutel] }
    $res = @('', '')
    if (-not $kandPad -and $Naam.Length -ge 4) {
        $beste = $null; $bd = 99
        foreach ($kk in @($mapIndex.Keys)) {
            if ([math]::Abs($kk.Length - $k.Length) -gt $MaxVerschil -or $kk -match $generiek) { continue }
            $dd = Get-Afstand $k $kk
            if ($dd -lt $bd) { $bd = $dd; $beste = $kk }
        }
        if ($beste -and $bd -le $MaxVerschil -and $bd -le [math]::Floor($k.Length / 3)) { $kandPad = $mapIndex[$beste][0] } else { $bd = 0 }
    }
    if ($kandPad) {
        $rel = Get-Relatief $kandPad
        $verschil = if ($bd) { " ($bd letter(s) verschil)" } else { '' }
        if ($Uitvoeren -and -not $NietVragen) {
            $ant = Read-Host "$Vraag '$rel'$verschil. Daarin zetten? (j/n)"
            if ($ant -match '^j') {
                $res = @($kandPad, "$Soort '$Naam' -> $rel (bevestigd)")
                if ($Soort -eq 'map') { Add-MapIndex $Naam $kandPad }   # volgende mappen met die naam komen er meteen in
            } else { $res = @('', "$Soort '$Naam' -> $rel (niet gedaan)") }
        } else { $res = @('', "VRAAG bij -Uitvoeren: $Soort '$Naam' -> $rel") }
    }
    $naamCache[$sleutel] = $res
    return $res
}

function Find-Match([string]$BronDir) {
    if (-not $matchCache.ContainsKey($BronDir)) {
        $naam = Split-Path $BronDir -Leaf
        $matchCache[$BronDir] = Find-Naam $naam "Map '$naam' (in $BronDir) lijkt op" $BronDir 'map'
    }
    return $matchCache[$BronDir]
}

# Geeft @(doelmap, uitleg, album) terug; album = $false als het bestand in geen albummap staat.
function Get-Doelmap($Bron, [IO.FileInfo]$Bestand) {
    $rest = @(); $d = $Bestand.DirectoryName; $uitleg = ''
    if ($Indeling -eq 'Mappen') {
        # van de map van het bestand omhoog tot de bronmap: de eerste map met een gelijke map in de doel wint
        while ($d.Length -gt $Bron.Length) {
            $m = Find-Match $d
            if ($m[0]) {
                $doel = $m[0]
                foreach ($r in $rest) { $doel = Join-Path $doel $r; Add-MapIndex $r $doel }
                return @($doel, $m[1], $true)
            }
            if ($m[1] -and -not $uitleg) { $uitleg = $m[1] }
            $rest = @(Split-Path $d -Leaf) + $rest
            $d = Split-Path $d -Parent
        }
    } else {
        $rel = $d.Substring($Bron.Length).TrimStart('\', '/')
        if ($rel) { $rest = $rel.Split([char[]]'\/') }
    }
    # geen gelijke map: zelfde structuur als in de bron
    $album = [bool]@($rest | Where-Object { $_ -notmatch $generiek }).Count
    $doel = $Destination
    foreach ($r in $rest) { $doel = Join-Path $doel $r; Add-MapIndex $r $doel }
    $tekst = if ($rest.Count) { 'zelfde structuur als de bron' } else { 'direct in de doelmap' }
    if ($uitleg) { $tekst = "$tekst ($uitleg)" }
    return @($doel, $tekst, $album)
}

# ---------- locatie ----------
$shell = $null
$shellMappen = @{}
$plaatsCache = @{}   # 'lat,lon' (2 decimalen, ~1 km) -> @(plaats, land)
$laatsteOpzoeking = [datetime]::MinValue

function Get-ExifGps([string]$Pad) {
    # GPS uit de EXIF van een JPEG of TIFF, zonder het beeld te decoderen (eerste 256 KB is genoeg)
    $fs = [IO.File]::OpenRead($Pad)
    try { $buf = New-Object byte[] 262144; $n = $fs.Read($buf, 0, $buf.Length) } finally { $fs.Dispose() }
    if ($n -lt 16) { return $null }
    $t = -1
    if ($buf[0] -eq 0xFF -and $buf[1] -eq 0xD8) {
        $p = 2
        while ($p + 10 -lt $n -and $buf[$p] -eq 0xFF) {
            $marker = $buf[$p + 1]; $len = ([int]$buf[$p + 2] -shl 8) + $buf[$p + 3]
            if ($marker -eq 0xE1 -and [Text.Encoding]::ASCII.GetString($buf, $p + 4, 4) -eq 'Exif') { $t = $p + 10; break }
            if ($marker -eq 0xDA) { break }
            $p += 2 + $len
        }
    } elseif (($buf[0] -eq 0x49 -and $buf[1] -eq 0x49) -or ($buf[0] -eq 0x4D -and $buf[1] -eq 0x4D)) { $t = 0 }
    if ($t -lt 0) { return $null }
    $le = $buf[$t] -eq 0x49
    $u16 = { param($o) $o += $t; if ($le) { [int]$buf[$o] + ([int]$buf[$o + 1] -shl 8) } else { ([int]$buf[$o] -shl 8) + $buf[$o + 1] } }
    $u32 = { param($o) $o += $t; if ($le) { [uint32]$buf[$o] + ([uint32]$buf[$o + 1] -shl 8) + ([uint32]$buf[$o + 2] -shl 16) + ([uint32]$buf[$o + 3] -shl 24) }
        else { ([uint32]$buf[$o] -shl 24) + ([uint32]$buf[$o + 1] -shl 16) + ([uint32]$buf[$o + 2] -shl 8) + [uint32]$buf[$o + 3] } }
    $ifd = & $u32 4; $gps = $null
    for ($i = 0; $i -lt (& $u16 $ifd); $i++) {
        $e = $ifd + 2 + 12 * $i
        if ((& $u16 $e) -eq 0x8825) { $gps = & $u32 ($e + 8) }
    }
    if ($null -eq $gps -or $t + $gps + 2 -ge $n) { return $null }
    $w = @{}
    for ($i = 0; $i -lt (& $u16 $gps); $i++) {
        $e = $gps + 2 + 12 * $i; $tag = & $u16 $e
        if ($tag -eq 1 -or $tag -eq 3) { $w[$tag] = [char]$buf[$t + $e + 8] }
        elseif ($tag -eq 2 -or $tag -eq 4) {
            $o = & $u32 ($e + 8); $graden = 0.0
            foreach ($j in 0..2) {
                $teller = & $u32 ($o + 8 * $j); $noemer = & $u32 ($o + 8 * $j + 4)
                if ($noemer) { $graden += ($teller / $noemer) / [math]::Pow(60, $j) }
            }
            $w[$tag] = $graden
        }
    }
    if (-not ($w.ContainsKey(2) -and $w.ContainsKey(4))) { return $null }
    $lat = $w[2]; $lon = $w[4]
    if ($w[1] -eq 'S') { $lat = -$lat }; if ($w[3] -eq 'W') { $lon = -$lon }
    if ($lat -eq 0 -and $lon -eq 0) { return $null }
    return @($lat, $lon)
}

function Get-ShellGps([IO.FileInfo]$Bestand) {
    # HEIC, video's: de GPS-eigenschappen van Windows
    if (-not $shell) { try { $script:shell = New-Object -ComObject Shell.Application } catch { return $null } }
    try {
        $dir = $Bestand.DirectoryName
        if (-not $shellMappen.ContainsKey($dir)) { $shellMappen[$dir] = $shell.Namespace($dir) }
        $item = $shellMappen[$dir].ParseName($Bestand.Name)
        $lat = $item.ExtendedProperty('System.GPS.LatitudeDecimal'); $lon = $item.ExtendedProperty('System.GPS.LongitudeDecimal')
        if ($null -ne $lat -and $null -ne $lon -and -not ($lat -eq 0 -and $lon -eq 0)) { return @([double]$lat, [double]$lon) }
    } catch { }
    return $null
}

function Get-Plaats([IO.FileInfo]$Bestand) {
    $gps = $null
    try {
        if ($Bestand.Extension.ToLower() -in '.jpg', '.jpeg', '.tif', '.tiff') { $gps = Get-ExifGps $Bestand.FullName }
        if (-not $gps) { $gps = Get-ShellGps $Bestand }
    } catch { }
    if (-not $gps) { return @('', '', '') }
    $coord = '{0:0.00000},{1:0.00000}' -f $gps[0], $gps[1]
    $sleutel = '{0:0.00},{1:0.00}' -f $gps[0], $gps[1]
    if (-not $plaatsCache.ContainsKey($sleutel)) {
        $plaatsCache[$sleutel] = @('', '')
        try {
            $wacht = 1100 - ((Get-Date) - $script:laatsteOpzoeking).TotalMilliseconds
            if ($wacht -gt 0) { Start-Sleep -Milliseconds ([int]$wacht) }
            $script:laatsteOpzoeking = Get-Date
            $inv = [Globalization.CultureInfo]::InvariantCulture
            $url = 'https://nominatim.openstreetmap.org/reverse?format=jsonv2&zoom=10&accept-language=nl&lat={0}&lon={1}' -f $gps[0].ToString($inv), $gps[1].ToString($inv)
            $r = Invoke-RestMethod -Uri $url -Headers @{ 'User-Agent' = 'Foto-Samenvoegen.ps1 (persoonlijk gebruik)' } -TimeoutSec 15
            $a = $r.address; $plaats = ''
            foreach ($veld in 'city', 'town', 'village', 'municipality', 'county', 'state') {
                if ($a.PSObject.Properties[$veld] -and $a.$veld) { $plaats = $a.$veld; break }
            }
            $land = if ($a.PSObject.Properties['country']) { $a.country } else { '' }
            $plaatsCache[$sleutel] = @($plaats, $land)
        } catch { Write-Verbose "Plaats opzoeken mislukt voor $coord : $($_.Exception.Message)" }
    }
    return @($plaatsCache[$sleutel][0], $plaatsCache[$sleutel][1], $coord)
}

Write-Host "Doelmap inlezen: $Destination"
if (Test-Path -LiteralPath $Destination) {
    Get-ChildItem -LiteralPath $Destination -Recurse -Force -ErrorAction SilentlyContinue | ForEach-Object {
        if ($_.PSIsContainer) { if (-not (Test-Uitgesloten $_.FullName)) { Add-MapIndex $_.Name $_.FullName } }
        elseif ($Extensies -contains $_.Extension.ToLower()) { Add-BestandIndex $_.FullName $_.Length $null }
    }
}

if ($Klaarzetten -and (Test-Path -LiteralPath $Klaarzetten)) {
    # al klaargezet bij een vorige keer: telt mee alsof het al in de doel staat
    Get-ChildItem -LiteralPath $Klaarzetten -Recurse -Force -ErrorAction SilentlyContinue | ForEach-Object {
        $v = $Destination + $_.FullName.Substring($Klaarzetten.Length)
        if ($_.PSIsContainer) { Add-MapIndex $_.Name $v }
        elseif ($Extensies -contains $_.Extension.ToLower()) { $bronVan[$v] = $_.FullName; Add-BestandIndex $v $_.Length $null }
    }
}

# ---------- bronbestanden ----------
$bestanden = foreach ($bron in $Source) {
    Get-ChildItem -LiteralPath $bron -Recurse -File -Force -ErrorAction SilentlyContinue |
        Where-Object { $Extensies -contains $_.Extension.ToLower() -and -not $_.FullName.StartsWith($Destination + $sep, 'OrdinalIgnoreCase') -and -not (Test-Uitgesloten $_.FullName) } |
        ForEach-Object { [pscustomobject]@{ Bron = $bron; Bestand = $_ } }
}
$totaal = @($bestanden).Count
Write-Host "$totaal foto's/video's gevonden in $($Source.Count) bronmap(pen). $(if ($Uitvoeren) { 'UITVOEREN' } else { 'PROEFDRAAI: er verandert niets' })$(if ($Locatie) { ', met locatie' })."

$verslag = New-Object 'System.Collections.Generic.List[object]'
$teller = @{ nieuw = 0; hernoemd = 0; dubbel = 0; fout = 0; download = 0 }
$i = 0
if ($Verplaatsen) { Add-Type -AssemblyName Microsoft.VisualBasic }

foreach ($b in $bestanden) {
    $i++; $f = $b.Bestand; $map = ''; $mapUitleg = ''; $plaats = ''; $land = ''; $coord = ''
    Write-Progress -Activity "Foto's samenvoegen" -Status "$i van $totaal : $($f.Name)" -PercentComplete ([int](100 * $i / [math]::Max($totaal, 1)))
    try {
        $map, $mapUitleg, $album = Get-Doelmap $b.Bron $f
        if ($Locatie -and -not $album) {
            # foto zonder albummap: plaats uit de GPS; bestaat daar al een map voor, dan eerst vragen
            $plaats, $land, $coord = Get-Plaats $f
            if ($plaats) {
                $lm = Find-Naam $plaats "Foto's zonder albummap uit $plaats ($land): map" $f.FullName 'plaats'
                if ($lm[0]) { $map = $lm[0]; $mapUitleg = $lm[1] }
                elseif ($lm[1]) { $mapUitleg = "$mapUitleg; $($lm[1] -replace '^VRAAG', 'VOORSTEL')" }
            }
        }

        # staat dezelfde inhoud al ergens in de doelmap?
        $dubbelVan = $null; $bronHash = $null; $hoe = ''
        if ($opGrootte.ContainsKey($f.Length)) {
            foreach ($p in $opGrootte[$f.Length]) {
                $t = Test-Dubbel $f $p
                if ($t[0]) { $dubbelVan = $p; $hoe = $t[1]; break }
            }
            if ($hashes.ContainsKey($f.FullName)) { $bronHash = $hashes[$f.FullName] }
        }
        if ($dubbelVan) {
            $actie = "overgeslagen (staat er al; $hoe)"; $doel = $dubbelVan; $teller.dubbel++
            if ($Dubbelmap) {
                $dd = Join-Path (Join-Path $Dubbelmap (Split-Path $b.Bron -Leaf)) $f.FullName.Substring($b.Bron.Length).TrimStart('\', '/')
                $actie = "dubbel: naar $Dubbelmap"
                if ($Uitvoeren) {
                    $n = 0; $basis = $dd
                    while (Test-Path -LiteralPath $dd) { $n++; $dd = Join-Path (Split-Path $basis -Parent) ('{0} ({1}){2}' -f $f.BaseName, $n, $f.Extension) }
                    New-Item -ItemType Directory -Path (Split-Path $dd -Parent) -Force | Out-Null
                    Move-Item -LiteralPath $f.FullName -Destination $dd
                }
            } elseif ($Uitvoeren -and $Verplaatsen) {
                [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($f.FullName, 'OnlyErrorDialogs', 'SendToRecycleBin')
                $actie = 'dubbel: bron naar de prullenbak'
            }
        } else {
            $doel = Join-Path $map $f.Name; $n = 0
            while ($bezet.Contains($doel) -or (Test-Path -LiteralPath $doel) -or ($Klaarzetten -and (Test-Path -LiteralPath (Get-Klaarpad $doel)))) {
                $n++; $doel = Join-Path $map ('{0} ({1}){2}' -f $f.BaseName, $n, $f.Extension)
            }
            if ($n -gt 0) { $actie = 'hernoemd (andere foto met dezelfde naam)'; $teller.hernoemd++ } else { $actie = 'nieuw'; $teller.nieuw++ }
            if (-not $Verplaatsen -and (Test-AlleenOnline $f.FullName)) { $teller.download++ }
            $echt = Get-Klaarpad $doel
            if ($Uitvoeren) {
                $echtMap = Split-Path $echt -Parent
                if (-not (Test-Path -LiteralPath $echtMap)) { New-Item -ItemType Directory -Path $echtMap -Force | Out-Null }
                if ($Verplaatsen) { Move-Item -LiteralPath $f.FullName -Destination $echt } else { Copy-Item -LiteralPath $f.FullName -Destination $echt }
                if ($CloudOnly) {
                    $portie.Add($echt); $portieBytes += $f.Length
                    if ($portieBytes -ge $BatchGB * 1GB) { Invoke-CloudOnly }
                }
            }
            $actie = $(if ($Klaarzetten) { 'klaarzetten: ' } elseif ($Verplaatsen) { 'verplaatsen: ' } else { 'kopiëren: ' }) + $actie
            $bronVan[$doel] = $(if ($Uitvoeren) { $echt } else { $f.FullName })
            Add-BestandIndex $doel $f.Length $bronHash
        }
    } catch {
        $actie = "FOUT: $($_.Exception.Message)"; $doel = ''; $dubbelVan = $null; $teller.fout++
    }
    $verslag.Add([pscustomobject]@{
            Bron = $f.FullName; Doel = $(if ($Klaarzetten -and $doel -and -not $dubbelVan) { Get-Klaarpad $doel } else { $doel })
            Straks = $(if ($Klaarzetten -and -not $dubbelVan) { $doel } else { '' }); Actie = $actie; Map = $mapUitleg
            Plaats = $plaats; Land = $land; GPS = $coord
        })
}
Write-Progress -Activity "Foto's samenvoegen" -Completed
if ($Uitvoeren -and $CloudOnly) { Invoke-CloudOnly }

# ---------- verslag ----------
$stempel = Get-Date -Format 'yyyyMMdd-HHmmss'
$bureaublad = [Environment]::GetFolderPath('Desktop'); if (-not $bureaublad) { $bureaublad = $HOME }
$csvMap = $(if ($Uitvoeren -and -not $Klaarzetten -and (Test-Path -LiteralPath $Destination)) { $Destination } else { $bureaublad })
$csv = Join-Path $csvMap ("foto-samenvoegen-$stempel" + $(if ($Uitvoeren) { '' } else { '-proefdraai' }) + '.csv')
$verslag | Export-Csv -LiteralPath $csv -NoTypeInformation -Delimiter ';' -Encoding UTF8

Write-Host ''
Write-Host "Nieuw:                $($teller.nieuw)"
Write-Host "Hernoemd:             $($teller.hernoemd)"
Write-Host "Al aanwezig (dubbel): $($teller.dubbel)"
Write-Host "Fouten:               $($teller.fout)"
if ($teller.download) {
    Write-Host "Let op: $($teller.download) bestand(en) staan alleen online en worden bij kopiëren gedownload en opnieuw geüpload. Met -Verplaatsen (zelfde gesynchroniseerde bibliotheek) niet." -ForegroundColor Yellow
}
if ($Locatie) { Write-Host "Met plaats:           $(@($verslag | Where-Object { $_.Plaats }).Count)" }
if ($CloudOnly -and $Uitvoeren) { Write-Host "Alleen online:        $($cloudTeller.vrij) (nog bezig in OneDrive: $($cloudTeller.wachtend))" }
elseif ($CloudOnly) { Write-Host "Cloud only:           bij -Uitvoeren per $BatchGB GB alleen online zetten en wachten op OneDrive" }
$vragen = @($verslag | ForEach-Object { [regex]::Matches($_.Map, '(?:VRAAG|VOORSTEL) bij -Uitvoeren: ([^;)]+)') } |
    ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
if ($vragen.Count) {
    Write-Host "`nWordt gevraagd bij -Uitvoeren:"
    $vragen | ForEach-Object { Write-Host "  $_" }
}
Write-Host "Verslag:              $csv"
if ($Klaarzetten -and $Uitvoeren) {
    Write-Host "`nKlaargezet in $Klaarzetten. Controleer het en sleep de inhoud naar $Destination, of:" -ForegroundColor Green
    Write-Host "  .\Foto-Samenvoegen.ps1 -Source '$Klaarzetten' -Destination '$Destination' -Indeling Behouden -Verplaatsen -Uitvoeren"
}
if (-not $Uitvoeren) { Write-Host "`nDit was een proefdraai. Klopt het? Draai opnieuw met -Uitvoeren (eventueel met -Verplaatsen)." -ForegroundColor Yellow }
