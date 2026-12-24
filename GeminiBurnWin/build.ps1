$ErrorActionPreference = "Stop"

$ProjectDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Split-Path -Parent $ProjectDir
$WidgetSrc = Join-Path $RepoRoot "gemini-burn-widget"
$DistDir = Join-Path $ProjectDir "dist"
$BuildDir = Join-Path $ProjectDir "build"

Write-Host "Installing dependencies..." -ForegroundColor Cyan
python -m pip install --upgrade pip
python -m pip install -r (Join-Path $ProjectDir "requirements.txt")

Write-Host "Building GeminiBurn.exe (Windows 11 WebView2 + Tray)..." -ForegroundColor Cyan
pyinstaller `
    --noconfirm `
    --clean `
    --onefile `
    --noconsole `
    --name "GeminiBurn" `
    --distpath $DistDir `
    --workpath $BuildDir `
    --specpath $BuildDir `
    --add-data "$WidgetSrc;gemini-burn-widget" `
    --hidden-import "pystray._win32" `
    --hidden-import "webview.platforms.edgechromium" `
    (Join-Path $ProjectDir "app.py")

Write-Host "Build complete: $(Join-Path $DistDir 'GeminiBurn.exe')" -ForegroundColor Green
