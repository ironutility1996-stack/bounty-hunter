#requires -Version 7.0
param(
    [Parameter(Mandatory)][int[]]$Index,
    [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$Reason,
    [int]$Minutes=0,
    [decimal]$USD=0,
    [switch]$Demo, [switch]$Test
)
$ErrorActionPreference='Stop'
if (($Minutes -eq 0 -and $USD -ne 0) -or ($Minutes -ne 0 -and ($Minutes -lt 1 -or $Minutes -ge 120 -or $USD -le 50 -or $Index.Count -ne 1))) {
    throw 'One verified match requires USD > 50 and 1 to 119 minutes.'
}
if ($Test) { return }
$folder = Join-Path $PSScriptRoot $(if ($Demo) { 'demo-data' } else { 'data' })
$scan = Get-Content "$folder/scan.json" -Raw | ConvertFrom-Json
$path = "$folder/reviews.json"
$history = @{}
if (Test-Path $path) { $history = Get-Content $path -Raw | ConvertFrom-Json -AsHashtable }
foreach ($i in $Index) {
    if ($i -lt 0 -or $i -ge $scan.pending.Count) { throw "Invalid index $i" }
    $item = $scan.pending[$i]
    $previous = $history[$item.url].lastAlert
    $now = (Get-Date).ToUniversalTime().ToString('o')
    if ($Minutes -gt 0) {
        if ($previous -and $previous -eq $USD) { "Already reported $($item.url)" }
        else { "NEW $($item.url) USD $USD, $Minutes minutes"; $previous=$USD }
    }
    $history[$item.url] = [ordered]@{
        updated=$item.updated; title=$item.title; reviewed=$now; usd=$USD
        minutes=$Minutes; reason=$Reason; lastAlert=$previous
    }
}
$history | ConvertTo-Json -Depth 6 | Set-Content "$folder/reviews.tmp"
Move-Item "$folder/reviews.tmp" $path -Force
