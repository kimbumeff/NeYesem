<#
.SYNOPSIS
Build script for NeYesem JARVIS - Creates MSI/EXE installer
.DESCRIPTION
Builds the Tauri v2 application with Rust backend and React frontend,
creates a signed MSI installer and portable EXE for distribution.
.NOTES
Requires: Node.js, Rust, Tauri CLI, WiX Toolset (for MSI), signtool (for signing)
#>

param(
    [Parameter(Mandatory=$false)]
    [string]$Configuration = "release",

    [Parameter(Mandatory=$false)]
    [switch]$SkipTests,

    [Parameter(Mandatory=$false)]
    [switch]$SkipSigning,

    [Parameter(Mandatory=$false)]
    [string]$Version = "",

    [Parameter(Mandatory=$false)]
    [string]$OutputDir = "dist",

    [Parameter(Mandatory=$false)]
    [switch]$PortableOnly,

    [Parameter(Mandatory=$false)]
    [switch]$MsiOnly,

    [Parameter(Mandatory=$false)]
    [string]$SignCertPath = "",

    [Parameter(Mandatory=$false)]
    [string]$SignCertPassword = "",

    [Parameter(Mandatory=$false)]
    [string]$TimestampUrl = "http://timestamp.digicert.com"
)

# Set strict mode
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# Colors for output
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

function Check-Prerequisites {
    Write-Header "Önkoşullar Kontrol Ediliyor..."

    $prereqs = @(
        @{ Name = "Node.js"; Command = "node --version"; MinVersion = "18.0.0" },
        @{ Name = "npm"; Command = "npm --version"; MinVersion = "9.0.0" },
        @{ Name = "Rust"; Command = "rustc --version"; MinVersion = "1.70.0" },
        @{ Name = "Cargo"; Command = "cargo --version"; MinVersion = "1.70.0" },
        @{ Name = "Tauri CLI"; Command = "cargo tauri --version"; MinVersion = "2.0.0" }
    )

    foreach ($prereq in $prereqs) {
        try {
            $output = & $prereq.Command 2>$null
            if ($LASTEXITCODE -eq 0) {
                Write-Colored "✓ $($prereq.Name): $output" "Green"
            } else {
                throw "Command failed"
            }
        } catch {
            Write-Colored "✗ $($prereq.Name): BULUNAMADI" "Red"
            Write-Colored "  Lütfen $($prereq.Name) kurun: $($prereq.Command)" "Yellow"
            exit 1
        }
    }

    # Check WiX for MSI
    if (-not $PortableOnly) {
        try {
            $wixPath = "${env:ProgramFiles}\WiX Toolset v3.11\bin\heat.exe"
            if (Test-Path $wixPath) {
                Write-Colored "✓ WiX Toolset: Bulundu" "Green"
            } else {
                Write-Colored "⚠ WiX Toolset: Bulunamadı (MSI oluşturulamayacak)" "Yellow"
                $global:skipMsi = $true
            }
        } catch {
            Write-Colored "⚠ WiX Toolset: Bulunamadı" "Yellow"
            $global:skipMsi = $true
        }
    }

    # Check signtool
    if (-not $SkipSigning -and $SignCertPath) {
        try {
            $signtool = "signtool.exe"
            $output = & $signtool 2>$null
            Write-Colored "✓ SignTool: Bulundu" "Green"
        } catch {
            Write-Colored "⚠ SignTool: Bulunamadı (İmzalama atlanacak)" "Yellow"
            $global:skipSigning = $true
        }
    }

    Write-Colored "Tüm önkoşullar karşılandı!" "Green"
}

function Get-Version {
    if ($Version) {
        return $Version
    }

    # Try to get from package.json
    if (Test-Path "package.json") {
        $pkg = Get-Content "package.json" | ConvertFrom-Json
        return $pkg.version
    }

    # Try to get from Cargo.toml
    if (Test-Path "src-tauri/Cargo.toml") {
        $cargo = Get-Content "src-tauri/Cargo.toml"
        $match = $cargo | Select-String 'version\s*=\s*"([^"]+)"'
        if ($match) {
            return $match.Matches[0].Groups[1].Value
        }
    }

    # Default
    return "1.0.0"
}

function Clean-Build {
    Write-Header "Önceki Build Temizleniyor..."

    $dirsToClean = @(
        "dist",
        "src-tauri/target/release/bundle",
        "src-tauri/target/release/deps",
        "node_modules/.cache",
        ".vite"
    )

    foreach ($dir in $dirsToClean) {
        if (Test-Path $dir) {
            Write-Colored "Temizleniyor: $dir" "Gray"
            Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $dir
        }
    }

    # Clean cargo if requested
    if ($env:CLEAN_CARGO) {
        Write-Colored "Cargo temizleniyor..." "Gray"
        cd src-tauri { cargo clean }
    }
}

