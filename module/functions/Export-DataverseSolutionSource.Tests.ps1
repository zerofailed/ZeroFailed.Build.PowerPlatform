# <copyright file="Export-DataverseSolutionSource.Tests.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

BeforeDiscovery {
    # The integration tests need the real Power Platform CLI. The extension's own CI doesn't install it.
    $hasPac = [bool](Get-Command pac -ErrorAction Ignore)
}

BeforeAll {
    # sut
    . $PSCommandPath.Replace('.Tests.ps1', '.ps1')
    . (Join-Path $PSScriptRoot '_invokePac.ps1')
    . (Join-Path $PSScriptRoot '_resolveSolutionExportTarget.ps1')
    . (Join-Path $PSScriptRoot '_replaceFolder.ps1')

    function Get-PacArgument {
        param ([string[]] $Arguments, [string] $Name)
        $index = [array]::IndexOf($Arguments, $Name)
        $index -ge 0 ? $Arguments[$index + 1] : $null
    }

    # Stand-in for 'pac': 'solution export' writes a zip file, and 'solution unpack' writes the files of a solution
    # whose unique name is $script:exportedUniqueName.
    function Invoke-FakePac {
        param ([string[]] $Arguments)
        switch ($Arguments[1]) {
            'export' {
                Set-Content -LiteralPath (Get-PacArgument $Arguments '--path') -Value 'zip'
            }
            'unpack' {
                $folder = Get-PacArgument $Arguments '--folder'
                New-Item -ItemType Directory -Path (Join-Path $folder 'Other'), (Join-Path $folder 'Entities/contoso_product') -Force | Out-Null
                Set-Content -LiteralPath (Join-Path $folder 'Other/Solution.xml') -Value "<ImportExportXml><SolutionManifest><UniqueName>$script:exportedUniqueName</UniqueName><Version>1.0.0.7</Version></SolutionManifest></ImportExportXml>"
                Set-Content -LiteralPath (Join-Path $folder 'Entities/contoso_product/Entity.xml') -Value 'new'
            }
        }
    }

    # Creates the source of an unpacked solution, with a component that the next export no longer has
    function New-ExistingSource {
        param ([string] $Path)
        New-Item -ItemType Directory -Path (Join-Path $Path 'Other'), (Join-Path $Path 'Entities/contoso_removed') -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $Path 'Other/Solution.xml') -Value '<ImportExportXml><SolutionManifest><UniqueName>contoso_Products</UniqueName><Version>1.0.0.6</Version></SolutionManifest></ImportExportXml>'
        Set-Content -LiteralPath (Join-Path $Path 'Entities/contoso_removed/Entity.xml') -Value 'old'
    }
}

