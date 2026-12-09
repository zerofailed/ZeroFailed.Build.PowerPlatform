# <copyright file="_replaceFolder.Tests.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

BeforeAll {
    # sut
    . $PSCommandPath.Replace('.Tests.ps1', '.ps1')
}

Describe '_replaceFolder' {

    BeforeEach {
        $root = Join-Path $TestDrive ([guid]::NewGuid())
        $path = Join-Path $root 'target'
        $newContent = Join-Path $root 'new'
        New-Item -ItemType Directory -Path (Join-Path $path 'old'), (Join-Path $newContent 'Other') -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $path 'old/file.txt') -Value 'old'
        Set-Content -LiteralPath (Join-Path $path '.hidden') -Value 'old'
        Set-Content -LiteralPath (Join-Path $newContent 'Other/Solution.xml') -Value 'new'
        Set-Content -LiteralPath (Join-Path $newContent '.new-hidden') -Value 'new'
    }

    It 'should make the folder hold exactly the new contents, and leave nothing else behind' {
        _replaceFolder -Path $path -NewContentPath $newContent

        @(Get-ChildItem -LiteralPath $path -Recurse -Force -File | ForEach-Object { [IO.Path]::GetRelativePath($path, $_.FullName) } | Sort-Object) |
            Should -Be @('.new-hidden', [IO.Path]::Combine('Other', 'Solution.xml'))
        @(Get-ChildItem -LiteralPath $root -Force).Name | Sort-Object | Should -Be @('new', 'target')
    }

    It 'should resolve a relative path against the PowerShell location' {
        Push-Location $root
        try {
            _replaceFolder -Path ./target -NewContentPath ./new
        }
        finally {
            Pop-Location
        }

        Join-Path $path 'Other/Solution.xml' | Should -Exist
        Join-Path $path 'old' | Should -Not -Exist
    }

    It 'should delete partial copies from an interrupted run, and warn about originals that one left' {
        New-Item -ItemType Directory -Path (Join-Path $root '.target.zf-new-1/partial'), (Join-Path $root '.target.zf-old-2') -Force | Out-Null
        Mock Write-Warning {}

        _replaceFolder -Path $path -NewContentPath $newContent

        Join-Path $root '.target.zf-new-1' | Should -Not -Exist
        Join-Path $root '.target.zf-old-2' | Should -Exist
        Should -Invoke Write-Warning -Exactly -Times 1 -ParameterFilter { $Message -like "*.target.zf-old-2' is left from an interrupted run*" }
    }

    It 'should create the folder when it does not exist' {
        $missing = Join-Path $root 'missing/target'

        _replaceFolder -Path $missing -NewContentPath $newContent

        Join-Path $missing 'Other/Solution.xml' | Should -Exist
    }

    It 'should keep the original, and remove the copy, when the copy fails' {
        Mock Copy-Item { throw 'Path too long' }

        { _replaceFolder -Path $path -NewContentPath $newContent } | Should -Throw '*Path too long*'
        Join-Path $path 'old/file.txt' | Should -Exist
        @(Get-ChildItem -LiteralPath $root -Force).Name | Sort-Object | Should -Be @('new', 'target')
    }

    It 'should put the original back, and remove the copy, when the copy cannot be renamed into place' {
        Mock Move-Item { throw 'Access denied' } -ParameterFilter { "$LiteralPath" -like '*.zf-new-*' }

        { _replaceFolder -Path $path -NewContentPath $newContent } | Should -Throw '*Access denied*'
        Join-Path $path 'old/file.txt' | Should -Exist
        @(Get-ChildItem -LiteralPath $root -Force).Name | Sort-Object | Should -Be @('new', 'target')
    }

    It 'should leave the original, and remove the copy, when the original cannot be moved' {
        Mock Move-Item { throw 'In use' } -ParameterFilter { $Destination -like '*.zf-old-*' }

        { _replaceFolder -Path $path -NewContentPath $newContent } | Should -Throw '*In use*'
        Join-Path $path 'old/file.txt' | Should -Exist
        @(Get-ChildItem -LiteralPath $root -Force).Name | Sort-Object | Should -Be @('new', 'target')
    }

    It 'should warn, naming the folder, when it cannot delete the original' {
        Mock Remove-Item { throw 'Locked' } -ParameterFilter { $LiteralPath -like '*.zf-old-*' }
        Mock Write-Warning {}

        _replaceFolder -Path $path -NewContentPath $newContent

        Join-Path $path 'Other/Solution.xml' | Should -Exist
        Should -Invoke Write-Warning -Exactly -Times 1 -ParameterFilter { $Message -like "*couldn't delete the original, in '*.zf-old-*'*Locked*" }
    }
}
