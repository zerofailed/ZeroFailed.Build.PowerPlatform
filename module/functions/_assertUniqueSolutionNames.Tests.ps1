# <copyright file="_assertUniqueSolutionNames.Tests.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

BeforeAll {
    # sut
    . $PSCommandPath.Replace('.Tests.ps1', '.ps1')
}

Describe '_assertUniqueSolutionNames' {

    It 'should accept solutions with different names' {
        { _assertUniqueSolutionNames -Solutions @(@{ Name = 'Core' }, @{ Name = 'Sales' }) } | Should -Not -Throw
    }

    It 'should accept an empty list' {
        { _assertUniqueSolutionNames -Solutions @() } | Should -Not -Throw
    }

    It 'should throw for names that differ only in case, and list them' {
        { _assertUniqueSolutionNames -Solutions @(@{ Name = 'Core' }, @{ Name = 'core' }, @{ Name = 'Sales' }) } |
            Should -Throw "*must have a different 'Name'. These names appear more than once: Core.*"
    }
}
