# <copyright file="Set-DataverseSolutionVersion.Tests.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

BeforeAll {
    # sut
    . $PSCommandPath.Replace('.Tests.ps1', '.ps1')
    . (Join-Path $PSScriptRoot '_resolveSolutionXmlPath.ps1')

    # A cut-down Solution.xml in the shape that pac creates, with comments, empty elements and CRLF line endings
    $script:solutionXml = @(
        '<?xml version="1.0" encoding="utf-8"?>'
        '<ImportExportXml version="9.1.0.643" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">'
        '  <SolutionManifest>'
        '    <!-- Unique Name of Cds Solution-->'
        '    <UniqueName>MySolution</UniqueName>'
        '    <Version>1.0</Version>'
        '    <Publisher>'
        '      <EMailAddress xsi:nil="true"></EMailAddress>'
        '    </Publisher>'
        '  </SolutionManifest>'
        '</ImportExportXml>'
        ''
    ) -join "`r`n"

    function New-SolutionXml {
        param ([switch] $WithBom)
        $path = Join-Path $TestDrive 'Solution.xml'
        [IO.File]::WriteAllText($path, $script:solutionXml, [Text.UTF8Encoding]::new($WithBom))
        $path
    }
}

Describe 'Set-DataverseSolutionVersion' {

    Context 'When the version is valid' {
        It 'should change only the version' {
            $path = New-SolutionXml

            Set-DataverseSolutionVersion -Path $path -Version '1.2.3.45'

            [IO.File]::ReadAllText($path) | Should -BeExactly $solutionXml.Replace('<Version>1.0</Version>', '<Version>1.2.3.45</Version>')
        }

        It 'should keep a byte order mark' {
            $path = New-SolutionXml -WithBom

            Set-DataverseSolutionVersion -Path $path -Version '1.2.3.45'

            $bytes = [IO.File]::ReadAllBytes($path)
            $bytes[0..2] | Should -Be @(0xEF, 0xBB, 0xBF)
        }

        It 'should not add a byte order mark' {
            $path = New-SolutionXml

            Set-DataverseSolutionVersion -Path $path -Version '1.2.3.45'

            [IO.File]::ReadAllBytes($path)[0] | Should -Be ([byte][char]'<')
        }

        It 'should accept the largest value in each part' {
            $path = New-SolutionXml

            Set-DataverseSolutionVersion -Path $path -Version '2147483647.2147483647.2147483647.2147483647'

            [IO.File]::ReadAllText($path) | Should -BeLike '*<Version>2147483647.2147483647.2147483647.2147483647</Version>*'
        }

        It 'should remove leading zeros' {
            $path = New-SolutionXml

            Set-DataverseSolutionVersion -Path $path -Version '1.02.003.0'

            [IO.File]::ReadAllText($path) | Should -BeLike '*<Version>1.2.3.0</Version>*'
        }

        It 'should not change the file with -WhatIf' {
            $path = New-SolutionXml

            Set-DataverseSolutionVersion -Path $path -Version '1.2.3.45' -WhatIf

            [IO.File]::ReadAllText($path) | Should -BeExactly $solutionXml
        }
    }

    Context 'When the file is not in the shape that pac creates' {
        It 'should not add an XML declaration, or change quotes and entities' {
            $path = Join-Path $TestDrive 'Solution.xml'
            $original = "<ImportExportXml version='9.2'>`n  <SolutionManifest>`n    <UniqueName>A&apos;B</UniqueName>`n    <Version>1.0</Version>`n  </SolutionManifest>`n</ImportExportXml>"
            [IO.File]::WriteAllText($path, $original)

            Set-DataverseSolutionVersion -Path $path -Version '1.2.3.45'

            [IO.File]::ReadAllText($path) | Should -BeExactly $original.Replace('<Version>1.0</Version>', '<Version>1.2.3.45</Version>')
        }

        It 'should throw, and leave the file unchanged, when a comment before the Version element looks like it' {
            $path = Join-Path $TestDrive 'Solution.xml'
            $original = '<ImportExportXml><SolutionManifest><!-- was <Version>1.0</Version> --><Version>1.0</Version></SolutionManifest></ImportExportXml>'
            [IO.File]::WriteAllText($path, $original)

            { Set-DataverseSolutionVersion -Path $path -Version '1.2.3.45' } | Should -Throw "*Text before the element, such as a comment, looks like the element*"
            [IO.File]::ReadAllText($path) | Should -BeExactly $original
        }

        It 'should throw, and leave the file unchanged, when the file is UTF-16' {
            $path = Join-Path $TestDrive 'Solution.xml'
            $original = '<?xml version="1.0" encoding="utf-16"?><ImportExportXml><SolutionManifest><Version>1.0</Version></SolutionManifest></ImportExportXml>'
            [IO.File]::WriteAllText($path, $original, [Text.UnicodeEncoding]::new($false, $true))
            $originalBytes = [IO.File]::ReadAllBytes($path)

            { Set-DataverseSolutionVersion -Path $path -Version '1.2.3.45' } | Should -Throw "*isn't UTF-8*"
            [IO.File]::ReadAllBytes($path) | Should -Be $originalBytes
        }

        It 'should throw, and leave the file unchanged, when the Version element is empty' {
            $path = Join-Path $TestDrive 'Solution.xml'
            $original = '<ImportExportXml><SolutionManifest><Version /></SolutionManifest></ImportExportXml>'
            [IO.File]::WriteAllText($path, $original)

            { Set-DataverseSolutionVersion -Path $path -Version '1.2.3.45' } | Should -Throw "*Couldn't find the text of the 'SolutionManifest/Version' element*"
            [IO.File]::ReadAllText($path) | Should -BeExactly $original
        }
    }

    Context 'When the file has no Version element' {
        It 'should throw, and leave the file unchanged' {
            $path = New-SolutionXml
            $withoutVersion = $solutionXml.Replace("    <Version>1.0</Version>`r`n", '')
            [IO.File]::WriteAllText($path, $withoutVersion)

            { Set-DataverseSolutionVersion -Path $path -Version '1.2.3.45' } | Should -Throw "*has no 'SolutionManifest/Version' element*"
            [IO.File]::ReadAllText($path) | Should -BeExactly $withoutVersion
        }
    }

    Context 'When the version is not valid' {
        It "should reject '<version>', and leave the file unchanged" -ForEach @(
            @{ Version = '1.2.3'; Message = '*must have four parts*' }
            @{ Version = '1.2.3.4.5'; Message = '*must have four parts*' }
            @{ Version = '1.2.3.2147483648'; Message = "*from 0 to 2147483647. The part '2147483648' isn't*" }
            @{ Version = '1.0.202612021530.0'; Message = "*The part '202612021530' isn't*" }
            @{ Version = '1.-2.3.4'; Message = "*The part '-2' isn't*" }
            @{ Version = '1.2.3.x'; Message = "*The part 'x' isn't*" }
            @{ Version = '1.2..4'; Message = "*The part '' isn't*" }
        ) {
            $path = New-SolutionXml

            { Set-DataverseSolutionVersion -Path $path -Version $Version } | Should -Throw $Message
            [IO.File]::ReadAllText($path) | Should -BeExactly $solutionXml
        }
    }
}
