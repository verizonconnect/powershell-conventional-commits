function Get-CommitHashesTouchingPath {
    <#
    .SYNOPSIS
        Hashes of the commits in From..To (or all of To's history when From is empty) that change any of the paths.
    #>
    [cmdletbinding()]
    param (
        [string] $From,
        [string] $To = 'HEAD',
        [Parameter(Mandatory)][string[]] $Path
    )
    $range = if ($From) { "$From..$To" } else { $To }
    $hashes = & git log --format=%H $range -- @Path
    if ($LASTEXITCODE -ne 0) { throw "git log failed for $range -- $($Path -join ' ') (exit code $LASTEXITCODE)." }
    return @($hashes | Where-Object { $_ })
}
