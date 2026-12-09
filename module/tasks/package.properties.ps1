# <copyright file="package.properties.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

. $PSScriptRoot/properties.helpers.ps1

# Synopsis: When true, the 'createDeploymentSettingsTemplate' task doesn't create the deployment settings templates.
$SkipDeploymentSettingsTemplate = _getBooleanProperty ZF_BUILD_PP_SKIP_DEPLOYMENT_SETTINGS_TEMPLATE $false

# Synopsis: When true, the 'writeSolutionManifest' task doesn't write the solution manifests.
$SkipSolutionManifest = _getBooleanProperty ZF_BUILD_PP_SKIP_SOLUTION_MANIFEST $false
