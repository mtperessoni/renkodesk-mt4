# Starts the portable terminal hidden with a config, waits until a file in MQL4\Files contains a
# marker, then stops that terminal by its PID. Prints the PID, the elapsed time and the outcome.
param(
    [Parameter(Mandatory = $true)][string]$Portable,  # folder made by new-portable.ps1
    [Parameter(Mandatory = $true)][string]$Ini,       # config with [Charts] Profile and [StartUp] Script
    [Parameter(Mandatory = $true)][string]$File,      # result file the script writes in MQL4\Files
    [Parameter(Mandatory = $true)][string]$Marker,    # text that means the script finished
    [int]$TimeoutSec = 600
)
$target = Join-Path $Portable "MQL4\Files\$File"
if (Test-Path $target) { Remove-Item $target -Force }
$proc = Start-Process -FilePath "$Portable\terminal.exe" -ArgumentList "/portable", "`"$Ini`"" -WindowStyle Hidden -PassThru
$sw = [Diagnostics.Stopwatch]::StartNew()
$found = $false
while ($sw.Elapsed.TotalSeconds -lt $TimeoutSec -and -not $proc.HasExited) {
    if ((Test-Path $target) -and ((Get-Content $target -Raw -ErrorAction SilentlyContinue) -match [regex]::Escape($Marker))) { $found = $true; break }
    Start-Sleep -Seconds 2
}
# A script that closes the terminal itself can finish between two polls: read the file once more.
if (-not $found -and (Test-Path $target)) { $found = (Get-Content $target -Raw -ErrorAction SilentlyContinue) -match [regex]::Escape($Marker) }
# A script that ends with TerminalClose gets time to close it: only a normal close saves downloaded history.
if ($found) { $proc.WaitForExit(30000) | Out-Null }
if (-not $proc.HasExited) { Stop-Process -Id $proc.Id -Force; $proc.WaitForExit(10000) | Out-Null }
"pid $($proc.Id) elapsed $([int]$sw.Elapsed.TotalSeconds)s marker $found"
if (-not $found) { exit 1 }
