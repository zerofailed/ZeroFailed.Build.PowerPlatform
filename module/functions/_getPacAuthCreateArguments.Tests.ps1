# <copyright file="_getPacAuthCreateArguments.Tests.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

BeforeAll {
    # sut
    . $PSCommandPath.Replace('.Tests.ps1', '.ps1')
}

Describe '_getPacAuthCreateArguments' {

    It 'should build the arguments for <mode>, with tenant <tenantId> and client <clientId>' -ForEach @(
        @{ Mode = 'DeviceCode'; TenantId = ''; ClientId = ''; Expected = 'auth create --name zf-build --deviceCode' }
        @{ Mode = 'DeviceCode'; TenantId = 'tenant-1'; ClientId = ''; Expected = 'auth create --name zf-build --deviceCode --tenant tenant-1' }
        @{ Mode = 'DeviceCode'; TenantId = 'tenant-1'; ClientId = 'client-1'; Expected = 'auth create --name zf-build --deviceCode --tenant tenant-1' }
        @{ Mode = 'Interactive'; TenantId = ''; ClientId = ''; Expected = 'auth create --name zf-build' }
        @{ Mode = 'Interactive'; TenantId = ''; ClientId = 'client-1'; Expected = 'auth create --name zf-build' }
        @{ Mode = 'GitHubFederated'; TenantId = 'tenant-1'; ClientId = 'client-1'; Expected = 'auth create --name zf-build --githubFederated --tenant tenant-1 --applicationId client-1' }
        @{ Mode = 'AzureDevOpsFederated'; TenantId = 'tenant-1'; ClientId = 'client-1'; Expected = 'auth create --name zf-build --azureDevOpsFederated --tenant tenant-1 --applicationId client-1' }
        @{ Mode = 'ManagedIdentity'; TenantId = ''; ClientId = ''; Expected = 'auth create --name zf-build --managedIdentity' }
        @{ Mode = 'ManagedIdentity'; TenantId = ''; ClientId = 'client-1'; Expected = 'auth create --name zf-build --managedIdentity --applicationId client-1' }
        @{ Mode = 'ManagedIdentity'; TenantId = 'tenant-1'; ClientId = 'client-1'; Expected = 'auth create --name zf-build --managedIdentity --applicationId client-1' }
    ) {
        (_getPacAuthCreateArguments -AuthMode $Mode -ProfileName 'zf-build' -TenantId $TenantId -ClientId $ClientId) -join ' ' | Should -BeExactly $Expected
    }

    It 'should return separate arguments, not one string' {
        $arguments = _getPacAuthCreateArguments -AuthMode GitHubFederated -ProfileName 'zf-build' -TenantId 'tenant-1' -ClientId 'client-1'

        $arguments.Count | Should -Be 9
    }

    It 'should accept a profile name of 30 characters' {
        { _getPacAuthCreateArguments -AuthMode DeviceCode -ProfileName ('a' * 30) } | Should -Not -Throw
    }

    It 'should throw for <description>' -ForEach @(
        @{ Description = 'a profile name longer than 30 characters'; Name = ('a' * 31) }
        @{ Description = 'an empty profile name'; Name = '' }
        @{ Description = 'a profile name of spaces'; Name = '  ' }
    ) {
        { _getPacAuthCreateArguments -AuthMode DeviceCode -ProfileName $Name } | Should -Throw "*must have from 1 to 30 characters. Set 'PowerPlatformAuthProfileName'."
    }

    It "should reject 'Existing' and 'Auto', which create no profile or aren't resolved" -ForEach @(
        @{ Mode = 'Existing' }
        @{ Mode = 'Auto' }
    ) {
        { _getPacAuthCreateArguments -AuthMode $Mode -ProfileName 'zf-build' } | Should -Throw
    }
}
