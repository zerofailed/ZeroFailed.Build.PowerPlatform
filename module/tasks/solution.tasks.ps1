# <copyright file="solution.tasks.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

. $PSScriptRoot/solution.properties.ps1

# Synopsis: Copies each solution's source to the staging folder, and sets the solution version in the copy.
task setSolutionVersion -If { !$SkipSolutionVersioning -and $PowerPlatformSolutions.Count -gt 0 } -After VersionCore GitVersion,{

    $version = $SolutionVersionFormat -is [scriptblock] ? (& $SolutionVersionFormat) : $SolutionVersionFormat
    _assertValidSolutions -Solutions $PowerPlatformSolutions
    $stagingDir = [IO.Path]::IsPathRooted($PowerPlatformStagingDir) ? $PowerPlatformStagingDir : (Join-Path $here $PowerPlatformStagingDir)

    # Check every folder before deleting anything: the staging folder must be inside the repository, or outside it, but not the repository itself or a folder that holds it.
    # Each staged copy must also be separate from the source of every solution.
    _assertSeparatePaths -Path $stagingDir -ProtectedPath $here -AllowInsideProtectedPath -Message "The staging folder 'PowerPlatformStagingDir' can't be the repository root, or a folder that holds it."
    $sourcePaths = @($PowerPlatformSolutions | ForEach-Object { [IO.Path]::IsPathRooted($_.SourcePath) ? $_.SourcePath : (Join-Path $here $_.SourcePath) })
    foreach ($solution in $PowerPlatformSolutions) {
        foreach ($sourcePath in $sourcePaths) {
            _assertSeparatePaths -Path (Join-Path $stagingDir $solution.Name) -ProtectedPath $sourcePath -Message "The staged copy of the solution '$($solution.Name)' can't be the same folder as a solution's source, or contain it, or be inside it. Change 'PowerPlatformStagingDir', or the solution's 'Name' or 'SourcePath'."
        }
    }

    foreach ($solution in $PowerPlatformSolutions) {
        $sourcePath = [IO.Path]::IsPathRooted($solution.SourcePath) ? $solution.SourcePath : (Join-Path $here $solution.SourcePath)
        $stagedPath = Join-Path $stagingDir $solution.Name
        $sourceVersion = Get-DataverseSolutionVersion -Path $sourcePath

        # Start from a clean copy, without the build output of a solution project
        if (Test-Path -LiteralPath $stagedPath) { Remove-Item -LiteralPath $stagedPath -Recurse -Force }
        New-Item -ItemType Directory -Path $stagingDir -Force | Out-Null
        Copy-Item -LiteralPath $sourcePath -Destination $stagedPath -Recurse
        foreach ($outputFolder in 'bin', 'obj') {
            $outputPath = Join-Path $stagedPath $outputFolder
            if (Test-Path -LiteralPath $outputPath) { Remove-Item -LiteralPath $outputPath -Recurse -Force }
        }

        try {
            Set-DataverseSolutionVersion -Path $stagedPath -Version $version
        }
        catch {
            throw "Couldn't set the version of the solution '$($solution.Name)' to '$version', the value from 'SolutionVersionFormat'. $($_.Exception.Message)"
        }
        Write-Build Green "Set the version of the solution '$($solution.Name)' from $sourceVersion to $(Get-DataverseSolutionVersion -Path $stagedPath), in '$stagedPath'"
    }

    # Record the version as it is in the files, without leading zeros or spaces
    $script:PowerPlatformSolutionVersion = ([version]"$version".Trim()).ToString()
}

# Synopsis: Packs each solution into a zip file for each of its package types, in '<PackagesDir>/powerplatform/<Name>'. Packs the staged copy when 'setSolutionVersion' ran, otherwise the source.
task packSolutions -If { !$SkipSolutionPacking -and $PowerPlatformSolutions.Count -gt 0 } -After BuildCore {

    _assertValidSolutions -Solutions $PowerPlatformSolutions
    $stagingDir = [IO.Path]::IsPathRooted($PowerPlatformStagingDir) ? $PowerPlatformStagingDir : (Join-Path $here $PowerPlatformStagingDir)

    # Check every solution before changing anything, so that a configuration mistake leaves the packages folder as it was
    $plans = foreach ($solution in $PowerPlatformSolutions) {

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

        # Check that the source can produce each package type
        foreach ($packageType in $packageTypes) {
            _getSolutionPackFolder -SourcePath $packSource -PackageType $packageType | Out-Null
        }

        @{ Name = $solution.Name; PackageTypes = $packageTypes; Source = $packSource; Version = (Get-DataverseSolutionVersion -Path $packSource) }
    }

    # Start from an empty folder, so that zips from earlier builds, including those of solutions removed from the configuration, don't become build artefacts
    $outputRoot = Join-Path $PackagesDir 'powerplatform'
    foreach ($plan in $plans) {
        _assertSeparatePaths -Path $outputRoot -ProtectedPath $plan.Source -Message "The packages folder can't hold the source that the build packs for the solution '$($plan.Name)', because the build empties it before packing. Change 'PowerPlatformStagingDir' or the solution's 'SourcePath'."
    }
    if (Test-Path -LiteralPath $outputRoot) { Remove-Item -LiteralPath $outputRoot -Recurse -Force }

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
