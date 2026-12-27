param(
    [switch]$Desktop
)

$ErrorActionPreference = "Stop"
$ProjectDir = Split-Path -Parent $PSScriptRoot
$BuildExeCandidate = Join-Path $ProjectDir "build\windows\AISLE_ZERO.exe"
$ExeCandidate = Join-Path $ProjectDir "AISLE_ZERO.exe"
$GodotExe = "C:\Users\Baibol\Desktop\Godot_v4.8-stable_win64.exe"
$IconPath = Join-Path $ProjectDir "assets\branding\aisle_zero.ico"

if (-not (Test-Path $IconPath)) {
    throw "Icon not found at $IconPath"
}

$WshShell = New-Object -ComObject WScript.Shell
$ProjectLnk = Join-Path $ProjectDir "AISLE ZERO.lnk"
$Targets = @($ProjectLnk)
if ($Desktop) {
    $DesktopDir = [Environment]::GetFolderPath("Desktop")
    $Targets += (Join-Path $DesktopDir "AISLE ZERO.lnk")
}

foreach ($LnkPath in $Targets) {
    try {
        $Shortcut = $WshShell.CreateShortcut($LnkPath)
        if (Test-Path $BuildExeCandidate) {
            $Shortcut.TargetPath = $BuildExeCandidate
            $Shortcut.Arguments = ""
            $Shortcut.WorkingDirectory = (Split-Path -Parent $BuildExeCandidate)
        } elseif (Test-Path $ExeCandidate) {
            $Shortcut.TargetPath = $ExeCandidate
            $Shortcut.Arguments = ""
            $Shortcut.WorkingDirectory = $ProjectDir
        } elseif (Test-Path $GodotExe) {
            $Shortcut.TargetPath = $GodotExe
            $Shortcut.Arguments = "--path `"$ProjectDir`""
            $Shortcut.WorkingDirectory = $ProjectDir
        } else {
            throw "Neither AISLE_ZERO.exe nor Godot executable found."
        }
        $Shortcut.IconLocation = "$IconPath,0"
        $Shortcut.Description = "AISLE ZERO — Night Warehouse Horror Simulator"
        $Shortcut.Save()
        Write-Host "SHORTCUT_OK: $LnkPath -> $($Shortcut.TargetPath) (WD: $($Shortcut.WorkingDirectory))"
    } catch {
        if ($LnkPath -eq $ProjectLnk) {
            throw $_
        }
        Write-Warning "SHORTCUT_SKIPPED (restricted): $LnkPath :: $($_.Exception.Message)"
        Write-Host "MANUAL_COPY_CMD: Copy-Item `"$ProjectLnk`" `"$LnkPath`" -Force"
    }
}
