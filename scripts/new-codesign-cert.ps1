<#
  Makes the self-signed code-signing certificate for the DaroCloud desktop build.
  Run once on your own PC (normal PowerShell, no admin needed):

      powershell -ExecutionPolicy Bypass -File .\scripts\new-codesign-cert.ps1

  Output in .\codesign-out\ :
    DaroCloud-codesign.cer        public certificate -> commit to certs\ in the repo
    DaroCloud-codesign.pfx        private key + cert (password protected) -> keep offline / password manager
    DaroCloud-codesign.pfx.b64    base64 of the pfx -> GitHub secret CODESIGN_PFX_BASE64
    password.txt                  pfx password -> GitHub secret CODESIGN_PFX_PASSWORD (then delete this file)

  The key is removed from the Windows certificate store afterwards, so it only
  exists in the pfx file and in the GitHub secret.
#>
param(
    [string]$OutDir = (Join-Path (Get-Location) "codesign-out"),
    [int]$Years = 10
)
$ErrorActionPreference = "Stop"

New-Item -ItemType Directory -Force $OutDir | Out-Null
if (Test-Path (Join-Path $OutDir "DaroCloud-codesign.pfx")) {
    throw "There is already a certificate in $OutDir. Move it away first; replacing the certificate means every PC has to trust the new one."
}

$cert = New-SelfSignedCertificate -Type CodeSigningCert `
    -Subject "CN=Aegis ICT (DaroCloud), O=Aegis ICT, L=Bergambacht, C=NL" `
    -FriendlyName "DaroCloud code signing" `
    -KeyAlgorithm RSA -KeyLength 3072 -HashAlgorithm SHA256 `
    -KeyExportPolicy Exportable -KeyUsage DigitalSignature `
    -CertStoreLocation "Cert:\CurrentUser\My" `
    -NotAfter (Get-Date).AddYears($Years)

# 32 random characters from a safe alphabet
$alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789".ToCharArray()
$rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
$bytes = New-Object byte[] 32
$rng.GetBytes($bytes)
$password = -join ($bytes | ForEach-Object { $alphabet[$_ % $alphabet.Length] })
$secure = ConvertTo-SecureString $password -AsPlainText -Force

$pfx = Join-Path $OutDir "DaroCloud-codesign.pfx"
$cer = Join-Path $OutDir "DaroCloud-codesign.cer"
Export-PfxCertificate -Cert $cert -FilePath $pfx -Password $secure | Out-Null
Export-Certificate -Cert $cert -FilePath $cer -Type CERT | Out-Null
[IO.File]::WriteAllText((Join-Path $OutDir "DaroCloud-codesign.pfx.b64"), [Convert]::ToBase64String([IO.File]::ReadAllBytes($pfx)))
[IO.File]::WriteAllText((Join-Path $OutDir "password.txt"), $password)

# Remove the key from the store: it now lives only in the pfx
Remove-Item -Path ("Cert:\CurrentUser\My\" + $cert.Thumbprint) -DeleteKey

Write-Host ""
Write-Host "Certificate made. Thumbprint: $($cert.Thumbprint)" -ForegroundColor Green
Write-Host "Valid until: $($cert.NotAfter.ToString('yyyy-MM-dd'))"
Write-Host ""
Write-Host "Next steps:"
Write-Host "  1. GitHub > darocloud-desktop > Settings > Secrets and variables > Actions > New repository secret:"
Write-Host "       CODESIGN_PFX_BASE64   = contents of $OutDir\DaroCloud-codesign.pfx.b64 (copy it with: Get-Content <file> -Raw | Set-Clipboard)"
Write-Host "       CODESIGN_PFX_PASSWORD = contents of $OutDir\password.txt"
Write-Host "     (or with the GitHub CLI:"
Write-Host "       Get-Content `"$OutDir\DaroCloud-codesign.pfx.b64`" -Raw | gh secret set CODESIGN_PFX_BASE64 -R 24robin-droid/darocloud-desktop"
Write-Host "       Get-Content `"$OutDir\password.txt`" -Raw | gh secret set CODESIGN_PFX_PASSWORD -R 24robin-droid/darocloud-desktop)"
Write-Host "  2. Commit $cer to certs\DaroCloud-codesign.cer in the repo."
Write-Host "  3. Store the .pfx and the password in your password manager, then delete password.txt and the .b64 file."
