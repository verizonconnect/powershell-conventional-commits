function Get-Version {
    [cmdletbinding()]
    param (
        [string] $CommitAnchor = 'HEAD',
        [PSCustomObject] $Convention,
        [string] $TagPrefix = '',
        [string[]] $Scope = @(),
        [string[]] $Path = @()
    )
    [version] $version = New-Object Version -ArgumentList 0, 0, 1
    $changes = @{
        "Breaking" = 0
        "Feature"  = 0
        "Patches"  = 0
    }
    $filtered = ($Scope.Count -gt 0) -or ($Path.Count -gt 0)

    if ($TagPrefix) {
        # Component mode: the highest release tag with this prefix; none yet = start from 0.0.0 over all history.
        Write-Host "Fetching the latest release tag with prefix ""$TagPrefix"""
        $last = Get-LastPrefixedReleaseTag -TagPrefix $TagPrefix
        $lastReleaseTag = if ($last) { $last.Tag } else { '' }
        $version = if ($last) { $last.Version } else { New-Object Version -ArgumentList 0, 0, 0 }
        Write-Host "Tag returned: $(if ($lastReleaseTag) { $lastReleaseTag } else { '(none, starting from 0.0.0)' })"
    }
    else {
        Write-Host "Fetching the lastest release tag"
        $lastReleaseTag = Get-LastReleaseTag -CommitAnchor $commitAnchor
        Write-Host "Tag returned: $lastReleaseTag"
        if (-not $lastReleaseTag) { return $version }
        $lastVersionMatch = $lastReleaseTag -match '(?<major>\d+)\.(?<minor>\d+)(\.(?<patch>\d+))?'
        if (-not $lastVersionMatch) {
            throw "Couldn't find the semantic version from the last release tag $lastReleaseTag"
        }
        $version = New-Object Version -ArgumentList $Matches.major, $Matches.minor, $Matches.patch
    }

    $commitLogs = @(Get-CommitLogs -From $lastReleaseTag -To $CommitAnchor)
    Write-Host "Getting commit information, $($commitLogs.count) commits found between tag ""$lastReleaseTag"" and ""$CommitAnchor""."

    $pathCommits = @{}
    if ($Path.Count -gt 0) {
        foreach ($hash in @(Get-CommitHashesTouchingPath -From $lastReleaseTag -To $CommitAnchor -Path $Path)) {
            $pathCommits[$hash] = $true
        }
    }

    foreach ($commitLog in $commitLogs) {
        $log = Parse-CommitLog -CommitLog $commitLog -Convention $Convention
        if ($filtered) {
            $byScope = ($Scope.Count -gt 0) -and ($Scope -contains $log.ConventionalSubject.Scope)
            $byPath = $pathCommits.ContainsKey($commitLog.Hash)
            if (-not ($byScope -or $byPath)) {
                Write-Debug "Skipping $($commitLog.Hash): scope '$($log.ConventionalSubject.Scope)' not in [$($Scope -join ', ')] and no change under [$($Path -join ', ')]."
                continue
            }
        }
        Write-Host $log
        $changes = Get-CommitChanges -CommitLog $log -Changes $changes -Convention $Convention
    }
    Write-Host "Changes detected:"
    Write-Host $($changes | Out-String)
    $version = Get-VersionBump -CurrentVersion $version -Changes $changes
    Write-Host "New version: $version"
    return $version
}
