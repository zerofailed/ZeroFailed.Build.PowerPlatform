# <copyright file="export.tasks.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

. $PSScriptRoot/export.properties.ps1

# Synopsis: Exports each solution from the environment in 'PowerPlatformExportEnvironmentUrl', and unpacks it into the solution's source folder. Runs only when you ask for it, for example with './build.ps1 exportSolution'.
task exportSolution {

    # Check the settings before 'connectPowerPlatform' signs in, so that a configuration mistake doesn't cost a sign-in
    if ($PowerPlatformSolutions.Count -eq 0) {
        throw "'PowerPlatformSolutions' has no solutions to export."
    }
    _assertValidSolutions -Solutions $PowerPlatformSolutions
    $environmentUrl = "$PowerPlatformExportEnvironmentUrl".Trim()
    if (!$environmentUrl) {
        throw "Set 'PowerPlatformExportEnvironmentUrl', or ZF_BUILD_PP_EXPORT_ENVIRONMENT_URL, to the URL of the environment to export from."
    }
    $packageType = @('Unmanaged', 'Both') | Where-Object { $_ -eq "$PowerPlatformExportPackageType".Trim() }
    if (!$packageType) {
        throw "'PowerPlatformExportPackageType' is '$PowerPlatformExportPackageType'. It must be Unmanaged or Both."
    }
    $include = @($PowerPlatformExportInclude | ForEach-Object { "$_" -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })

    $exports = @(foreach ($solution in $PowerPlatformSolutions) {
        if ($packageType -eq 'Unmanaged' -and 'Managed' -in @($solution.PackageTypes)) {
            throw "The solution '$($solution.Name)' lists the package type 'Managed', which needs a source unpacked as both package types. Set 'PowerPlatformExportPackageType' to Both."
        }
        $sourcePath = [IO.Path]::IsPathRooted($solution.SourcePath) ? $solution.SourcePath : (Join-Path $here $solution.SourcePath)
        _assertSeparatePaths -Path $sourcePath -ProtectedPath $here -AllowInsideProtectedPath -Message "The source of the solution '$($solution.Name)' can't be the repository root, or a folder that holds it, because the export can delete everything in it."

        # Use the configured unique name, or else the one in the current source, or else the solution's name
        $uniqueName = "$($solution.UniqueName)".Trim()
        if (!$uniqueName) {
            $solutionXmlPath = @('Other/Solution.xml', 'src/Other/Solution.xml') | ForEach-Object { Join-Path $sourcePath $_ } | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } | Select-Object -First 1
            $uniqueName = $solutionXmlPath ? ([xml](Get-Content -LiteralPath $solutionXmlPath -Raw)).ImportExportXml.SolutionManifest.UniqueName : $solution.Name
        }
        # Check the name and the folder of every solution before exporting any of them
        $null = _resolveSolutionExportTarget -SolutionName $uniqueName -SourcePath $sourcePath
        @{ Name = $solution.Name; UniqueName = $uniqueName; SourcePath = $sourcePath }
    })

    # An export can delete everything in its source folder, so no source can hold, or be inside, another
    for ($i = 0; $i -lt $exports.Count; $i++) {
        for ($j = $i + 1; $j -lt $exports.Count; $j++) {
            _assertSeparatePaths -Path $exports[$i].SourcePath -ProtectedPath $exports[$j].SourcePath -Message "The solutions '$($exports[$i].Name)' and '$($exports[$j].Name)' can't share a source folder, or have one inside the other."
        }
    }

    $script:PowerPlatformExportPlan = @{
        EnvironmentUrl = $environmentUrl
        PackageType = $packageType
        Include = $include
        Exports = $exports
    }
}, connectPowerPlatform, {

    $plan = $script:PowerPlatformExportPlan
    foreach ($export in $plan.Exports) {
        Write-Build Green "Exporting the solution '$($export.UniqueName)' from '$($plan.EnvironmentUrl)', as $($plan.PackageType)"
        $exportArguments = @{
            SolutionName = $export.UniqueName
            SourcePath = $export.SourcePath
            EnvironmentUrl = $plan.EnvironmentUrl
            PackageType = $plan.PackageType
            Include = $plan.Include
            Clean = $PowerPlatformExportCleanTarget
        }
        $folder = Export-DataverseSolutionSource @exportArguments
        Write-Build Green "Unpacked the solution '$($export.Name)' $(Get-DataverseSolutionVersion -Path $export.SourcePath) into '$($folder.FullName)'"
    }
}
