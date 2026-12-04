# <copyright file="solution.tasks.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

. $PSScriptRoot/solution.properties.ps1

# Synopsis: Copies each solution's source to the staging folder, and sets the solution version in the copy.
task setSolutionVersion -If { !$SkipSolutionVersioning -and $PowerPlatformSolutions.Count -gt 0 } -After VersionCore GitVersion,{

    $version = $SolutionVersionFormat -is [scriptblock] ? (& $SolutionVersionFormat) : $SolutionVersionFormat
    $stagingDir = [IO.Path]::IsPathRooted($PowerPlatformStagingDir) ? $PowerPlatformStagingDir : (Join-Path $here $PowerPlatformStagingDir)

    foreach ($solution in $PowerPlatformSolutions) {
        if (!$solution.Name -or !$solution.SourcePath) {
            throw "Each solution in 'PowerPlatformSolutions' must have a 'Name' and a 'SourcePath'."
        }
        $sourcePath = [IO.Path]::IsPathRooted($solution.SourcePath) ? $solution.SourcePath : (Join-Path $here $solution.SourcePath)
        $stagedPath = Join-Path $stagingDir $solution.Name
        $sourceVersion = Get-DataverseSolutionVersion -Path $sourcePath

        # Start from a clean copy, without the build output of a solution project
        if (Test-Path $stagedPath) { Remove-Item $stagedPath -Recurse -Force }
        New-Item -ItemType Directory -Path $stagingDir -Force | Out-Null
        Copy-Item -Path $sourcePath -Destination $stagedPath -Recurse
        foreach ($outputFolder in 'bin', 'obj') {
            $outputPath = Join-Path $stagedPath $outputFolder
            if (Test-Path $outputPath) { Remove-Item $outputPath -Recurse -Force }
        }

        try {
            Set-DataverseSolutionVersion -Path $stagedPath -Version $version
        }
        catch {
            throw "Couldn't set the version of the solution '$($solution.Name)' to '$version', the value from 'SolutionVersionFormat'. $($_.Exception.Message)"
        }
        Write-Build Green "Set the version of the solution '$($solution.Name)' from $sourceVersion to $version, in '$stagedPath'"
    }

    $script:PowerPlatformSolutionVersion = $version
}