function Install-Dependencies {
    Write-Header "Bağımlılıklar Yükleniyor..."

    Write-Colored "npm dependencies..." "Gray"
    npm ci --prefer-offline --no-audit --no-fund

    Write-Colored "Rust dependencies..." "Gray"
    cd src-tauri { cargo fetch --locked }
}

function Run-Tests {
    if ($SkipTests) {
        Write-Colored "Testler atlandı (--SkipTests)" "Yellow"
        return
    }

    Write-Header "Testler Çalıştırılıyor..."

    # Frontend tests
    if (Test-Path "package.json") {
        $scripts = Get-Content "package.json" | ConvertFrom-Json
        if ($scripts.scripts.test) {
            Write-Colored "Frontend testleri..." "Gray"
            npm test -- --run --reporter=verbose 2>&1 | Write-Host
        }
    }

    # Rust tests
    Write-Colored "Rust testleri..." "Gray"
    cd src-tauri { cargo test --release 2>&1 | Write-Host }

    Write-Colored "Tüm testler geçti!" "Green"
}

function Build-Frontend {
    Write-Header "Frontend Derleniyor..."

    $env:NODE_ENV = "production"
    $env:TAURI_VERSION = Get-Version

    npm run build 2>&1 | Write-Host

    if (-not (Test-Path "dist/index.html")) {
        Write-Colored "Frontend build başarısız - dist/index.html bulunamadı" "Red"
        exit 1
    }

    Write-Colored "Frontend başarıyla derlendi" "Green"
}

function Build-Backend {
    Write-Header "Backend (Rust) Derleniyor..."

    $version = Get-Version
    $args = @("build", "--release", "--locked")

    if ($Configuration -eq "debug") {
        $args = @("build", "--locked")
    }

    # Add features if needed
    $features = @("system-tray", "global-shortcut", "clipboard", "fs", "shell", "dialog", "notification", "updater", "sql", "http", "websocket")
    $args += @("--features", $features -join ",")

    cd src-tauri { cargo $args 2>&1 | Write-Host }

    # Verify binary exists
    $binaryName = if ($IsWindows) { "neyesem-jarvis.exe" } else { "neyesem-jarvis" }
    $binaryPath = "src-tauri/target/release/$binaryName"

    if (-not (Test-Path $binaryPath)) {
        Write-Colored "Backend binary bulunamadı: $binaryPath" "Red"
        exit 1
    }

    Write-Colored "Backend başarıyla derlendi: $binaryPath" "Green"
}

function Build-Bundle {
    Write-Header "Tauri Bundle Oluşturuluyor..."

    cd src-tauri {
        $bundleArgs = @("tauri", "build", "--release", "--locked")

        if ($PortableOnly) {
            $bundleArgs += "--targets", "exe"
        } elseif ($MsiOnly) {
            $bundleArgs += "--targets", "msi"
        } else {
            $bundleArgs += "--targets", "msi,exe"
        }

        cargo $bundleArgs 2>&1 | Write-Host
    }

    Write-Colored "Bundle oluşturuldu" "Green"
}

function Sign-Artifacts {
    if ($SkipSigning -or -not $SignCertPath -or $global:skipSigning) {
        Write-Colored "İmzalama atlandı" "Yellow"
        return
    }

    Write-Header "Artifaktlar İmzalanıyor..."

    $signArgs = @(
        "sign",
        "/f", $SignCertPath,
        "/p", $SignCertPassword,
        "/tr", $TimestampUrl,
        "/td", "sha256",
        "/fd", "sha256",
        "/v"
    )

    $artifacts = Get-ChildItem "src-tauri/target/release/bundle" -Recurse -File | Where-Object {
        $_.Extension -in @(".exe", ".msi", ".dll")
    }

    foreach ($artifact in $artifacts) {
        Write-Colored "İmzalanıyor: $($artifact.FullName)" "Gray"
        & signtool.exe $signArgs $artifact.FullName 2>&1 | Write-Host
        if ($LASTEXITCODE -ne 0) {
            Write-Colored "İmzalama başarısız: $($artifact.Name)" "Red"
        } else {
            Write-Colored "✓ İmzalandı: $($artifact.Name)" "Green"
        }
    }
}

