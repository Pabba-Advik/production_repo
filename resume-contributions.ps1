param(
    [datetime]$StartDate = '2026-06-20',
    [datetime]$EndDate = (Get-Date),
    [int]$CommitsPerDay = 12,
    [int]$StartMinute = 0,
    [string]$TimeZoneOffset = '+05:30'
)

$ErrorActionPreference = 'Stop'

function Add-ContributionLine {
    param(
        [string]$Path,
        [string]$Line
    )

    for ($attempt = 1; $attempt -le 30; $attempt++) {
        try {
            Add-Content -LiteralPath $Path -Value "`n$Line" -ErrorAction Stop
            return
        }
        catch [System.IO.IOException] {
            if ($attempt -eq 30) { throw }
            Start-Sleep -Milliseconds 250
        }
    }
}

if ($CommitsPerDay -lt 1) {
    throw 'CommitsPerDay must be at least 1.'
}

if ($StartMinute -lt 0 -or $StartMinute + $CommitsPerDay -gt 60) {
    throw 'StartMinute plus CommitsPerDay must fit within one hour.'
}

if ($EndDate.Date -lt $StartDate.Date) {
    throw 'EndDate must not be earlier than StartDate.'
}

$readmePath = Join-Path $PSScriptRoot 'README.md'
if (-not (Test-Path -LiteralPath $readmePath)) {
    throw "README.md was not found in $PSScriptRoot."
}

$date = $StartDate.Date
while ($date -le $EndDate.Date) {
    for ($commitNumber = 0; $commitNumber -lt $CommitsPerDay; $commitNumber++) {
        $timestamp = $date.AddHours(20).AddMinutes($StartMinute + $commitNumber)
        $message = 'Contribution: {0:yyyy-MM-dd HH:mm}' -f $timestamp
        Add-ContributionLine -Path $readmePath -Line $message

        $gitTimestamp = '{0:yyyy-MM-ddTHH:mm:ss}{1}' -f $timestamp, $TimeZoneOffset
        $previousAuthorDate = $env:GIT_AUTHOR_DATE
        $previousCommitterDate = $env:GIT_COMMITTER_DATE
        try {
            $env:GIT_AUTHOR_DATE = $gitTimestamp
            $env:GIT_COMMITTER_DATE = $gitTimestamp
            git -c core.autocrlf=false add -- README.md resume-contributions.ps1
            if ($LASTEXITCODE -ne 0) { throw 'git add failed.' }
            git commit -m $message
            if ($LASTEXITCODE -ne 0) { throw "git commit failed for $message." }
        }
        finally {
            $env:GIT_AUTHOR_DATE = $previousAuthorDate
            $env:GIT_COMMITTER_DATE = $previousCommitterDate
        }
    }
    $date = $date.AddDays(1)
}

Write-Host "Created contributions from $($StartDate.ToString('yyyy-MM-dd')) through $($EndDate.ToString('yyyy-MM-dd'))."
