param(
    [switch]$SkipZip,
    [switch]$DesktopShortcut
)

$ErrorActionPreference = "Stop"
$ProjectDir = Split-Path -Parent $PSScriptRoot
$GodotExe = "C:\Users\Baibol\Desktop\Godot_v4.8-stable_win64.exe"
$BuildDir = Join-Path $ProjectDir "build\windows"
$OutExe = Join-Path $BuildDir "AISLE_ZERO.exe"
$ReadmePath = Join-Path $BuildDir "README_PLAY.txt"
$ZipPath = Join-Path $ProjectDir "build\AISLE_ZERO_Win64.zip"
$PresetFile = Join-Path $ProjectDir "export_presets.cfg"
$ShortcutScript = Join-Path $PSScriptRoot "create_shortcut.ps1"

if (-not (Test-Path $GodotExe)) {
    Write-Output "GODOT_MISSING: $GodotExe"
    exit 1
}
if (-not (Test-Path $PresetFile)) {
    Write-Output "PRESET_MISSING: $PresetFile"
    exit 1
}

$GodotDir = Split-Path -Parent $GodotExe
$IsSC = (Test-Path (Join-Path $GodotDir "_sc_")) -or (Test-Path (Join-Path $GodotDir "._sc_"))
$TemplateRoot = if ($IsSC) { Join-Path $GodotDir "editor_data\export_templates" } else { Join-Path $env:APPDATA "Godot\export_templates" }

$TemplateFound = $null
if (Test-Path $TemplateRoot) {
    $Match = Get-ChildItem -Path $TemplateRoot -Directory -Filter "4.8*" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($Match) {
        $RelTpl = Join-Path $Match.FullName "windows_release_x86_64.exe"
        if (Test-Path $RelTpl) {
            $TemplateFound = $RelTpl
        }
    }
}

if (-not $TemplateFound) {
    Write-Output "TEMPLATES_MISSING: No Godot 4.8.x windows_release_x86_64.exe template found under $TemplateRoot."
    Write-Output "Install templates via Godot 4.8 Editor -> Editor -> Manage Export Templates -> Download & Install (4.8.stable)."
    Write-Output "Then re-run: powershell -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    Write-Output "STATUS=READY_FOR_TEMPLATES"
    exit 0
}

Write-Output "TEMPLATE_FOUND: $TemplateFound"
if (Test-Path $BuildDir) {
    Remove-Item -Recurse -Force $BuildDir
}
New-Item -ItemType Directory -Force -Path $BuildDir | Out-Null

$p = Start-Process -FilePath $GodotExe -ArgumentList "--headless", "--path", "`"$ProjectDir`"", "--export-release", "`"Windows Desktop`"", "`"build/windows/AISLE_ZERO.exe`"" -Wait -PassThru -NoNewWindow
if ($p.ExitCode -ne 0 -or -not (Test-Path $OutExe)) {
    Write-Output "EXPORT_FAILED: ExitCode=$($p.ExitCode)"
    exit 1
}

if (-not (Test-Path $ReadmePath)) {
    @(
        "AISLE ZERO (v4.1) - Windows 64-bit / Android / iOS Crossplay Edition",
        "Run AISLE_ZERO.exe directly (embedded PCK). Switch RU/EN in Main Menu.",
        "Field Manual (8 pages): Read the Contractor Manual on the wall shelf in SECURITY POST (E) for full lore, tasks, drones, crawlways, co-op, voice chat, mutators, touch controls & rules.",
        "Controls: WASD, Shift, Ctrl/C, E, Left Mouse, F, R, Q, G, Space (Hold Breath), V (Flash Overload), T/Wheel (UV Mode), B (Voice Chat Push-To-Talk), Tab, Esc, Alt+Enter / F11 | Gamepad & Touch supported.",
        "",
        "=== НОВОЕ В v4.1 / NEW IN v4.1 ===",
        "- Full Android (arm64-v8a) & iOS (arm64) mobile support + Windows <-> Android <-> iOS crossplay",
        "- Contextual multitouch UI, floating stick auto-sprint, magnetic aim assist, SafeAreaMargin & Joypad support",
        "- Anti-throttling mobile profile (ETC2/ASTC, render_scale 0.75, shadow_atlas 1024, particles <= 16, 30/60 FPS)",
        "- Android & iOS export presets + tools/build_android.ps1 + .github/workflows/build_release.yml",
        "",
        "=== НОВОЕ В v4.0 / NEW IN v4.0 ===",
        "- 3D Proximity Voice Chat [B] + Live Mic Horror mode (Audio Settings)",
        "- SENTINEL-02 ceiling patrol drones (Shifts 04+; counter with crouch, [V] flash overload, or thrown crate [G])",
        "- 3 Service Crawlways (crouch-only ducts blocking UNIT-00)",
        "- 6 Contract Mutators (+20%..+40% credits) & 12 VECTRA Achievements",
        "- Expanded 8-page Field Manual in RU & EN (zero abbreviations)",
        "",
        "=== КАК ИГРАТЬ ПО СЕТИ (2-4 ИГРОКА) / CO-OP GUIDE (2-4 PLAYERS) ===",
        "1. На одном ПК / Same PC: Хост открывает лобби (UDP 7777), клиент подключается к 127.0.0.1:7777",
        "2. По Wi-Fi / LAN: Хост открывает лобби (UDP 7777), друзья вводят локальный IPv4 хоста",
        "3. Через интернет / Internet: бесплатный туннель playit.gg (UDP 7777) или Radmin VPN",
        "CCTV Наблюдатель / Spectator (после поимки): [A/D] или мышь — камеры, [1-6] CAM-01..06, [Space] Напарники, [F] Пинг UNIT-00 (8 с), [G] Интерком (45 с)"
    ) | Set-Content -Path $ReadmePath -Encoding UTF8
}

$ExeSizeMB = [Math]::Round((Get-Item $OutExe).Length / 1MB, 2)
Write-Output "EXPORT_OK: $OutExe ($ExeSizeMB MB)"

if (-not $SkipZip) {
    if (Test-Path $ZipPath) {
        Remove-Item -Force $ZipPath
    }
    Compress-Archive -Path (Join-Path $BuildDir "*") -DestinationPath $ZipPath -Force
    $ZipSizeMB = [Math]::Round((Get-Item $ZipPath).Length / 1MB, 2)
    Write-Output "ZIP_OK: $ZipPath ($ZipSizeMB MB)"
}

if ($DesktopShortcut) {
    & $ShortcutScript -Desktop
} else {
    & $ShortcutScript
}

Write-Output "STATUS=EXPORTED"
exit 0
