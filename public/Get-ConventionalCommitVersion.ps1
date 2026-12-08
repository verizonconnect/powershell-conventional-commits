function Get-ConventionalCommitVersion {
    <#
    .SYNOPSIS
        Calculates the next semantic version from the conventional commits since the last release tag.
    .DESCRIPTION
        Without -TagPrefix, -Scope or -Path the behaviour is unchanged: the last release tag is the
        nearest ancestor tag without a hyphen, and every commit since it counts.

        For a repository that holds several components, each released on its own:
          -TagPrefix  The component's tags, e.g. 'api/' for api/v1.4.0. The last release is the highest
                      semantic version among those tags (not the nearest ancestor), so a branch cut before
                      a release still starts from it. Pre-release tags (a hyphen after the prefix) are
                      ignored. With no tag yet, versioning starts from 0.0.0 over the whole history.
          -Scope      Commits whose conventional scope is one of these count, e.g. 'api', 'core'.
          -Path       Commits that change any of these paths count, whatever their scope.
        With -Scope and/or -Path, a commit counts when it matches either. The commit type decides the
        bump as usual (breaking change > feat > other types).

        The returned version is the last tag's version when no counted commit is found (0.0.0 in
        prefix mode with no tag), so compare it with the last tag to see whether anything changed.
    .EXAMPLE
        Get-ConventionalCommitVersion
    .EXAMPLE
        Get-ConventionalCommitVersion -TagPrefix 'api/' -Scope api, core -Path src/StraightToProd.Api, src/StraightToProd.Domain
    #>
    [cmdletbinding()]
    param (
        [string] $CommitAnchor = 'HEAD',
        [string] $ConfigPath = '',
        [string] $TagPrefix = '',
        [string[]] $Scope = @(),
        [string[]] $Path = @()
    )
    $config = Get-Config -Path $ConfigPath
    $newVersion = Get-Version -CommitAnchor $CommitAnchor -Convention $config.Convention `
        -TagPrefix $TagPrefix -Scope $Scope -Path $Path
    return $newVersion
}
