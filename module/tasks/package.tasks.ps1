# <copyright file="package.tasks.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

. $PSScriptRoot/package.properties.ps1

# Synopsis: Creates a deployment settings template for each packed solution, in '<PackagesDir>/powerplatform/<Name>/deploymentSettings.template.json'.
task createDeploymentSettingsTemplate -If { !$SkipDeploymentSettingsTemplate -and !$SkipSolutionPacking -and $PowerPlatformSolutions.Count -gt 0 } -After PackageCore {

    $script:PowerPlatformDeploymentSettingsTemplates = @{}
    if (!$script:PowerPlatformSolutionPackages) {
        Write-Warning "No solutions were packed in this build, so there are no deployment settings templates to create. The 'packSolutions' task runs in the 'Build' stage."
        return
    }

    foreach ($solutionPackages in ($script:PowerPlatformSolutionPackages | Group-Object { $_.Name })) {
        # Every package type has the same environment variables and connection references. Prefer the unmanaged zip.
        $package = $solutionPackages.Group | Sort-Object { $_.PackageType -ne 'Unmanaged' } | Select-Object -First 1
        $templatePath = Join-Path (Split-Path $package.Path -Parent) 'deploymentSettings.template.json'
        $template = New-DataverseDeploymentSettingsTemplate -SolutionZipPath $package.Path -OutputPath $templatePath
        $script:PowerPlatformDeploymentSettingsTemplates[$package.Name] = $template.FullName
        Write-Build Green "Created the deployment settings template for the solution '$($package.Name)', in '$($template.FullName)'"
    }
}

# Synopsis: Writes a manifest for each packed solution, in '<PackagesDir>/powerplatform/<Name>/manifest.json'. The manifest lists the solution's zip files and its deployment settings template.
task writeSolutionManifest -If { !$SkipSolutionManifest -and !$SkipSolutionPacking -and $PowerPlatformSolutions.Count -gt 0 } -After PackageCore createDeploymentSettingsTemplate,{

    if (!$script:PowerPlatformSolutionPackages) {
        Write-Warning "No solutions were packed in this build, so there are no solution manifests to write. The 'packSolutions' task runs in the 'Build' stage."
        return
    }

    foreach ($solutionPackages in ($script:PowerPlatformSolutionPackages | Group-Object { $_.Name })) {
        $name = $solutionPackages.Name
        $folder = Split-Path $solutionPackages.Group[0].Path -Parent

        # Read each zip file, so that the manifest describes the files as they are
        $packages = @(foreach ($package in $solutionPackages.Group) {
            $zip = _readSolutionZipManifest -Path $package.Path
            if ($zip.Version -ne [version]$package.Version) {
                throw "The zip file '$($package.Path)' has the version $($zip.Version), but the build packed the solution '$name' as $($package.Version)."
            }
            if ($zip.Managed -ne ($package.PackageType -eq 'Managed')) {
                throw "The zip file '$($package.Path)' doesn't hold a $($package.PackageType.ToLower()) solution, but the build packed it as $($package.PackageType)."
            }
            @{ Zip = $zip; Package = $package }
        })
        # Dataverse ignores case in unique names
        $uniqueNames = @($packages.Zip.UniqueName | Sort-Object -Unique)
        if ($uniqueNames.Count -ne 1) {
            throw "The zip files of the solution '$name' have different unique names: $($uniqueNames -join ', ')."
        }

        # Paths are relative to the manifest's folder, so that the manifest still works after the artefact moves
        $templatePath = $script:PowerPlatformDeploymentSettingsTemplates ? $script:PowerPlatformDeploymentSettingsTemplates[$name] : $null
        $manifest = [ordered]@{
            schemaVersion = 1
            name = $name
            uniqueName = $uniqueNames[0]
            version = $packages[0].Package.Version
            packages = @($packages | ForEach-Object {
                [ordered]@{
                    packageType = $_.Package.PackageType
                    path = Split-Path $_.Package.Path -Leaf
                }
            })
            deploymentSettingsTemplate = $templatePath ? (Split-Path $templatePath -Leaf) : $null
        }

        $manifestPath = Join-Path $folder 'manifest.json'
        [IO.File]::WriteAllText($manifestPath, ($manifest | ConvertTo-Json -Depth 5) + "`n", [Text.UTF8Encoding]::new($false))
        Write-Build Green "Wrote the manifest for the solution '$name' $($manifest.version), in '$manifestPath'"
    }
}
