# Checks that a real Windows console shows what the phone app tool prints. CI
# steps write to a pipe, which hides the case where a started program gets a
# console of its own. This opens a new console, runs the build there and reads
# the text back from its screen buffer.
#
# Usage: powershell -File tools/bash/console-output-check.ps1 SALAM APP.salam

param(
    [Parameter(Mandatory = $true)][string]$Salam,
    [Parameter(Mandatory = $true)][string]$App,
    [string]$Dump = ''
)

$ErrorActionPreference = 'Stop'

if ($Dump) {
    & $Salam build --platform=android $App -o console-out -- --id app.salam.console --dry-run
    $raw = $Host.UI.RawUI
    $area = New-Object System.Management.Automation.Host.Rectangle 0, 0, ($raw.BufferSize.Width - 1), $raw.CursorPosition.Y
    $cells = $raw.GetBufferContents($area)
    $lines = for ($y = 0; $y -lt $cells.GetLength(0); $y++) {
        $line = ''
        for ($x = 0; $x -lt $cells.GetLength(1); $x++) { $line += $cells[$y, $x].Character }
        $line.TrimEnd()
    }
    Set-Content -Path $Dump -Value $lines -Encoding UTF8
    exit 0
}

$Salam = (Resolve-Path $Salam).Path
$App = (Resolve-Path $App).Path
$file = Join-Path ([IO.Path]::GetTempPath()) "salam-console-$PID.txt"
$list = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" `"$Salam`" `"$App`" -Dump `"$file`""
Start-Process -FilePath powershell.exe -ArgumentList $list -Wait
if (-not (Test-Path $file)) {
    Write-Output 'console-output-check: the console did not start'
    exit 1
}
$text = Get-Content -Path $file -Raw -Encoding UTF8
Remove-Item $file
Write-Output $text
if ($text -notmatch 'id=app\.salam\.console') {
    Write-Output 'console-output-check: the console does not show what the tool printed'
    exit 1
}
Write-Output 'console-output-check: ok'
