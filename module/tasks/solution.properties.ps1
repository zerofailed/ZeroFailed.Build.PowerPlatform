# <copyright file="solution.properties.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

. $PSScriptRoot/properties.helpers.ps1

# Synopsis: The solutions that the build processes. Each one is a hashtable with a 'Name', a 'SourcePath' (the folder that holds the unpacked solution, relative to the repository root) and, optionally, 'PackageTypes' (default @('Unmanaged')) and 'UniqueName' (the unique name in Dataverse, for 'exportSolution').
$PowerPlatformSolutions = @()

# Synopsis: The folder where the build puts a copy of each solution's source before it changes the copy, relative to the repository root. The build never changes the source in the repository.
$PowerPlatformStagingDir = property ZF_BUILD_PP_STAGING_DIR "_staging"

# Synopsis: When true, the 'setSolutionVersion' task doesn't stage the solutions or set their versions.
$SkipSolutionVersioning = _getBooleanProperty ZF_BUILD_PP_SKIP_SOLUTION_VERSIONING $false

# Synopsis: The solution version, as a scriptblock that returns a four-part version, or as a fixed string. The default uses GitVersion: Major.Minor.Patch.CommitsSinceVersionSource.
$SolutionVersionFormat = { "{0}.{1}.{2}.{3}" -f $GitVersion.Major, $GitVersion.Minor, $GitVersion.Patch, $GitVersion.CommitsSinceVersionSource }

# Synopsis: When true, the 'packSolutions' task doesn't pack the solutions.
$SkipSolutionPacking = _getBooleanProperty ZF_BUILD_PP_SKIP_SOLUTION_PACKING $false

# Synopsis: When true, a solution can list 'Managed' in its 'PackageTypes'. Packing a managed solution from source is off by default. A managed solution usually comes from an export from a Dataverse environment.
$EnableManagedSolutionPacking = _getBooleanProperty ZF_BUILD_PP_ENABLE_MANAGED_SOLUTION_PACKING $false
