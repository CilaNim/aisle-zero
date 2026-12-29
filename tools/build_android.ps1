param(
    [switch]$DebugBuild
)

$ErrorActionPreference = "Stop"
$ProjectDir = Split-Path -Parent $PSScriptRoot
$ScratchDir = Split-Path -Parent $ProjectDir
$PortableRoot = Join-Path $ScratchDir "android_toolchain"
$PortableJdk = Join-Path $PortableRoot "jdk17"
$PortableSdk = Join-Path $PortableRoot "sdk"
$PortableKeystore = Join-Path $PortableRoot "debug.keystore"

$GodotExe = "C:\Users\Baibol\Desktop\Godot_v4.8-stable_win64.exe"
$BuildDir = Join-Path $ProjectDir "build\android"
$OutApk = Join-Path $BuildDir "AISLE_ZERO_arm64.apk"
$TplDir = Join-Path $env:APPDATA "Godot\export_templates\4.8.stable"
$AndroidTpl = Join-Path $TplDir "android_release.apk"

if (-not (Test-Path $GodotExe)) {
    Write-Output "GODOT_MISSING: $GodotExe"
    exit 1
}
if (-not (Test-Path $AndroidTpl)) {
    Write-Output "ANDROID_TEMPLATE_MISSING: $AndroidTpl"
    Write-Output "STATUS=ANDROID_READY_FOR_CI_OR_SDK"
    exit 0
}

# Detect JDK 17 (portable first, then JAVA_HOME/PATH)
$JavaHome = $null
if (Test-Path (Join-Path $PortableJdk "bin\java.exe")) {
    $JavaHome = $PortableJdk
} elseif ($env:JAVA_HOME -and (Test-Path (Join-Path $env:JAVA_HOME "bin\java.exe"))) {
    $JavaHome = $env:JAVA_HOME
} else {
    $JavaCmd = Get-Command java -ErrorAction SilentlyContinue
    if ($JavaCmd) {
        $JavaHome = Split-Path -Parent (Split-Path -Parent $JavaCmd.Source)
    }
}

# Detect Android SDK (portable first, then env vars / LocalAppData)
$SdkPath = $null
if (Test-Path (Join-Path $PortableSdk "platform-tools")) {
    $SdkPath = $PortableSdk
} elseif ($env:ANDROID_HOME -and (Test-Path $env:ANDROID_HOME)) {
    $SdkPath = $env:ANDROID_HOME
} elseif ($env:ANDROID_SDK_ROOT -and (Test-Path $env:ANDROID_SDK_ROOT)) {
    $SdkPath = $env:ANDROID_SDK_ROOT
} elseif (Test-Path (Join-Path $env:LOCALAPPDATA "Android\Sdk")) {
    $SdkPath = Join-Path $env:LOCALAPPDATA "Android\Sdk"
}

if (-not $JavaHome -or -not $SdkPath) {
    Write-Output "ANDROID_SDK_MISSING: JDK17 or Android SDK not found on this machine."
    Write-Output "  JAVA_HOME resolved: $JavaHome"
    Write-Output "  ANDROID_HOME resolved: $SdkPath"
    Write-Output "To build locally: install OpenJDK 17 + Android Studio Command-line Tools (build-tools, platform-tools, android-34) and set ANDROID_HOME."
    Write-Output "Or push a tag v4.1.0 to GitHub to run .github/workflows/build_release.yml automatically."
    Write-Output "STATUS=ANDROID_READY_FOR_CI_OR_SDK"
    exit 0
}

# Set process-local environment only (never modifies Windows registry or system env!)
$env:JAVA_HOME = $JavaHome
$env:ANDROID_HOME = $SdkPath
$env:ANDROID_SDK_ROOT = $SdkPath
$env:PATH = "$JavaHome\bin;$SdkPath\platform-tools;$SdkPath\cmdline-tools\latest\bin;$env:PATH"