Describe 'Export-DataverseSolutionSource' {

    BeforeEach {
        $root = Join-Path $TestDrive ([guid]::NewGuid())
        $sourcePath = Join-Path $root 'solutions/Products'
        $script:exportedUniqueName = 'contoso_Products'
        Mock _invokePac { Invoke-FakePac -Arguments $Arguments }
    }

    Context 'Running pac' {
        It 'should export the unmanaged solution, then unpack it, with only the arguments it was given' {
            Export-DataverseSolutionSource -SolutionName contoso_Products -SourcePath $sourcePath | Out-Null

            Should -Invoke _invokePac -Exactly -Times 2
            Should -Invoke _invokePac -Exactly -Times 1 -ParameterFilter {
                $Arguments[0..1] -join ' ' -eq 'solution export' -and
                (Split-Path (Get-PacArgument $Arguments '--path') -Leaf) -eq 'contoso_Products.zip' -and
                ($Arguments[4..($Arguments.Count - 1)] -join ' ') -eq '--name contoso_Products --async'
            }
            Should -Invoke _invokePac -Exactly -Times 1 -ParameterFilter {
                $Arguments[0..1] -join ' ' -eq 'solution unpack' -and
                (Split-Path (Get-PacArgument $Arguments '--zipfile') -Leaf) -eq 'contoso_Products.zip' -and
                (Get-PacArgument $Arguments '--packagetype') -eq 'Unmanaged'
            }
        }

        It 'should pass the environment and the settings to include' {
            Export-DataverseSolutionSource -SolutionName contoso_Products -SourcePath $sourcePath -EnvironmentUrl 'https://contoso-dev.crm.dynamics.com' -Include ' autonumbering ', '', 'calendar' | Out-Null

            Should -Invoke _invokePac -Exactly -Times 1 -ParameterFilter {
                $Arguments[1] -eq 'export' -and
                (Get-PacArgument $Arguments '--environment') -eq 'https://contoso-dev.crm.dynamics.com' -and
                (Get-PacArgument $Arguments '--include') -eq 'autonumbering,calendar'
            }
        }

        It 'should export as managed too, next to the unmanaged zip, and unpack both, for the package type Both' {
            Export-DataverseSolutionSource -SolutionName contoso_Products -SourcePath $sourcePath -PackageType Both | Out-Null

            Should -Invoke _invokePac -Exactly -Times 3
            Should -Invoke _invokePac -Exactly -Times 1 -ParameterFilter {
                $Arguments[1] -eq 'export' -and '--managed' -in $Arguments -and
                (Split-Path (Get-PacArgument $Arguments '--path') -Leaf) -eq 'contoso_Products_managed.zip'
            }
            Should -Invoke _invokePac -Exactly -Times 1 -ParameterFilter {
                $Arguments[1] -eq 'unpack' -and (Get-PacArgument $Arguments '--packagetype') -eq 'Both'
            }
        }

        It 'should remove its temporary folder' {
            Export-DataverseSolutionSource -SolutionName contoso_Products -SourcePath $sourcePath | Out-Null

            Should -Invoke _invokePac -ParameterFilter {
                $Arguments[1] -eq 'unpack' -and !(Test-Path -LiteralPath (Split-Path (Get-PacArgument $Arguments '--zipfile')))
            }
        }
    }

    Context 'Writing the source' {
        It 'should create the source folder, and return it' {
            $result = Export-DataverseSolutionSource -SolutionName contoso_Products -SourcePath $sourcePath

            $result | Should -BeOfType [System.IO.DirectoryInfo]
            $result.FullName | Should -Be $sourcePath
            Join-Path $sourcePath 'Other/Solution.xml' | Should -Exist
            Join-Path $sourcePath 'Entities/contoso_product/Entity.xml' | Should -Exist
        }

        It 'should delete the components that the export no longer has, with -Clean' {
            New-ExistingSource -Path $sourcePath

            Export-DataverseSolutionSource -SolutionName contoso_Products -SourcePath $sourcePath -Clean | Out-Null

            Join-Path $sourcePath 'Entities/contoso_removed' | Should -Not -Exist
            Get-Content -LiteralPath (Join-Path $sourcePath 'Other/Solution.xml') -Raw | Should -BeLike '*1.0.0.7*'
        }

        It 'should warn, naming each top-level item that -Clean removes' {
            New-ExistingSource -Path $sourcePath
            Set-Content -LiteralPath (Join-Path $sourcePath 'README.md') -Value 'mine'
            Mock Write-Warning {}

            Export-DataverseSolutionSource -SolutionName contoso_Products -SourcePath $sourcePath -Clean | Out-Null

            Should -Invoke Write-Warning -Exactly -Times 1 -ParameterFilter { $Message -like "*doesn't have these items*: README.md." }
        }

        It 'should not warn when -Clean removes nothing at the top level' {
            New-Item -ItemType Directory -Path (Join-Path $sourcePath 'Other') -Force | Out-Null
            Set-Content -LiteralPath (Join-Path $sourcePath 'Other/Solution.xml') -Value '<ImportExportXml><SolutionManifest><UniqueName>contoso_Products</UniqueName></SolutionManifest></ImportExportXml>'
            Mock Write-Warning {}

            Export-DataverseSolutionSource -SolutionName contoso_Products -SourcePath $sourcePath -Clean | Out-Null

            Should -Invoke Write-Warning -Exactly -Times 0
        }

        It 'should throw when a file cannot be copied, without -Clean' {
            New-ExistingSource -Path $sourcePath
            Mock Copy-Item { Write-Error 'Access to the path is denied.' }

            { Export-DataverseSolutionSource -SolutionName contoso_Products -SourcePath $sourcePath } | Should -Throw '*Access to the path is denied*'
        }

        It 'should keep the components that the export no longer has, without -Clean' {
            New-ExistingSource -Path $sourcePath

            Export-DataverseSolutionSource -SolutionName contoso_Products -SourcePath $sourcePath | Out-Null

            Join-Path $sourcePath 'Entities/contoso_removed/Entity.xml' | Should -Exist
            Get-Content -LiteralPath (Join-Path $sourcePath 'Other/Solution.xml') -Raw | Should -BeLike '*1.0.0.7*'
        }

        It "should write to the 'src' folder of a project that <description>, and keep the project file" -ForEach @(
            @{ Description = 'has a .cdsproj file'; HasSource = $false }
            @{ Description = 'has src/Other/Solution.xml'; HasSource = $true }
        ) {
            New-Item -ItemType Directory -Path $sourcePath -Force | Out-Null
            if ($HasSource) { New-ExistingSource -Path (Join-Path $sourcePath 'src') }
            else { Set-Content -LiteralPath (Join-Path $sourcePath 'Products.cdsproj') -Value '<Project />' }

            $result = Export-DataverseSolutionSource -SolutionName contoso_Products -SourcePath $sourcePath -Clean

            $result.FullName | Should -Be (Join-Path $sourcePath 'src')
            Join-Path $sourcePath 'src/Other/Solution.xml' | Should -Exist
            Join-Path $sourcePath 'Other' | Should -Not -Exist
            if (!$HasSource) { Join-Path $sourcePath 'Products.cdsproj' | Should -Exist }
        }
    }

    Context 'Leaving the source as it was when something fails' {
        BeforeEach {
            New-ExistingSource -Path $sourcePath
        }

        It 'should not change the source when the export fails' {
            Mock _invokePac { throw "'pac solution export' failed with exit code 1" } -ParameterFilter { $Arguments[1] -eq 'export' }

            { Export-DataverseSolutionSource -SolutionName contoso_Products -SourcePath $sourcePath -Clean } | Should -Throw "*'pac solution export' failed*"
            Join-Path $sourcePath 'Entities/contoso_removed/Entity.xml' | Should -Exist
        }

        It 'should not change the source when pac unpacks no Solution.xml' {
            Mock _invokePac {} -ParameterFilter { $Arguments[1] -eq 'unpack' }

            { Export-DataverseSolutionSource -SolutionName contoso_Products -SourcePath $sourcePath -Clean } | Should -Throw "*didn't create 'Other/Solution.xml'*"
            Join-Path $sourcePath 'Entities/contoso_removed/Entity.xml' | Should -Exist
        }

        It 'should not change the source when the export has another unique name' {
            $script:exportedUniqueName = 'contoso_Other'

            { Export-DataverseSolutionSource -SolutionName contoso_Products -SourcePath $sourcePath -Clean } | Should -Throw "*has the unique name 'contoso_Other', not 'contoso_Products'*"
            Join-Path $sourcePath 'Entities/contoso_removed/Entity.xml' | Should -Exist
        }
    }

    Context 'Checking the arguments before it runs pac' {
        It 'should reject an include value that contains a comma' {
            { Export-DataverseSolutionSource -SolutionName contoso_Products -SourcePath $sourcePath -Include 'autonumbering,calendar' } | Should -Throw "*'autonumbering,calendar' contains a comma*"
            Should -Invoke _invokePac -Exactly -Times 0
        }

        It 'should refuse a folder that has files but no unpacked solution, and leave it as it was' {
            New-Item -ItemType Directory -Path $sourcePath -Force | Out-Null
            Set-Content -LiteralPath (Join-Path $sourcePath 'README.md') -Value 'mine'

            { Export-DataverseSolutionSource -SolutionName contoso_Products -SourcePath $sourcePath -Clean } | Should -Throw "*isn't empty, and has no 'Other/Solution.xml'*"
            Should -Invoke _invokePac -Exactly -Times 0
            Join-Path $sourcePath 'README.md' | Should -Exist
        }

        It 'should refuse a folder that holds another solution, and leave it as it was' {
            New-ExistingSource -Path $sourcePath

            { Export-DataverseSolutionSource -SolutionName contoso_Orders -SourcePath $sourcePath -Clean } | Should -Throw "*holds the solution 'contoso_Products', not 'contoso_Orders'*"
            Should -Invoke _invokePac -Exactly -Times 0
            Join-Path $sourcePath 'Entities/contoso_removed/Entity.xml' | Should -Exist
        }

        It 'should accept an empty folder' {
            New-Item -ItemType Directory -Path $sourcePath -Force | Out-Null

            { Export-DataverseSolutionSource -SolutionName contoso_Products -SourcePath $sourcePath } | Should -Not -Throw
        }
    }

    Context 'With the real pac solution unpack' -Tag 'Integration' -Skip:(!$hasPac) {
        BeforeAll {
            # Real zips, from a solution project that 'pac solution init' creates. Packing them needs no environment.
            $zipFolder = Join-Path $TestDrive 'zips'
            & pac solution init --publisher-name zfsample --publisher-prefix zfs --outputDirectory (Join-Path $TestDrive 'RealProject') | Out-Null
            & pac solution pack --zipfile (Join-Path $zipFolder 'unmanaged.zip') --folder (Join-Path $TestDrive 'RealProject/src') --packagetype Unmanaged | Out-Null
            & pac solution pack --zipfile (Join-Path $zipFolder 'managed.zip') --folder (Join-Path $TestDrive 'RealProject/src') --packagetype Managed | Out-Null
            $realUniqueName = ([xml](Get-Content -LiteralPath (Join-Path $TestDrive 'RealProject/src/Other/Solution.xml') -Raw)).ImportExportXml.SolutionManifest.UniqueName
        }

        It 'should unpack <packageType> into a source that records the Managed value <managedValue>' -ForEach @(
            @{ PackageType = 'Unmanaged'; ManagedValue = '0' }
            @{ PackageType = 'Both'; ManagedValue = '2' }
        ) {
            # Only the export is a stand-in: it copies the real zips. The unpack runs the real pac.
            Mock Write-Host {}
            Mock _invokePac {
                $path = Get-PacArgument $Arguments '--path'
                Copy-Item -LiteralPath (Join-Path $zipFolder ('--managed' -in $Arguments ? 'managed.zip' : 'unmanaged.zip')) -Destination $path
            } -ParameterFilter { $Arguments[1] -eq 'export' }
            Mock _invokePac { & pac @Arguments | Out-Null; if ($LASTEXITCODE) { throw "pac failed: $LASTEXITCODE" } } -ParameterFilter { $Arguments[1] -eq 'unpack' }

            Export-DataverseSolutionSource -SolutionName $realUniqueName -SourcePath $sourcePath -PackageType $PackageType -Clean | Out-Null

            $solutionXml = [xml](Get-Content -LiteralPath (Join-Path $sourcePath 'Other/Solution.xml') -Raw)
            $solutionXml.ImportExportXml.SolutionManifest.Managed | Should -Be $ManagedValue
        }
    }
}
