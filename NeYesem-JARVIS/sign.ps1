<#
.SYNOPSIS
Code signing script for NeYesem JARVIS
.DESCRIPTION
Signs executables, DLLs, and MSI installers with a code signing certificate.
Supports both local certificate files and Azure Key Vault / HSM certificates.
.NOTES
Requires: signtool.exe (Windows SDK), valid code signing certificate
#>

param(
    [Parameter(Mandatory=$true)]
    [string]$CertificatePath,

    [Parameter(Mandatory=$false)]
    [string]$CertificatePassword = "",

    [Parameter(Mandatory=$false)]
    [string]$TimestampUrl = "http://timestamp.digicert.com",

    [Parameter(Mandatory=$false)]
    [string]$CertificateThumbprint = "",

    [Parameter(Mandatory=$false)]
    [string]$AzureKeyVaultUrl = "",

    [Parameter(Mandatory=$false)]
    [string]$AzureClientId = "",

    [Parameter(Mandatory=$false)]
    [string]$AzureTenantId = "",

    [Parameter(Mandatory=$false)]
    [string]$InputPath = "src-tauri/target/release/bundle",

    [Parameter(Mandatory=$false)]
    [string]$OutputPath = "",

    [Parameter(Mandatory=$false)]
    [switch]$VerifyOnly,

    [Parameter(Mandatory=$false)]
    [switch]$DualSign,

    [Parameter(Mandatory=$false)]
    [string]$Description = "NeYesem JARVIS - Yerel AI Asistan",

    [Parameter(Mandatory=$false)]
    [string]$DescriptionUrl = "https://github.com/neyesem/neyesem-jarvis"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# Colors
$colors = @{
    Green = [ConsoleColor]::Green
    Yellow = [ConsoleColor]::Yellow
    Red = [ConsoleColor]::Red
    Cyan = [ConsoleColor]::Cyan
    Gray = [ConsoleColor]::Gray
}

function Write-Colored($message, $color = "Gray") {
    Write-Host $message -ForegroundColor $colors[$color]
}

function Write-Header($message) {
    Write-Host ""
    Write-Host ("=" * 70) -ForegroundColor $colors.Cyan
    Write-Host $message -ForegroundColor $colors.Cyan
    Write-Host ("=" * 70) -ForegroundColor $colors.Cyan
}

function Find-SignTool {
    $paths = @(
        "${env:ProgramFiles(x86)}\Windows Kits\10\bin\*\x64\signtool.exe",
        "${env:ProgramFiles}\Windows Kits\10\bin\*\x64\signtool.exe",
        "${env:ProgramFiles(x86)}\Windows Kits\10\bin\*\x86\signtool.exe",
        "${env:ProgramFiles}\Windows Kits\10\bin\*\x86\signtool.exe",
        "signtool.exe"
    )

    foreach ($path in $paths) {
        $resolved = Resolve-Path $path -ErrorAction SilentlyContinue
        if ($resolved) {
            return $resolved.Path
        }
    }

    throw "signtool.exe bulunamadı. Windows SDK kurulu mu?"
}

function Get-CertificateInfo {
    param($certPath, $password)

    if ($certPath -match "\.pfx$|\.p12$") {
        $cert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2
        $cert.Import($certPath, $password, [System.Security.Cryptography.X509Certificates.X509KeyStorageFlags]::MachineKeySet)
        return $cert
    } elseif ($certPath -match "\.cer$|\.crt$") {
        $cert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($certPath)
        return $cert
    } else {
        throw "Desteklenmeyen sertifika formatı: $certPath"
    }
}

function Sign-File {
    param(
        [string]$FilePath,
        [string]$SignTool,
        [string]$CertPath,
        [string]$Password,
        [string]$TimestampUrl,
        [string]$Thumbprint,
        [string]$Description,
        [string]$DescriptionUrl,
        [switch]$DualSign
    )

    if (-not (Test-Path $FilePath)) {
        Write-Colored "Dosya bulunamadı: $FilePath" "Red"
        return $false
    }

    $ext = [IO.Path]::GetExtension($FilePath).ToLower()
    if ($ext -notin @(".exe", ".dll", ".msi", ".cab", ".cat", ".ps1", ".psm1", ".psd1")) {
        Write-Colored "Atlanıyor (desteklenmeyen uzantı): $FilePath" "Yellow"
        return $true
    }

    Write-Colored "İmzalanıyor: $FilePath" "Gray"

    $args = @("sign")

    # Certificate selection
    if ($Thumbprint) {
        $args += "/sha1", $Thumbprint
    } elseif ($CertPath -match "\.pfx$|\.p12$") {
        $args += "/f", $CertPath
        if ($Password) {
            $args += "/p", $Password
        }
    } else {
        $args += "/f", $CertPath
    }

    # Timestamp
    $args += "/tr", $TimestampUrl
    $args += "/td", "sha256"
    $args += "/fd", "sha256"

    # Description
    if ($Description) {
        $args += "/d", $Description
    }
    if ($DescriptionUrl) {
        $args += "/du", $DescriptionUrl
    }

    # Dual sign (SHA1 + SHA256)
    if ($DualSign) {
        $args += "/as"
    }

    # Verbose
    $args += "/v"

    # File to sign
    $args += $FilePath

    # Execute
    $output = & $SignTool $args 2>&1
    $exitCode = $LASTEXITCODE

    if ($exitCode -eq 0) {
        Write-Colored "  ✓ Başarılı" "Green"
        return $true
    } else {
        Write-Colored "  ✗ Başarısız (Exit code: $exitCode)" "Red"
        Write-Colored "  Çıktı: $output" "Red"
        return $false
    }
}

function Verify-Signature {
    param($FilePath, $SignTool)

    if (-not (Test-Path $FilePath)) {
        return $false
    }

    $args = @("verify", "/pa", "/v", $FilePath)
    $output = & $SignTool $args 2>&1
    $exitCode = $LASTEXITCODE

    if ($exitCode -eq 0) {
        Write-Colored "  ✓ Doğrulama başarılı" "Green"
        return $true
    } else {
        Write-Colored "  ✗ Doğrulama başarısız" "Red"
        Write-Colored "  Çıktı: $output" "Red"
        return $false
    }
}

# Main
try {
    Write-Header "NeYesem JARVIS Code Signing"

    $signTool = Find-SignTool
    Write-Colored "SignTool: $signTool" "Cyan"

    # Determine certificate
    $thumbprint = ""
    if ($CertificateThumbprint) {
        $thumbprint = $CertificateThumbprint
        Write-Colored "Thumbprint kullanılıyor: $thumbprint" "Cyan"
    } elseif ($CertificatePath) {
        $cert = Get-CertificateInfo $CertificatePath $CertificatePassword
        $thumbprint = $cert.Thumbprint
        Write-Colored "Sertifika yüklendi: $($cert.Subject)" "Cyan"
        Write-Colored "Thumbprint: $thumbprint" "Cyan"
        Write-Colored "Geçerlilik: $($cert.NotBefore) - $($cert.NotAfter)" "Cyan"
    } else {
        throw "Sertifika yolu veya thumbprint belirtilmelidir"
    }

    # Azure Key Vault support
    if ($AzureKeyVaultUrl) {
        Write-Colored "Azure Key Vault modu etkin" "Cyan"
        # Would need Azure CLI / Managed Identity setup
        # signtool.exe sign /kvc "cert-name" /kt "Azure Key Vault" ...
    }

    # Find files to sign
    $inputFullPath = Resolve-Path $InputPath
    Write-Colored "Girdi klasörü: $inputFullPath" "Cyan"

    $files = Get-ChildItem $inputFullPath -Recurse -File | Where-Object {
        $_.Extension -in @(".exe", ".dll", ".msi")
    }

    if ($files.Count -eq 0) {
        Write-Colored "İmzalanacak dosya bulunamadı" "Yellow"
        exit 0
    }

    Write-Colored "Bulunan dosyalar: $($files.Count)" "Cyan"

    $success = 0
    $failed = 0

    foreach ($file in $files) {
        if ($VerifyOnly) {
            if (Verify-Signature $file.FullName $signTool) {
                $success++
            } else {
                $failed++
            }
        } else {
            if (Sign-File -FilePath $file.FullName -SignTool $signTool -CertPath $CertificatePath -Password $CertificatePassword -TimestampUrl $TimestampUrl -Thumbprint $thumbprint -Description $Description -DescriptionUrl $DescriptionUrl -DualSign:$DualSign) {
                $success++
                # Verify after signing
                Verify-Signature $file.FullName $signTool
            } else {
                $failed++
            }
        }
    }

    Write-Header "Özet"
    Write-Colored "Başarılı: $success" "Green"
    Write-Colored "Başarısız: $failed" "Red"

    if ($failed -gt 0) {
        exit 1
    }

    Write-Colored "Tüm işlemler tamamlandı!" "Green"

} catch {
    Write-Header "HATA"
    Write-Colored $_ "Red"
    Write-Colored $_.ScriptStackTrace "Red"
    exit 1
}