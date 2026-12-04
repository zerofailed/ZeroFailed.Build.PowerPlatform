# <copyright file="solution.tasks.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

. $PSScriptRoot/solution.properties.ps1

# Synopsis: Copies each solution's source to the staging folder, and sets the solution version in the copy.
task setSolutionVersion -If { !$SkipSolutionVersioning -and $PowerPlatformSolutions.Count -gt 0 } -After VersionCore GitVersion,{

    $version = $SolutionVersionFormat -is [scriptblock] ? (& $SolutionVersionFormat) : $SolutionVersionFormat
    _assertUniqueSolutionNames -Solutions $PowerPlatformSolutions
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

# Synopsis: Packs each solution into a zip file for each of its package types, in '<PackagesDir>/powerplatform/<Name>'. Packs the staged copy when 'setSolutionVersion' ran, otherwise the source.
task packSolutions -If { !$SkipSolutionPacking -and $PowerPlatformSolutions.Count -gt 0 } -After BuildCore {

    _assertUniqueSolutionNames -Solutions $PowerPlatformSolutions
    $stagingDir = [IO.Path]::IsPathRooted($PowerPlatformStagingDir) ? $PowerPlatformStagingDir : (Join-Path $here $PowerPlatformStagingDir)

    # Check every solution before changing anything, so that a configuration mistake leaves the packages folder as it was
    $plans = foreach ($solution in $PowerPlatformSolutions) {
        if (!$solution.Name -or !$solution.SourcePath) {
            throw "Each solution in 'PowerPlatformSolutions' must have a 'Name' and a 'SourcePath'."
        }

        # Use the standard spelling of each package type in file names and in the recorded packages, and pack each type once
        $packageTypes = foreach ($packageType in ($solution.PackageTypes ? @($solution.PackageTypes) : @('Unmanaged'))) {
            $standardName = @('Unmanaged', 'Managed') | Where-Object { $_ -eq $packageType }
            if (!$standardName) {
                throw "The solution '$($solution.Name)' has the package type '$packageType'. Each package type must be 'Unmanaged' or 'Managed'."
            }
            $standardName
        }
        $packageTypes = @($packageTypes | Select-Object -Unique)
        if ('Managed' -in $packageTypes -and !$EnableManagedSolutionPacking) {
            throw "The solution '$($solution.Name)' lists the package type 'Managed', but 'EnableManagedSolutionPacking' is false. To pack managed solutions from source, set it, or ZF_BUILD_PP_ENABLE_MANAGED_SOLUTION_PACKING, to true."
        }

        # Pack the staged copy when this build set its version. Otherwise, pack the source.
        $packSource = $script:PowerPlatformSolutionVersion ? (Join-Path $stagingDir $solution.Name) :
                        ([IO.Path]::IsPathRooted($solution.SourcePath) ? $solution.SourcePath : (Join-Path $here $solution.SourcePath))

        @{ Name = $solution.Name; PackageTypes = $packageTypes; Source = $packSource; Version = (Get-DataverseSolutionVersion -Path $packSource) }
    }

    # Start from an empty folder, so that zips from earlier builds, including those of solutions removed from the configuration, don't become build artefacts
    $outputRoot = Join-Path $PackagesDir 'powerplatform'
    if (Test-Path $outputRoot) { Remove-Item $outputRoot -Recurse -Force }

    $packages = [System.Collections.Generic.List[hashtable]]::new()
    foreach ($plan in $plans) {
        foreach ($packageType in $plan.PackageTypes) {
            $zipPath = Join-Path $outputRoot $plan.Name ('{0}_{1}_{2}.zip' -f $plan.Name, $plan.Version, $packageType)
            $zip = Invoke-DataverseSolutionPack -SourcePath $plan.Source -OutputPath $zipPath -PackageType $packageType
            $packages.Add(@{
                Name = $plan.Name
                Version = $plan.Version.ToString()
                PackageType = $packageType
                Path = $zip.FullName
            })
            Write-Build Green "Packed the solution '$($plan.Name)' $($plan.Version) as $packageType, in '$($zip.FullName)'"
        }
    }

    $script:PowerPlatformSolutionPackages = $packages.ToArray()
}
