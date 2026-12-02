# Creates a portable MT4 copy for unattended tests, so the everyday terminal is never touched.
# Copies the install folder, the config, the templates, the MQL4 folder and the M1/time-frame history (not the
# renko files of offline periods 61 to 66), then deploys and compiles this repository into it.
param(
    [Parameter(Mandatory = $true)][string]$Portable,    # scratch folder to create, e.g. <temp>\mt4p
    [Parameter(Mandatory = $true)][string]$DataFolder,  # everyday terminal data folder (File > Open Data Folder)
    [Parameter(Mandatory = $true)][string]$Install,     # terminal install folder (holds terminal.exe)
    [string]$Server = "RoboForex-Prime"                 # history subfolder to copy
)
$ErrorActionPreference = "Stop"
$quiet = @("/NFL", "/NDL", "/NJH", "/NJS", "/NP")
robocopy $Install $Portable /E @quiet | Out-Null
robocopy "$DataFolder\config" "$Portable\config" /E @quiet | Out-Null
robocopy "$DataFolder\templates" "$Portable\templates" /E @quiet | Out-Null
robocopy "$DataFolder\MQL4" "$Portable\MQL4" /E /XD Logs Files @quiet | Out-Null
robocopy "$DataFolder\history\$Server" "$Portable\history\$Server" /XF *61.hst *62.hst *63.hst *64.hst *65.hst *66.hst @quiet | Out-Null
New-Item -ItemType Directory -Force "$Portable\MQL4\Files", "$Portable\MQL4\Presets" | Out-Null
& (Join-Path $PSScriptRoot "..\deploy.ps1") -DataFolder $Portable -MetaEditor "$Portable\metaeditor.exe"
exit $LASTEXITCODE
