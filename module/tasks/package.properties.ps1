# <copyright file="package.properties.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

# Synopsis: When true, the 'createDeploymentSettingsTemplate' task doesn't create the deployment settings templates.
$SkipDeploymentSettingsTemplate = [Convert]::ToBoolean((property ZF_BUILD_PP_SKIP_DEPLOYMENT_SETTINGS_TEMPLATE $false))

# Synopsis: When true, the 'writeSolutionManifest' task doesn't write the solution manifests.
$SkipSolutionManifest = [Convert]::ToBoolean((property ZF_BUILD_PP_SKIP_SOLUTION_MANIFEST $false))
