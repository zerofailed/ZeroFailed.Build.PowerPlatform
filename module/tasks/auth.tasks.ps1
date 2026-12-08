# <copyright file="auth.tasks.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

. $PSScriptRoot/auth.properties.ps1

# Synopsis: Signs 'pac' in to Microsoft Entra, with the mode in 'PowerPlatformAuthMode'. It doesn't run in a stage of its own. Tasks that need a tenant list it as a dependency, so it runs only when one of them runs.
task connectPowerPlatform ensurePacCli,{

    $mode = _resolvePowerPlatformAuthMode -AuthMode "$PowerPlatformAuthMode".Trim() -TenantId $PowerPlatformTenantId -ClientId $PowerPlatformClientId

    if ($mode -eq 'Existing') {
        # Count the profile rows, such as '[1]   *   UNIVERSAL ...', because 'pac' translates its other messages
        $profiles = @(_invokePac auth, list -PassThru) -match '^\s*\[\d+\]'
        if (!$profiles) {
            throw "'PowerPlatformAuthMode' is 'Existing', but 'pac' has no authentication profile. Sign in with 'pac auth create' before the build, or choose another mode."
        }
        Write-Build Green "Using the active 'pac' authentication profile, because 'PowerPlatformAuthMode' is 'Existing'"
    }
    else {
        # Check the settings before changing any profile. Then sign in afresh, so that the profile always has the configured tenant and identity.
        $arguments = _getPacAuthCreateArguments -AuthMode $mode -ProfileName $PowerPlatformAuthProfileName -TenantId $PowerPlatformTenantId -ClientId $PowerPlatformClientId
        _removePacAuthProfile -Name $PowerPlatformAuthProfileName
        _invokePac $arguments
        Write-Build Green "Signed 'pac' in with the auth mode '$mode', as the profile '$PowerPlatformAuthProfileName'"
    }

    $script:PowerPlatformResolvedAuthMode = $mode
}
