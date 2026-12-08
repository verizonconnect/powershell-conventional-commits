# powershell-conventional-commits
This is a PowerShell module that will make use of [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/) to calculate version numbers.

## Usage

```powershell
# One version for the whole repository: the nearest ancestor tag without a hyphen, and every commit since it.
Get-ConventionalCommitVersion

# One version per component in a repository that releases its parts separately.
Get-ConventionalCommitVersion -TagPrefix 'api/' -Scope api, core -Path src/Api, src/Core
```

| Parameter | Meaning |
|---|---|
| `-CommitAnchor` | The commit to version. Default `HEAD`. |
| `-ConfigPath` | A `conventional-commit.json` with the commit types to use. Default: the built-in list. |
| `-TagPrefix` | The component's release tags, e.g. `api/` for `api/v1.4.0`. The last release is the **highest** version among those tags, not the nearest ancestor, so a branch cut before a release still starts from it. Pre-release tags (`api/v1.4.0-rc1`) are ignored. With no tag yet, versioning starts from `0.0.0` over the whole history. |
| `-Scope` | Only commits with one of these conventional scopes count, e.g. `feat(api): ...`. |
| `-Path` | Commits that change any of these paths also count, whatever their scope. |

With `-Scope` and/or `-Path`, a commit counts when it matches either. A breaking change (`feat!:` or a
`BREAKING CHANGE:` footer) bumps the major version, `feat` the minor, any other type the patch.

When no commit counts, the version returned is the last tag's version (`0.0.0` in prefix mode with no
tag), so compare it with the last tag to see whether the component changed.

## Tests

```powershell
Invoke-Pester ./Tests
```

## License
This module is distributed under the MIT license. See the [LICENSE] file for the full license.

[License]: https://github.com/verizonconnect/powershell-conventional-commits/blob/master/LICENSE

## Contributing
Pull requests are welcome.
