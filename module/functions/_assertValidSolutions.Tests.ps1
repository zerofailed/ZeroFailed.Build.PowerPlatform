# <copyright file="_assertValidSolutions.Tests.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

BeforeAll {
    # sut
    . $PSCommandPath.Replace('.Tests.ps1', '.ps1')
}

Describe '_assertValidSolutions' {

    It 'should accept solutions with different names' {
        { _assertValidSolutions -Solutions @(@{ Name = 'Core'; SourcePath = 'a' }, @{ Name = 'Sales'; SourcePath = 'b' }) } | Should -Not -Throw
    }

    It 'should accept solutions defined as objects' {
        { _assertValidSolutions -Solutions @([pscustomobject]@{ Name = 'Core'; SourcePath = 'a' }) } | Should -Not -Throw
    }

    It 'should accept an empty list' {
        { _assertValidSolutions -Solutions @() } | Should -Not -Throw
    }

    It "should throw when a solution has no <missing>" -ForEach @(
        @{ Missing = 'Name'; Solution = @{ SourcePath = 'a' } }
        @{ Missing = 'SourcePath'; Solution = @{ Name = 'Core' } }
    ) {
        { _assertValidSolutions -Solutions @($Solution) } | Should -Throw "*must have a 'Name' and a 'SourcePath'*"
    }

    # The test names use a description, because a NUL character in a test name breaks Pester's NUnit report
    It "should throw for <description>, which isn't a plain folder name" -ForEach @(
        @{ Name = '.'; Description = "'.'" }
        @{ Name = '..'; Description = "'..'" }
        @{ Name = 'a/b'; Description = "'a/b'" }
        @{ Name = 'a\b'; Description = "'a\b'" }
        @{ Name = "a`0b"; Description = 'a name with a NUL character' }
        @{ Name = ' '; Description = 'a space' }
        @{ Name = 'Core '; Description = 'a name that ends with a space' }
        @{ Name = ' Core'; Description = 'a name that starts with a space' }
        @{ Name = 'Core.'; Description = "a name that ends with '.'" }
    ) {
        { _assertValidSolutions -Solutions @(@{ Name = $Name; SourcePath = 'a' }) } | Should -Throw "*isn't a valid folder name*"
    }

    It 'should throw for names that differ only in case, and list them' {
        { _assertValidSolutions -Solutions @(@{ Name = 'Core'; SourcePath = 'a' }, @{ Name = 'core'; SourcePath = 'b' }, @{ Name = 'Sales'; SourcePath = 'c' }) } |
            Should -Throw "*must have a different 'Name'. These names appear more than once: Core.*"
    }
}
