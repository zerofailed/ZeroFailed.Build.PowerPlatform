# <copyright file="auth.properties.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

# Synopsis: How the 'connectPowerPlatform' task signs 'pac' in: 'Auto', 'DeviceCode', 'Interactive', 'GitHubFederated', 'AzureDevOpsFederated', 'ManagedIdentity' or 'Existing'. 'Auto' uses federated credentials in GitHub Actions and Azure Pipelines, and device code sign-in on a local computer.
$PowerPlatformAuthMode = property ZF_BUILD_PP_AUTH_MODE "Auto"

# Synopsis: The ID of the Microsoft Entra tenant to sign in to. The federated modes need it.
$PowerPlatformTenantId = property ZF_BUILD_PP_TENANT_ID ""

# Synopsis: The application (client) ID of the service principal, or of a user-assigned managed identity. The federated modes need it. 'DeviceCode' and 'Interactive' don't use it.
$PowerPlatformClientId = property ZF_BUILD_PP_CLIENT_ID ""

# Synopsis: The name of the 'pac' authentication profile that the 'connectPowerPlatform' task creates. From 1 to 30 characters.
$PowerPlatformAuthProfileName = property ZF_BUILD_PP_AUTH_PROFILE_NAME "zf-build"
