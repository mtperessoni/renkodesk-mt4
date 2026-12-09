# Copies mql4\ into the terminal's MQL4 folder and compiles the indicator and scripts.
# The repository is the source of truth; never edit the copies inside the terminal folder.
param(
    [Parameter(Mandatory = $true)][string]$DataFolder,   # terminal data folder (File > Open Data Folder)
    [Parameter(Mandatory = $true)][string]$MetaEditor    # full path to metaeditor.exe
)
$ErrorActionPreference = "Stop"
$src = Join-Path $PSScriptRoot "..\mql4"
$dst = Join-Path $DataFolder "MQL4"
Copy-Item -Path (Join-Path $src "*") -Destination $dst -Recurse -Force

$targets = @(
    "Indicators\MeanRenkoBuilder.mq4",
    "Indicators\MeanRenkoBuilderQuiet.mq4",
    "Indicators\VolumeFlow.mq4",
    "Indicators\VolumeZone.mq4",
    "Indicators\TickDelta.mq4",
    "Indicators\CurrencyScanner.mq4",
    "Indicators\TrendMA.mq4",
    "Indicators\TrendHisto.mq4",
    "Indicators\VwapVwma.mq4",
    "Scripts\VolumeDump.mq4",
    "Scripts\TrendDump.mq4",
    "Scripts\MeanRenkoStudy.mq4",
    "Scripts\CurrencyStrengthTest.mq4",
    "Scripts\CurrencyStudy.mq4",
    "Scripts\MeanRenkoEngineTest.mq4",
    "Scripts\MeanRenkoDiag.mq4"
)
$failed = $false
foreach ($t in $targets) {
    $log = Join-Path $env:TEMP ("mr-compile-" + [IO.Path]::GetFileNameWithoutExtension($t) + ".log")
    Start-Process -FilePath $MetaEditor -ArgumentList "/compile:`"$dst\$t`"", "/inc:`"$dst`"", "/log:`"$log`"" -WindowStyle Hidden -Wait
    $result = (Get-Content $log -Encoding Unicode | Where-Object { $_ -match "Result:" }) -join " "
    Write-Output "$t :: $result"
    if ($result -notmatch " 0 errors, 0 warnings") { $failed = $true }
}
if ($failed) { exit 1 }
