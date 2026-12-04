# <copyright file="New-DataverseDeploymentSettingsTemplate.Tests.ps1" company="Endjin Limited">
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
}

Describe 'New-DataverseDeploymentSettingsTemplate' {

    Context 'With pac mocked' {
        BeforeEach {
            $root = Join-Path $TestDrive ([guid]::NewGuid())
            $zipPath = Join-Path $root 'MySolution_1.2.3.45_Unmanaged.zip'
            $outputPath = Join-Path $root 'out/deploymentSettings.template.json'
            New-Item -ItemType Directory -Path $root -Force | Out-Null
            Set-Content -Path $zipPath -Value 'zip'

            # Stand-in for 'pac solution create-settings', which creates the settings file
            Mock _invokePac {
                $settingsFile = $Arguments[[array]::IndexOf($Arguments, '--settings-file') + 1]
                Set-Content -Path $settingsFile -Value '{}'
            }
        }

        It 'should run pac solution create-settings for the zip file' {
            $result = New-DataverseDeploymentSettingsTemplate -SolutionZipPath $zipPath -OutputPath $outputPath

            Should -Invoke _invokePac -Exactly -Times 1 -ParameterFilter {
                ($Arguments -join ' ') -eq "solution create-settings --solution-zip $zipPath --settings-file $outputPath"
            }
            $result | Should -BeOfType [System.IO.FileInfo]
            $result.FullName | Should -Be $outputPath
        }

        It 'should create the output folder' {
            New-DataverseDeploymentSettingsTemplate -SolutionZipPath $zipPath -OutputPath $outputPath

            $outputPath | Should -Exist
        }

        It 'should remove an existing file before it runs pac' {
            New-Item -ItemType Directory -Path (Split-Path $outputPath) -Force | Out-Null
            Set-Content -Path $outputPath -Value 'from an earlier build'
            Mock _invokePac {
                $settingsFile = $Arguments[[array]::IndexOf($Arguments, '--settings-file') + 1]
                if (Test-Path $settingsFile) { throw 'The old file is still there.' }
                Set-Content -Path $settingsFile -Value '{}'
            }

            { New-DataverseDeploymentSettingsTemplate -SolutionZipPath $zipPath -OutputPath $outputPath } | Should -Not -Throw
        }

        It 'should throw, before it runs pac, when the zip file does not exist' {
            { New-DataverseDeploymentSettingsTemplate -SolutionZipPath (Join-Path $root 'missing.zip') -OutputPath $outputPath } |
                Should -Throw "*doesn't exist*"
            Should -Invoke _invokePac -Exactly -Times 0
        }

        It 'should throw, before it runs pac, when the output path is a folder' {
            New-Item -ItemType Directory -Path $outputPath -Force | Out-Null

            { New-DataverseDeploymentSettingsTemplate -SolutionZipPath $zipPath -OutputPath $outputPath } | Should -Throw "*is a folder*"
            Should -Invoke _invokePac -Exactly -Times 0
        }

        It 'should throw when pac does not create the file' {
            Mock _invokePac {}

            { New-DataverseDeploymentSettingsTemplate -SolutionZipPath $zipPath -OutputPath $outputPath } | Should -Throw "*reported success, but didn't create*"
        }
    }

    Context 'With the real pac' -Tag 'Integration' -Skip:(!$hasPac) {
        BeforeAll {
            # A real solution project, from 'pac solution init', with an environment variable and a connection reference
            $project = Join-Path $TestDrive 'RealProject'
            $output = & pac solution init --publisher-name zfsample --publisher-prefix zfs --outputDirectory $project
            if ($LASTEXITCODE -ne 0) { throw "'pac solution init' failed: $($output -join "`n")" }
            $variableFolder = Join-Path $project 'src/environmentvariabledefinitions/zfs_ApiUrl'
            New-Item -ItemType Directory -Path $variableFolder -Force | Out-Null
            Set-Content -Path (Join-Path $variableFolder 'environmentvariabledefinition.xml') -Value @'
<environmentvariabledefinition schemaname="zfs_ApiUrl">
  <defaultvalue>https://example.invalid</defaultvalue>
  <displayname>
    <label description="API URL" languagecode="1033" />
  </displayname>
  <introducedversion>1.0.0.0</introducedversion>
  <iscustomizable>1</iscustomizable>
  <isrequired>0</isrequired>
  <secretstore>0</secretstore>
  <type>100000000</type>
</environmentvariabledefinition>
'@
            $customizationsPath = Join-Path $project 'src/Other/Customizations.xml'
            $customizations = (Get-Content -Raw $customizationsPath).Replace('</ImportExportXml>', @'
  <connectionreferences>
    <connectionreference connectionreferencelogicalname="zfs_dataverse">
      <connectionreferencedisplayname>Dataverse</connectionreferencedisplayname>
      <connectorid>/providers/Microsoft.PowerApps/apis/shared_commondataserviceforapps</connectorid>
      <iscustomizable>1</iscustomizable>
      <statecode>0</statecode>
      <statuscode>1</statuscode>
    </connectionreference>
  </connectionreferences>
</ImportExportXml>
'@)
            Set-Content -Path $customizationsPath -Value $customizations
            $zipPath = Join-Path $TestDrive 'RealProject.zip'
            $output = & pac solution pack --zipfile $zipPath --folder (Join-Path $project 'src') --packagetype Unmanaged
            if ($LASTEXITCODE -ne 0) { throw "'pac solution pack' failed: $($output -join "`n")" }
        }

        It 'should list the environment variables and connection references, with empty values' {
            Mock Write-Host {}
            $outputPath = Join-Path $TestDrive 'real/deploymentSettings.template.json'

            New-DataverseDeploymentSettingsTemplate -SolutionZipPath $zipPath -OutputPath $outputPath

            $settings = Get-Content -Raw $outputPath | ConvertFrom-Json
            $settings.EnvironmentVariables.SchemaName | Should -Be 'zfs_ApiUrl'
            $settings.EnvironmentVariables.Value | Should -Be ''
            $settings.ConnectionReferences.LogicalName | Should -Be 'zfs_dataverse'
            $settings.ConnectionReferences.ConnectionId | Should -Be ''
        }
    }
}
