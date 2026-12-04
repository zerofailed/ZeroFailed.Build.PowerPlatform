# <copyright file="solution.properties.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

# Synopsis: The solutions that the build processes. Each one is a hashtable with a 'Name' and a 'SourcePath': the folder that holds the unpacked solution, relative to the repository root.
$PowerPlatformSolutions = @()

# Synopsis: The folder where the build puts a copy of each solution's source before it changes the copy, relative to the repository root. The build never changes the source in the repository.
$PowerPlatformStagingDir = property ZF_BUILD_PP_STAGING_DIR "_staging"

# Synopsis: When true, the 'setSolutionVersion' task doesn't stage the solutions or set their versions.
$SkipSolutionVersioning = [Convert]::ToBoolean((property ZF_BUILD_PP_SKIP_SOLUTION_VERSIONING $false))

# Synopsis: The solution version, as a scriptblock that returns a four-part version, or as a fixed string. The default uses GitVersion: Major.Minor.Patch.CommitsSinceVersionSource.
$SolutionVersionFormat = { "{0}.{1}.{2}.{3}" -f $GitVersion.Major, $GitVersion.Minor, $GitVersion.Patch, $GitVersion.CommitsSinceVersionSource }
