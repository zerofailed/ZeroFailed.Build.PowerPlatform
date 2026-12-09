# <copyright file="export.properties.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

. $PSScriptRoot/properties.helpers.ps1

# Synopsis: The URL or ID of the Dataverse environment that the 'exportSolution' task exports from, usually the development environment. The task needs it.
$PowerPlatformExportEnvironmentUrl = property ZF_BUILD_PP_EXPORT_ENVIRONMENT_URL ""

# Synopsis: The package types that the 'exportSolution' task unpacks into the source: 'Unmanaged' or 'Both'. A solution that lists 'Managed' in its 'PackageTypes' needs 'Both'.
$PowerPlatformExportPackageType = property ZF_BUILD_PP_EXPORT_PACKAGE_TYPE "Unmanaged"

# Synopsis: When true, the 'exportSolution' task replaces each solution's source folder with the export, so that deleted components disappear from the source. When false, it only adds and replaces files.
$PowerPlatformExportCleanTarget = _getBooleanProperty ZF_BUILD_PP_EXPORT_CLEAN_TARGET $true

# Synopsis: The solution settings to include in the export, such as 'autonumbering' or 'calendar'. A list, or one string of values separated by commas.
$PowerPlatformExportInclude = property ZF_BUILD_PP_EXPORT_INCLUDE @()
