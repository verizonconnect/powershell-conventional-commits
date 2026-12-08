function Get-LastPrefixedReleaseTag {
    <#
    .SYNOPSIS
        The highest released version among the tags that start with a prefix (e.g. 'api/' for api/v1.4.0).
    .DESCRIPTION
        Picks the highest semantic version, not the nearest ancestor, so a branch cut before the latest
        release still starts from it. A tag counts when what follows the prefix is [v]major.minor[.patch];
        pre-release tags (api/v1.4.0-rc1) and anything else are ignored. Returns $null when there is none.
    #>
    [cmdletbinding()]
    param (
        [Parameter(Mandatory)][string] $TagPrefix
    )
    $tags = & git tag --list "$TagPrefix*"
    if ($LASTEXITCODE -ne 0) { throw "git tag --list failed (exit code $LASTEXITCODE)." }

    $best = $null
    foreach ($tag in @($tags)) {
        if (-not $tag -or -not $tag.StartsWith($TagPrefix, [StringComparison]::Ordinal)) { continue }
        $rest = $tag.Substring($TagPrefix.Length)
        if ($rest -notmatch '^v?(?<major>\d+)\.(?<minor>\d+)(\.(?<patch>\d+))?$') { continue }
        $patch = if ($Matches.patch) { [int]$Matches.patch } else { 0 }
        $version = [version]::new([int]$Matches.major, [int]$Matches.minor, $patch)
        if (-not $best -or $version -gt $best.Version) {
            $best = [pscustomobject]@{ Tag = $tag; Version = $version }
        }
    }
    Write-Debug "Get-LastPrefixedReleaseTag; prefix '$TagPrefix': $(if ($best) { $best.Tag } else { 'none' })"
    return $best
}
