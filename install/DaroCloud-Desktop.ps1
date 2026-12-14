<#
  Installeert of werkt de DaroCloud desktop-app bij (Windows 10/11, 64-bit).

  Gebruik (PowerShell):
      irm https://github.com/24robin-droid/darocloud-desktop/releases/latest/download/DaroCloud-Desktop.ps1 | iex

  Wat het doet:
    1. Vraagt om beheerdersrechten (nodig voor het certificaat en de installatie).
    2. Zet het DaroCloud-certificaat bij de vertrouwde uitgevers, zodat Windows
       de app als "Aegis ICT (DaroCloud)" herkent.
    3. Downloadt de nieuwste installer, controleert de checksum en handtekening
       en installeert hem stil.
#>
$ErrorActionPreference = "Stop"
$Repo = "24robin-droid/darocloud-desktop"
# Pinned DaroCloud code-signing certificate (made 14 Dec 2026, valid until 2036-12-14).
# A new certificate means changing this line on purpose.
$ExpectedThumbprint = "2FF447F956E4C60384250CE7940B1470041B046B"
if ($ExpectedThumbprint -like "__*") { $ExpectedThumbprint = "" }

[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$ProgressPreference = "SilentlyContinue"

function Write-Stap($tekst) { Write-Host ""; Write-Host "== $tekst" -ForegroundColor Cyan }

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "Beheerdersrechten nodig, er komt een Windows-vraag in beeld..." -ForegroundColor Yellow
    $self = Join-Path $env:TEMP "DaroCloud-Desktop.ps1"
    if ($PSCommandPath) { Copy-Item $PSCommandPath $self -Force }
    else { Invoke-WebRequest -UseBasicParsing "https://github.com/$Repo/releases/latest/download/DaroCloud-Desktop.ps1" -OutFile $self }
    Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$self`""
    return
}

if (-not [Environment]::Is64BitOperatingSystem) { throw "De DaroCloud-app werkt alleen op 64-bit Windows." }

$work = Join-Path $env:TEMP ("darocloud-install-" + [Guid]::NewGuid().ToString("N").Substring(0, 8))
New-Item -ItemType Directory -Force $work | Out-Null

try {
    Write-Stap "Nieuwste versie opzoeken"
    $release = Invoke-RestMethod -UseBasicParsing -Headers @{ "User-Agent" = "DaroCloud-Installer" } "https://api.github.com/repos/$Repo/releases/latest"
    $msiAsset = $release.assets | Where-Object { $_.name -like "*.msi" } | Select-Object -First 1
    if (-not $msiAsset) { throw "Geen installer gevonden in release $($release.tag_name)." }
    Write-Host "Versie: $($release.tag_name)"

    function Get-Asset($name) {
        $a = $release.assets | Where-Object { $_.name -eq $name } | Select-Object -First 1
        if (-not $a) { return $null }
        $dest = Join-Path $work $name
        Invoke-WebRequest -UseBasicParsing $a.browser_download_url -OutFile $dest
        return $dest
    }

    Write-Stap "Certificaat vertrouwen"
    $cerPath = Get-Asset "DaroCloud-codesign.cer"
    $signer = $null
    if ($cerPath) {
        $signer = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($cerPath)
        if ($ExpectedThumbprint -and $signer.Thumbprint -ne $ExpectedThumbprint) {
            throw "Het certificaat in de release klopt niet (verwacht $ExpectedThumbprint, gekregen $($signer.Thumbprint)). Installatie gestopt."
        }
        $eku = $signer.Extensions | Where-Object { $_.Oid.Value -eq "2.5.29.37" }
        if (-not $eku -or $eku.Format($false) -notmatch "1\.3\.6\.1\.5\.5\.7\.3\.3|Code Signing") {
            throw "Het certificaat is geen code-signing-certificaat. Installatie gestopt."
        }
        foreach ($store in "Root", "TrustedPublisher") {
            $s = New-Object System.Security.Cryptography.X509Certificates.X509Store($store, "LocalMachine")
            $s.Open("ReadWrite")
            if (-not ($s.Certificates | Where-Object { $_.Thumbprint -eq $signer.Thumbprint })) { $s.Add($signer) }
            $s.Close()
        }
        Write-Host "Vertrouwd: $($signer.Subject)"
    } else {
        Write-Host "Deze versie is niet ondertekend; Windows kan een waarschuwing tonen." -ForegroundColor Yellow
    }

    Write-Stap "Installer downloaden"
    $msi = Get-Asset $msiAsset.name
    $sums = Get-Asset "SHA256SUMS.txt"
    if ($sums) {
        $line = Get-Content $sums | Where-Object { $_ -match [regex]::Escape($msiAsset.name) + "$" } | Select-Object -First 1
        $want = ($line -split "\s+")[0]
        $have = (Get-FileHash $msi -Algorithm SHA256).Hash.ToLower()
        if (-not $want -or $want -ne $have) { throw "Checksum van de installer klopt niet. Installatie gestopt." }
        Write-Host "Checksum klopt."
    }
    if ($signer) {
        $sig = Get-AuthenticodeSignature $msi
        if ($sig.Status -ne "Valid" -or $sig.SignerCertificate.Thumbprint -ne $signer.Thumbprint) {
            throw "Handtekening van de installer klopt niet ($($sig.Status)). Installatie gestopt."
        }
        Write-Host "Handtekening klopt: $($sig.SignerCertificate.Subject)"
    }

    Write-Stap "Installeren"
    Get-Process darocloud -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    $log = Join-Path $work "install.log"
    $p = Start-Process msiexec.exe -Wait -PassThru -ArgumentList "/i `"$msi`" /qb! /norestart /l*v `"$log`""
    if ($p.ExitCode -notin 0, 3010) {
        $keep = Join-Path $env:TEMP "darocloud-install.log"
        Copy-Item $log $keep -Force -ErrorAction SilentlyContinue
        throw "Installatie mislukt (code $($p.ExitCode)). Logboek: $keep"
    }

    $exe = Get-ChildItem "$env:ProgramFiles\DaroCloud", "${env:ProgramFiles(x86)}\DaroCloud" -Filter darocloud.exe -ErrorAction SilentlyContinue | Select-Object -First 1
    Write-Host ""
    Write-Host "DaroCloud is geinstalleerd." -ForegroundColor Green
    if ($p.ExitCode -eq 3010) { Write-Host "Start de computer opnieuw op om de installatie af te ronden." -ForegroundColor Yellow }
    elseif ($exe) {
        Write-Host "De app start nu. Klik op 'Inloggen', log in op darocloud.com en kies 'Toestaan'."
        Start-Process -FilePath $exe.FullName
    }
}
finally {
    Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
}
