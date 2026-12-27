$ErrorActionPreference='Stop'
. "$PSScriptRoot/scan.ps1" -Test
$issue = @{url='';html_url='https://github.com/example/demo/issues/1';state='open';body='';labels=@();assignees=@()}
foreach ($case in @(
    @('[$50] fix',0),@('[$50.01] fix',50.01),@('USD 85',85),@('100 USD',100),
    @('US$1,250',1250),@('CAD$90',0),@('$200/hr',0),@('up to $200',0),@('60 USDC',0)
)) {
    $issue.title=$case[0]
    if ([decimal](Get-Lead $issue).usd -ne $case[1]) { throw "Failed $case" }
}
$issue.body='Reward is $80'
$issue.title='Fix'
if ((Get-Lead $issue).usd -ne 80) { throw 'Body' }
$issue.assignees=@('alice')
if (Get-Lead $issue) { throw 'Assigned' }
foreach ($case in @(@(50,90,$false),@(51,120,$false),@(51,119,$true))) {
    $ok=$true
    try { & "$PSScriptRoot/review.ps1" -Index 0 -Reason Test -USD $case[0] -Minutes $case[1] -Test }
    catch { $ok=$false }
    if ($ok -ne $case[2]) { throw "Review failed $case" }
}

# Exercise the full review cycle without touching either local ledger.
$fixture = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
New-Item -ItemType Directory -Path $fixture | Out-Null
try {
    foreach ($file in 'scan.ps1','review.ps1','sample.json') {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot $file) -Destination $fixture
    }
    & "$fixture/scan.ps1" -Demo | Out-Null
    $scan = Get-Content "$fixture/demo-data/scan.json" -Raw | ConvertFrom-Json
    if ($scan.pending.Count -ne 2 -or $scan.pending[0].usd -ne 125) { throw 'Demo ranking' }
    $decision = @{Demo=$true; Index=0; Reason='Fixture'; USD=125; Minutes=90}
    if ((& "$fixture/review.ps1" @decision) -notlike 'NEW *') { throw 'First alert' }
    if ((& "$fixture/review.ps1" @decision) -notlike 'Already reported*') { throw 'Duplicate alert' }
    & "$fixture/review.ps1" -Demo -Index 1 -Reason 'Out of scope'
    & "$fixture/scan.ps1" -Demo | Out-Null
    if ((Get-Content "$fixture/demo-data/scan.json" -Raw | ConvertFrom-Json).pending.Count) {
        throw 'Unchanged issues returned'
    }
    if (Test-Path "$fixture/data") { throw 'Demo wrote to live data' }
} finally {
    foreach ($file in 'scan.ps1','review.ps1','sample.json','demo-data/scan.json','demo-data/reviews.json') {
        Remove-Item -LiteralPath (Join-Path $fixture $file) -ErrorAction SilentlyContinue
    }
    foreach ($dir in "$fixture/demo-data",$fixture) {
        if (Test-Path $dir) { [IO.Directory]::Delete($dir) }
    }
}
'All checks passed'