$PersistentReleaseKeystore = Join-Path $PortableRoot "aisle_zero_release.keystore"
$PersistentCredsFile = Join-Path $PortableRoot "keystore_creds.json"
if ($env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH -and (Test-Path $env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH)) {
    $KeystorePath = $env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH
    $KeyAlias = if ($env:GODOT_ANDROID_KEYSTORE_RELEASE_USER) { $env:GODOT_ANDROID_KEYSTORE_RELEASE_USER } else { "aislezero" }
    $KeyPass = if ($env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD) { $env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD } else { "android" }
} elseif (Test-Path $PersistentReleaseKeystore) {
    $KeystorePath = $PersistentReleaseKeystore
    $KeyAlias = "aislezero"
    $KeyPass = "android"
    if (Test-Path $PersistentCredsFile) {
        $creds = Get-Content $PersistentCredsFile -Raw | ConvertFrom-Json
        if ($creds.alias) { $KeyAlias = [string]$creds.alias }
        if ($creds.store_password) { $KeyPass = [string]$creds.store_password }
    }
    if ($env:GODOT_ANDROID_KEYSTORE_RELEASE_USER) { $KeyAlias = $env:GODOT_ANDROID_KEYSTORE_RELEASE_USER }
    if ($env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD) { $KeyPass = $env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD }
} else {
    $KeystorePath = if (Test-Path $PortableKeystore) { $PortableKeystore } else { Join-Path $env:USERPROFILE ".android\debug.keystore" }
    $KeyAlias = "androiddebugkey"
    $KeyPass = "android"
    if (-not (Test-Path $KeystorePath)) {
        $KeytoolExe = Join-Path $JavaHome "bin\keytool.exe"
        if (Test-Path $KeytoolExe) {
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $KeystorePath) | Out-Null
            & $KeytoolExe -genkeypair -v -keystore $KeystorePath -storepass android -alias androiddebugkey -keypass android -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US"
        }
    }
}

$env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH = $KeystorePath
$env:GODOT_ANDROID_KEYSTORE_RELEASE_USER = $KeyAlias
$env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = $KeyPass
$env:GODOT_ANDROID_KEYSTORE_DEBUG_PATH = $KeystorePath
$env:GODOT_ANDROID_KEYSTORE_DEBUG_USER = $KeyAlias
$env:GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD = $KeyPass

Write-Output "USING JAVA_HOME=$JavaHome"
Write-Output "USING ANDROID_HOME=$SdkPath"
Write-Output "USING KEYSTORE=$KeystorePath"

if (Test-Path $BuildDir) {
    Remove-Item -Recurse -Force $BuildDir
}
New-Item -ItemType Directory -Force -Path $BuildDir | Out-Null

$ExportFlag = "--export-release"
Write-Output "BUILD_MODE=RELEASE ($ExportFlag)"
$p = Start-Process -FilePath $GodotExe -ArgumentList "--headless", "--path", "`"$ProjectDir`"", $ExportFlag, "`"Android`"", "`"build/android/AISLE_ZERO_arm64.apk`"" -Wait -PassThru -NoNewWindow
if ($p.ExitCode -ne 0 -or -not (Test-Path $OutApk)) {
    Write-Output "ANDROID_EXPORT_FAILED: ExitCode=$($p.ExitCode)"
    exit 1
}

$SizeMB = [Math]::Round((Get-Item $OutApk).Length / 1MB, 2)
Write-Output "ANDROID_EXPORT_OK: $OutApk ($SizeMB MB)"
if ($SizeMB -lt 25.0) {
    Write-Output "ANDROID_WARNING: APK size below 25 MB!"
}

$Apksigner = Get-ChildItem -Path (Join-Path $SdkPath "build-tools") -Recurse -Filter "apksigner.bat" -ErrorAction SilentlyContinue | Select-Object -First 1
if ($Apksigner) {
    Write-Output "--- APKSIGNER VERIFY ---"
    & $Apksigner.FullName verify --print-certs $OutApk
}

Write-Output "Install via USB: adb install -r `"$OutApk`""
Write-Output "STATUS=APK_EXPORTED"
exit 0
