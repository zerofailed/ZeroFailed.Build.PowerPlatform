# <copyright file="_assertSeparatePaths.Tests.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

BeforeAll {
    # sut
    . $PSCommandPath.Replace('.Tests.ps1', '.ps1')
}

Describe '_assertSeparatePaths' {

    It "should accept separate folders, such as '<path>' and '<protectedPath>'" -ForEach @(
        @{ Path = '/repo/_staging/MySolution'; ProtectedPath = '/repo/solutions/MySolution' }
        @{ Path = '/repo/solutions/MySolution2'; ProtectedPath = '/repo/solutions/MySolution' }
    ) {
        { _assertSeparatePaths -Path $Path -ProtectedPath $ProtectedPath -Message 'Overlap.' } | Should -Not -Throw
    }

    It 'should accept a path inside the protected path, with AllowInsideProtectedPath' {
        { _assertSeparatePaths -Path '/repo/_staging' -ProtectedPath '/repo' -Message 'Overlap.' -AllowInsideProtectedPath } | Should -Not -Throw
    }

    It "should throw for '<path>' and '<protectedPath>', even with AllowInsideProtectedPath" -ForEach @(
        @{ Path = '/repo'; ProtectedPath = '/repo' }
        @{ Path = '/'; ProtectedPath = '/repo' }
    ) {
        { _assertSeparatePaths -Path $Path -ProtectedPath $ProtectedPath -Message 'Overlap.' -AllowInsideProtectedPath } | Should -Throw 'Overlap. The folders are*'
    }

    It "should throw for '<path>' and '<protectedPath>'" -ForEach @(
        @{ Path = '/repo/solutions/MySolution'; ProtectedPath = '/repo/solutions/MySolution/' }
        @{ Path = '/repo/solutions/../solutions/MySolution'; ProtectedPath = '/repo/solutions/MySolution' }
        @{ Path = '/repo'; ProtectedPath = '/repo/solutions/MySolution' }
        @{ Path = '/repo/solutions/MySolution/src'; ProtectedPath = '/repo/solutions/MySolution' }
    ) {
        { _assertSeparatePaths -Path $Path -ProtectedPath $ProtectedPath -Message 'Overlap.' } | Should -Throw 'Overlap. The folders are*'
    }
}
