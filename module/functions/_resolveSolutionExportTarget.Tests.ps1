# <copyright file="_resolveSolutionExportTarget.Tests.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

BeforeAll {
    # sut
    . $PSCommandPath.Replace('.Tests.ps1', '.ps1')

    function New-SolutionSource {
        param ([string] $Path, [string] $UniqueName = 'contoso_Products')
        New-Item -ItemType Directory -Path (Join-Path $Path 'Other') -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $Path 'Other/Solution.xml') -Value "<ImportExportXml><SolutionManifest><UniqueName>$UniqueName</UniqueName></SolutionManifest></ImportExportXml>"
    }
}

Describe '_resolveSolutionExportTarget' {

    BeforeEach {
        $sourcePath = Join-Path $TestDrive ([guid]::NewGuid()) 'Products'
    }

    Context 'Choosing the folder' {
        It 'should return the full path of a folder that does not exist yet' {
            _resolveSolutionExportTarget -SolutionName contoso_Products -SourcePath $sourcePath | Should -Be $sourcePath
        }

        It 'should return the folder when it holds the same solution, in any case' {
            New-SolutionSource -Path $sourcePath -UniqueName 'Contoso_products'

            _resolveSolutionExportTarget -SolutionName contoso_Products -SourcePath $sourcePath | Should -Be $sourcePath
        }

        It "should return the 'src' folder of a project that <description>" -ForEach @(
            @{ Description = 'has a .cdsproj file'; HasSource = $false }
            @{ Description = 'has src/Other/Solution.xml'; HasSource = $true }
        ) {
            New-Item -ItemType Directory -Path $sourcePath -Force | Out-Null
            if ($HasSource) { New-SolutionSource -Path (Join-Path $sourcePath 'src') }
            else { Set-Content -LiteralPath (Join-Path $sourcePath 'Products.cdsproj') -Value '<Project />' }

            _resolveSolutionExportTarget -SolutionName contoso_Products -SourcePath $sourcePath | Should -Be (Join-Path $sourcePath 'src')
        }

        It "should prefer a solution unpacked at the top to a project's 'src' folder, as packing does" {
            New-SolutionSource -Path $sourcePath
            Set-Content -LiteralPath (Join-Path $sourcePath 'Products.cdsproj') -Value '<Project />'

            _resolveSolutionExportTarget -SolutionName contoso_Products -SourcePath $sourcePath | Should -Be $sourcePath
        }

        It 'should resolve a relative path against the PowerShell location' {
            New-Item -ItemType Directory -Path (Split-Path $sourcePath) -Force | Out-Null
            Push-Location (Split-Path $sourcePath)
            try {
                _resolveSolutionExportTarget -SolutionName contoso_Products -SourcePath ./Products | Should -Be $sourcePath
            }
            finally {
                Pop-Location
            }
        }

        It 'should accept an empty folder' {
            New-Item -ItemType Directory -Path $sourcePath -Force | Out-Null

            _resolveSolutionExportTarget -SolutionName contoso_Products -SourcePath $sourcePath | Should -Be $sourcePath
        }
    }

    Context 'Refusing' {
        It "should reject the solution name '<name>'" -ForEach @(
            @{ Name = '' }
            @{ Name = ' contoso_Products' }
            @{ Name = 'contoso_Products ' }
            @{ Name = 'contoso/Products' }
            @{ Name = 'contoso\Products' }
            @{ Name = 'contoso:Products' }
            @{ Name = 'contoso-Products' }
            @{ Name = '..' }
        ) {
            { _resolveSolutionExportTarget -SolutionName $Name -SourcePath $sourcePath } | Should -Throw "*isn't a valid unique name*"
        }

        It 'should reject a source path that is a file' {
            New-Item -ItemType Directory -Path (Split-Path $sourcePath) -Force | Out-Null
            Set-Content -LiteralPath $sourcePath -Value ''

            { _resolveSolutionExportTarget -SolutionName contoso_Products -SourcePath $sourcePath } | Should -Throw '*is a file. It must be a folder*'
        }

        It 'should refuse a folder that has files but no unpacked solution' {
            New-Item -ItemType Directory -Path $sourcePath -Force | Out-Null
            Set-Content -LiteralPath (Join-Path $sourcePath 'README.md') -Value 'mine'

            { _resolveSolutionExportTarget -SolutionName contoso_Products -SourcePath $sourcePath } | Should -Throw "*isn't empty, and has no 'Other/Solution.xml'*"
        }

        It 'should refuse a folder that holds another solution' {
            New-SolutionSource -Path $sourcePath -UniqueName 'contoso_Orders'

            { _resolveSolutionExportTarget -SolutionName contoso_Products -SourcePath $sourcePath } | Should -Throw "*holds the solution 'contoso_Orders', not 'contoso_Products'*"
        }
    }
}