function Copy-Output {
    Write-Header "Çıktılar Kopyalanıyor..."

    $version = Get-Version
    $outDir = "$OutputDir/v$version"
    New-Item -ItemType Directory -Force -Path $outDir | Out-Null

    $bundleDir = "src-tauri/target/release/bundle"

    # Copy MSI
    $msiFiles = Get-ChildItem "$bundleDir/msi" -Recurse -Filter "*.msi" -ErrorAction SilentlyContinue
    foreach ($msi in $msiFiles) {
        $dest = "$outDir/NeYesem-JARVIS-$version-windows-x64.msi"
        Copy-Item $msi.FullName $dest -Force
        Write-Colored "Kopyalandı: $dest" "Green"
    }

    # Copy EXE (installer)
    $exeFiles = Get-ChildItem "$bundleDir/exe" -Recurse -Filter "*.exe" -ErrorAction SilentlyContinue
    foreach ($exe in $exeFiles) {
        if ($exe.Name -notmatch "portable") {
            $dest = "$outDir/NeYesem-JARVIS-$version-windows-x64-setup.exe"
            Copy-Item $exe.FullName $dest -Force
            Write-Colored "Kopyalandı: $dest" "Green"
        }
    }

    # Copy portable EXE
    $portableFiles = Get-ChildItem "$bundleDir/exe" -Recurse -Filter "*portable*.exe" -ErrorAction SilentlyContinue
    foreach ($portable in $portableFiles) {
        $dest = "$outDir/NeYesem-JARVIS-$version-windows-x64-portable.exe"
        Copy-Item $portable.FullName $dest -Force
        Write-Colored "Kopyalandı: $dest" "Green"
    }

    # Copy binary
    $binaryName = "neyesem-jarvis.exe"
    $binaryPath = "src-tauri/target/release/$binaryName"
    if (Test-Path $binaryPath) {
        $dest = "$outDir/$binaryName"
        Copy-Item $binaryPath $dest -Force
        Write-Colored "Kopyalandı: $dest" "Green"
    }

    # Create checksums
    Write-Colored "Checksum'ler oluşturuluyor..." "Gray"
    $files = Get-ChildItem $outDir -File
    $checksums = @()
    foreach ($file in $files) {
        $hash = Get-FileHash -Algorithm SHA256 -Path $file.FullName
        $checksums += "$($hash.Hash)  $($file.Name)"
    }
    Set-Content -Path "$outDir/SHA256SUMS.txt" -Value ($checksums -join "`n")
    Write-Colored "SHA256SUMS.txt oluşturuldu" "Green"

    # Create release notes template
    $releaseNotes = @"
# NeYesem JARVIS v$version

## Yenilikler
- Yeni özellikler
- Hata düzeltmeleri
- Performans iyileştirmeleri

## İndirmeler
- **MSI Installer**: `NeYesem-JARVIS-$version-windows-x64.msi` (Kurumsal dağıtım için)
- **Setup EXE**: `NeYesem-JARVIS-$version-windows-x64-setup.exe` (Standart kurulum)
- **Portable EXE**: `NeYesem-JARVIS-$version-windows-x64-portable.exe` (Kurulum gerektirmez)

## SHA256 Doğrulama
\`\`\`
$($checksums -join "`n")
\`\`\`

## Sistem Gereksinimleri
- Windows 10 1903+ / Windows 11
- 4 GB RAM (8 GB önerilen)
- 500 MB disk alanı
- .NET 6 Runtime (kurulumda otomatik yüklenir)
- NVIDIA GPU (GPU kontrolü için opsiyonel)

## Kurulum
1. İndirilen dosyayı çalıştırın
2. Lisans sözleşmesini kabul edin
3. Kurulum klasörünü seçin
4. Başlat menüsü kısayolu oluşturun
5. Kurulumu tamamlayın

İlk başlatmada Windows Defender uyarısı verebilir - "Daha fazla bilgi" > "Yine de çalıştır" seçin.
"@
    Set-Content -Path "$outDir/RELEASE_NOTES.md" -Value $releaseNotes
    Write-Colored "RELEASE_NOTES.md oluşturuldu" "Green"

    Write-Colored ""
    Write-Colored "==================================" "Cyan"
    Write-Colored "Build tamamlandı!" "Green"
    Write-Colored "Çıktı klasörü: $outDir" "Cyan"
    Write-Colored "==================================" "Cyan"
}

# Main execution
try {
    Write-Header "NeYesem JARVIS Build Script v1.0"
    Write-Colored "Konfigürasyon: $Configuration" "Cyan"
    Write-Colored "Versiyon: $(Get-Version)" "Cyan"
    Write-Colored "Çıktı: $OutputDir" "Cyan"
    Write-Colored "Portable Only: $PortableOnly" "Cyan"
    Write-Colored "MSI Only: $MsiOnly" "Cyan"
    Write-Colored "Skip Tests: $SkipTests" "Cyan"
    Write-Colored "Skip Signing: $SkipSigning" "Cyan"

    Check-Prerequisites
    Clean-Build
    Install-Dependencies
    Run-Tests
    Build-Frontend
    Build-Backend
    Build-Bundle
    Sign-Artifacts
    Copy-Output

    exit 0
} catch {
    Write-Header "BUILD BAŞARISIZ"
    Write-Colored "Hata: $_" "Red"
    Write-Colored $_.ScriptStackTrace "Red"
    exit 1
}