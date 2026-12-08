#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }
# Run: Invoke-Pester ./Tests
BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..' 'conventional.commits.psd1') -Force

    # A throwaway git repository per test. Commit with: Add-Commit 'feat(api): x' 'src/api/a.txt'
    function New-TestRepo {
        $dir = Join-Path ([IO.Path]::GetTempPath()) "cc-test-$([guid]::NewGuid().ToString('n'))"
        New-Item -ItemType Directory $dir | Out-Null
        Push-Location $dir
        git init -q -b master
        git config user.email 'test@example.com'
        git config user.name 'Test'
        git config commit.gpgsign false
        git config tag.gpgsign false
        return $dir
    }
    function Add-Commit([string]$Message, [string]$File = 'README.md') {
        $full = Join-Path (Get-Location) $File
        New-Item -ItemType Directory -Force (Split-Path $full) | Out-Null
        Add-Content $full ([guid]::NewGuid().ToString())
        git add -A
        git commit -q -m $Message
    }
    function Remove-TestRepo([string]$Dir) {
        Pop-Location
        Remove-Item -Recurse -Force $Dir -ErrorAction SilentlyContinue
    }
    # Keep the module's progress output out of the test log.
    Mock -ModuleName conventional.commits Write-Host {}
}

Describe 'Get-ConventionalCommitVersion' {
    BeforeEach { $script:repo = New-TestRepo }
    AfterEach { Remove-TestRepo $script:repo }

    Context 'without the new parameters (unchanged behaviour)' {
        It 'bumps the minor version for a feat since the last tag' {
            Add-Commit 'chore: start'
            git tag 1.2.0
            Add-Commit 'feat(web): new page' 'web/a.txt'
            Get-ConventionalCommitVersion | Should -Be ([version]'1.3.0')
        }
        It 'returns 0.0.1 when there is no tag' {
            Add-Commit 'feat: first'
            Get-ConventionalCommitVersion | Should -Be ([version]'0.0.1')
        }
        It 'ignores tags with a hyphen' {
            Add-Commit 'chore: start'
            git tag 1.0.0
            Add-Commit 'fix: one'
            git tag 2.0.0-rc1
            Get-ConventionalCommitVersion | Should -Be ([version]'1.0.1')
        }
    }

    Context 'with -TagPrefix and -Path' {
        It 'leaves a component alone when no commit touches its paths' {
            Add-Commit 'chore: start' 'src/api/a.txt'
            git tag api/v1.0.0
            Add-Commit 'feat(web): new page' 'web/a.txt'
            Get-ConventionalCommitVersion -TagPrefix 'api/' -Path 'src/api' | Should -Be ([version]'1.0.0')
        }
        It 'bumps a component when a commit touches its paths, whatever the scope' {
            Add-Commit 'chore: start' 'src/api/a.txt'
            git tag api/v1.0.0
            Add-Commit 'fix(deps): bump a package' 'src/api/packages.txt'
            Get-ConventionalCommitVersion -TagPrefix 'api/' -Path 'src/api' | Should -Be ([version]'1.0.1')
        }
        It 'takes the largest bump among the counted commits' {
            Add-Commit 'chore: start' 'src/api/a.txt'
            git tag api/v1.4.2
            Add-Commit 'fix(api): one' 'src/api/b.txt'
            Add-Commit 'feat(api): two' 'src/api/c.txt'
            Add-Commit 'feat(web)!: not this component' 'web/a.txt'
            Get-ConventionalCommitVersion -TagPrefix 'api/' -Path 'src/api' | Should -Be ([version]'1.5.0')
        }
        It 'counts a breaking change as a major bump' {
            Add-Commit 'chore: start' 'src/api/a.txt'
            git tag api/v1.4.2
            Add-Commit 'feat(api)!: remove an endpoint' 'src/api/b.txt'
            Get-ConventionalCommitVersion -TagPrefix 'api/' -Path 'src/api' | Should -Be ([version]'2.0.0')
        }
        It 'accepts several paths' {
            Add-Commit 'chore: start' 'src/api/a.txt'
            git tag api/v1.0.0
            Add-Commit 'feat(core): shared change' 'src/core/a.txt'
            Get-ConventionalCommitVersion -TagPrefix 'api/' -Path 'src/api', 'src/core' | Should -Be ([version]'1.1.0')
        }
    }

    Context 'with -Scope' {
        It 'bumps a component for a commit with its scope, even outside its paths' {
            Add-Commit 'chore: start' 'src/api/a.txt'
            git tag api/v1.0.0
            Add-Commit 'feat(api): documented in docs/' 'docs/api.md'
            Get-ConventionalCommitVersion -TagPrefix 'api/' -Scope 'api' -Path 'src/api' | Should -Be ([version]'1.1.0')
        }
        It 'ignores commits with another scope and no change in its paths' {
            Add-Commit 'chore: start' 'src/api/a.txt'
            git tag api/v1.0.0
            Add-Commit 'feat(web): x' 'docs/web.md'
            Add-Commit 'fix: no scope' 'docs/other.md'
            Get-ConventionalCommitVersion -TagPrefix 'api/' -Scope 'api', 'core' -Path 'src/api' | Should -Be ([version]'1.0.0')
        }
        It 'works with -Scope alone' {
            Add-Commit 'chore: start'
            git tag web/v2.0.0
            Add-Commit 'fix(web): x' 'anywhere.txt'
            Add-Commit 'feat(api): y' 'anywhere2.txt'
            Get-ConventionalCommitVersion -TagPrefix 'web/' -Scope 'web' | Should -Be ([version]'2.0.1')
        }
    }

    Context 'choosing the last release tag with -TagPrefix' {
        It 'starts from 0.0.0 over the whole history when the component has no tag' {
            Add-Commit 'chore: start' 'src/api/a.txt'
            Add-Commit 'feat(api): first feature' 'src/api/b.txt'
            Get-ConventionalCommitVersion -TagPrefix 'api/' -Path 'src/api' | Should -Be ([version]'0.1.0')
        }
        It 'returns 0.0.0 when the component has no tag and nothing counts' {
            Add-Commit 'feat(web): x' 'web/a.txt'
            Get-ConventionalCommitVersion -TagPrefix 'api/' -Path 'src/api' | Should -Be ([version]'0.0.0')
        }
        It 'uses the highest version, not the nearest tag' {
            Add-Commit 'chore: start' 'src/api/a.txt'
            git tag api/v1.0.0
            git switch -q -c feature/x
            Add-Commit 'fix(api): on the branch' 'src/api/b.txt'
            git switch -q master
            Add-Commit 'feat(api): released on master' 'src/api/c.txt'
            git tag api/v1.1.0
            git switch -q feature/x
            # api/v1.1.0 is not an ancestor of the branch, but it is the latest release.
            Get-ConventionalCommitVersion -TagPrefix 'api/' -Path 'src/api' | Should -Be ([version]'1.1.1')
        }
        It 'ignores pre-release tags and other components' {
            Add-Commit 'chore: start' 'src/api/a.txt'
            git tag api/v1.0.0
            git tag api/v9.0.0-rc1
            git tag apiold/v5.0.0
            git tag web/v3.0.0
            Add-Commit 'fix(api): x' 'src/api/b.txt'
            Get-ConventionalCommitVersion -TagPrefix 'api/' -Path 'src/api' | Should -Be ([version]'1.0.1')
        }
        It 'accepts a prefix with a hyphen and tags without a v' {
            Add-Commit 'chore: start' 'workers/base/a.txt'
            git tag worker-base/1.2.3
            Add-Commit 'feat(steps): x' 'workers/base/b.txt'
            Get-ConventionalCommitVersion -TagPrefix 'worker-base/' -Path 'workers/base' | Should -Be ([version]'1.3.0')
        }
    }
}

Describe 'Parse-CommitSubject' {
    It 'reads the scope' {
        InModuleScope conventional.commits {
            $s = Parse-CommitSubject -CommitLog @{ Subject = 'feat(api)!: x'; Hash = '1' } -Convention (Get-Config).convention
            $s.ConventionType | Should -Be 'feat'
            $s.Scope | Should -Be 'api'
            $s.Breaking | Should -BeTrue
        }
    }
    It 'leaves the scope empty when there is none' {
        InModuleScope conventional.commits {
            (Parse-CommitSubject -CommitLog @{ Subject = 'fix: x'; Hash = '1' } -Convention (Get-Config).convention).Scope | Should -Be ''
        }
    }
}
