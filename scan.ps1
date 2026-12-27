#requires -Version 7.0
param([switch]$Test, [switch]$Demo)
$ErrorActionPreference = 'Stop'

function Find-Reward([string]$line) {
    if ($line -match 'USDT|USDC|\b(?:CAD|AUD|NZD|HKD|SGD)\b|\$[\d,.]+\s*[-–]\s*\$?\d|per hour|/hr|/hour|up to|prize pool|per month|/mo\b') { return }
    $amount = '(?:\d{1,3}(?:,\d{3})+|\d+)(?:\.\d{1,2})?'
    $pattern = '(?<![\w$])(?:USD? *)?\$ *(' + $amount + ')(?!\w|,\d|\.\d)|\bUSD +(' + $amount + ')(?!\w|,\d|\.\d)|(?<![\w.,])(' + $amount + ') +USD\b'
    if ($line -match $pattern) {
        return [decimal](("$($Matches[1])$($Matches[2])$($Matches[3])") -replace ',','')
    }
}

function Get-Lead($issue) {
    $labels = @($issue.labels | ForEach-Object { $_.name })
    $url = $issue.html_url
    if ($url -notmatch '^https://github\.com/[\w.-]+/[\w.-]+/issues/\d+$' -or
        $issue.state -ne 'open' -or $issue.locked -or $issue.pull_request -or
        ($issue.assignees.Count -and $url -notlike 'https://github.com/Expensify/App/*') -or
        ($url -like 'https://github.com/Expensify/App/*' -and 'Help Wanted' -notin $labels) -or
        ($labels -join ' ') -match '\b(rewarded|paid out|claimed|assigned|in progress|on hold|expired)\b' -or
        $issue.title -match 'bounty (proposal|alert|radar|scout)|\[radar\]|security bounty|exploit|penetration test|\w+/[\w.-]+#\d+|\bproposal$' -or
        $issue.body -match '\b(no AI[- ]generated|no AI assistance|AI assistance (is )?prohibited|no longer available)\b') { return }
    $lines = @($issue.title) + $labels + @($issue.body -split '\r?\n' | Where-Object { $_ -match 'bounty|reward|payout|budget|compensation|payment' })
    foreach ($line in $lines) {
        $usd = Find-Reward $line
        if ($null -ne $usd) { break }
    }
    if ($usd -le 50) { return }
    $line = $line -replace '\s+',' '
    [pscustomobject]@{
        url=$url; title=$issue.title; usd=$usd; evidence=$line.Substring(0,[Math]::Min(250,$line.Length))
        updated=$issue.updated_at; comments=$issue.comments; labels=$labels
        summary=([string]$issue.body).Substring(0,[Math]::Min(1200,([string]$issue.body).Length)) -replace '[\w.+-]+@[\w.-]+','[email]'
    }
}

if ($Test) { return }
$folder = if ($Demo) { 'demo-data' } else { 'data' }
Push-Location -LiteralPath $PSScriptRoot
try {
    New-Item -ItemType Directory -Force $folder | Out-Null
    $skip = '-repo:Bx1-dev/bounty-board -repo:zhangjiayang6835-cyber/bounty-plaza -repo:relayhop/sn-monetization-runtime'
    $queries = @(
        'repo:Expensify/App label:External label:"Help Wanted"'
        'no:assignee label:"💎 Bounty"'
        "no:assignee label:bounty $skip"
        "no:assignee bounty in:title $skip"
        'no:assignee bounty in:body label:"help wanted"'
        'no:assignee label:"paid"'
        "no:assignee bounty in:title created:>=$((Get-Date).AddDays(-1).ToString('yyyy-MM-dd')) $skip"
    )
    $seen = @{}
    $failed = @()
    if ($Demo) {
        $items = Get-Content "$PSScriptRoot/sample.json" -Raw | ConvertFrom-Json
        foreach ($issue in $items) { $seen[$issue.html_url] = $issue }
        'Offline demo | Fictional issues'
    } else {
        foreach ($filter in $queries) {
            $q = [uri]::EscapeDataString("is:issue is:open archived:false $filter")
            try {
                $sort = if ($filter -match 'created:') { 'created' } else { 'updated' }
                $result = Invoke-RestMethod "https://api.github.com/search/issues?q=$q&sort=$sort&order=desc&per_page=100" -TimeoutSec 35 -Headers @{'User-Agent'='Bounty-Hunter-CLI'}
                if ($result.incomplete_results) { $failed += "Incomplete results for $filter" }
                foreach ($issue in $result.items) { $seen[$issue.html_url] = $issue }
            } catch { $failed += "$filter - $($_.Exception.Message)" }
        }
    }

    $leads = @(foreach ($issue in $seen.Values) { Get-Lead $issue })
    $history = @{}
    if (Test-Path "$folder/reviews.json") { $history = Get-Content $folder/reviews.json -Raw | ConvertFrom-Json -AsHashtable }
    $pending = @($leads | Where-Object { "$($_.updated)" -ne "$($history[$_.url].updated)" } | Sort-Object comments, @{Expression='updated';Descending=$true}, url)
    $report = [ordered]@{scanned=(Get-Date).ToUniversalTime().ToString('o'); issues=$seen.Count; errors=$failed; candidates=$leads.Count; pending=$pending}
    $report | ConvertTo-Json -Depth 7 | Set-Content $folder/scan.tmp
    Move-Item $folder/scan.tmp $folder/scan.json -Force
    "Checked $($seen.Count) unique issues. $($leads.Count) possible rewards above USD 50. $($pending.Count) need review."
    for ($i = 0; $i -lt $pending.Count; $i++) {
        $item = $pending[$i]
        $title = $item.title -replace '[\p{Cc}\p{Cf}]',' '
        "[$i] USD $($item.usd) | comments: $($item.comments) | $title"
        "    $($item.url)"
    }
    if ($failed.Count) { Write-Warning ($failed -join " / "); exit 1 }
} finally { Pop-Location }
