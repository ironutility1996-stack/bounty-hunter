# Bounty Hunter

A PowerShell 7 command-line tool that turns public GitHub issue searches into a local review queue. It finds possible rewards above **US$50**, puts quieter discussions first, and remembers which issues you have already checked.

**[Try the demo](#try-the-demo)** · **[Scan GitHub](#scan-github)** · **[Review a lead](#review-a-lead)** · **[Run tests](#run-tests)**

## Try the demo

You only need Git and PowerShell 7. The demo reads four [fictional issues](sample.json) locally. No token, account, or additional modules are needed.

~~~powershell
git clone https://github.com/ironutility1996-stack/bounty-hunter.git
cd bounty-hunter
pwsh -File ./scan.ps1 -Demo
~~~

On the first run, two issues make the queue. One other issue pays exactly $50 and the fourth already has an assignee.

| Index | Possible reward | Comments | Issue |
| ---: | ---: | ---: | --- |
| 0 | $125 | 1 | Preserve leading zeroes when exporting ZIP codes |
| 1 | $85 | 3 | Fix the timezone in the weekly report |

Try dismissing the second lead, then scan again. Only the first issue remains.

~~~powershell
pwsh -File ./review.ps1 -Demo -Index 1 -Reason "Outside my scope"
pwsh -File ./scan.ps1 -Demo
~~~

## Scan GitHub

~~~powershell
pwsh -File ./scan.ps1
~~~

[The scanner](scan.ps1) runs seven searches against the public GitHub Issues API. It checks up to 100 results per search, merges duplicate URLs, and looks for dollar amounts in titles, labels and reward-related lines. It skips common resale listings, locked issues and already assigned work. Expensify issues can have a reviewer assigned, so the scanner checks for its Help Wanted label instead.

Results are sorted by comment count, then by most recent update. A quiet thread is a useful starting point, but it does not prove a job is available.

## Review a lead

Read the original discussion and contribution rules. Verify the sponsor, payment terms, open assignments, competing pull requests and any rules on AI assistance. Budget time for setup, reproduction, changes and testing.

Use the current zero-based index before refreshing the queue. These examples use the **demo** ledger. Omit -Demo for live decisions.

~~~powershell
pwsh -File ./review.ps1 -Demo -Index 0 -USD 125 -Minutes 90 -Reason "20 min setup, 40 min fix, 30 min tests"
~~~

[The review command](review.ps1) accepts a match only above $50 and from 1 to 119 minutes. You supply the estimate. A repeat review at the same price suppresses the NEW message. The scripts never apply for work, post comments or run code from issues.

## Local data and limits

| File | Purpose |
| --- | --- |
| data/scan.json | Latest scan, errors, reward evidence and pending leads |
| data/reviews.json | Decisions, issue timestamps and last reported amounts |
| demo-data/ | Separate state for the offline example |

Both data folders are ignored by Git. Keep these files private because they may include issue text and personal notes. Run one scan or review at a time. Updated issues return for review.

Search indexing, rate limits and ambiguous currency symbols can cause missed or incorrect results. A failed or incomplete search returns exit code 1. Check the errors field before relying on a partial report. Scheduling and notifications are external to this CLI.

## Run tests

~~~powershell
pwsh -File ./tests.ps1
~~~

[Offline checks](tests.ps1) cover reward formats, strict thresholds, assigned issues, ranking, duplicate alerts and isolation of demo data.
