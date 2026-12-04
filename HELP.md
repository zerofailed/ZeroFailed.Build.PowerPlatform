ZeroFailed.Build.PowerPlatform - Reference Sheet

<!-- START_GENERATED_HELP -->

## Power Platform CLI

This group makes sure that the [Power Platform CLI](https://learn.microsoft.com/power-platform/developer/cli/introduction) (`pac`) is available to the build. The other features in this extension use it.

If `pac` isn't on the PATH, the `ensurePacCli` task installs it as a .NET global tool (`Microsoft.PowerApps.CLI.Tool`). It doesn't update a `pac` that is already installed, but fails the build if that version is older than `PacCliMinimumVersion`.

### Properties

| Name                   | Default Value | ENV Override                          | Description                                                                                                  |
| ---------------------- | ------------- | ------------------------------------- | ------------------------------------------------------------------------------------------------------------ |
| `SkipEnsurePacCli`     | $false        | `ZF_BUILD_PP_SKIP_ENSURE_PAC_CLI`     | When true, the `ensurePacCli` task doesn't check for, or install, the Power Platform CLI.                     |
| `PacCliMinimumVersion` | "2.16.1"      | `ZF_BUILD_PP_PAC_CLI_MINIMUM_VERSION` | The oldest version of the Power Platform CLI that the build accepts. The build fails if the installed version is older. |
| `PacCliVersion`        | ""            | `ZF_BUILD_PP_PAC_CLI_VERSION`         | The version of the Power Platform CLI to install when it isn't already installed. When empty, the latest version is installed. |

### Tasks

| Name           | Description                                                                                             |
| -------------- | ------------------------------------------------------------------------------------------------------- |
| `ensurePacCli` | Checks that the Power Platform CLI is installed and at the minimum version, and installs it when it's missing. Runs in the `Init` stage. |

## Solution versioning

This group sets the version of each solution from the build version. The build never changes the solution source in the repository. Instead, the `setSolutionVersion` task copies each solution's source to a staging folder, and sets the version in the copy. Later build steps work from the staged copy.

By default, the version comes from GitVersion, in the form `Major.Minor.Patch.CommitsSinceVersionSource`. For example, GitVersion `1.2.3+45` gives the solution version `1.2.3.45`.

### Properties

| Name                      | Default Value                                         | ENV Override                           | Description |
| ------------------------- | ----------------------------------------------------- | -------------------------------------- | ----------- |
| `PowerPlatformSolutions`  | @()                                                   |                                        | The solutions that the build processes. See [note below](#powerplatformsolutions) for the syntax. |
| `PowerPlatformStagingDir` | "_staging"                                            | `ZF_BUILD_PP_STAGING_DIR`              | The folder for the staged copies, relative to the repository root. Each solution gets a subfolder with its name. |
| `SkipSolutionVersioning`  | $false                                                | `ZF_BUILD_PP_SKIP_SOLUTION_VERSIONING` | When true, the `setSolutionVersion` task doesn't stage the solutions or set their versions. |
| `SolutionVersionFormat`   | { Major.Minor.Patch.CommitsSinceVersionSource }       |                                        | The solution version, as a scriptblock or a fixed string. See [note below](#solutionversionformat). |

#### PowerPlatformSolutions

Each solution is a hashtable with these keys:

- `Name`: the name of the solution, which also names its staging subfolder.
- `SourcePath`: the folder that holds the unpacked solution, relative to the repository root.

```powershell
$PowerPlatformSolutions = @(
    @{
        Name = "Products"
        SourcePath = "solutions/Products"
    }
)
```

The source folder can come from `pac solution unpack`, with the file `Other/Solution.xml`. It can also come from `pac solution init` or `pac solution clone`, with the file `src/Other/Solution.xml`.

#### SolutionVersionFormat

The scriptblock runs after GitVersion, so it can read the `$GitVersion` hashtable. It must return a version with four parts. Each part must be a whole number from 0 to 2147483647, because Dataverse reads a solution version as a `System.Version` from .NET. The build fails before it changes any file if the version doesn't meet these rules.

```powershell
# Use the build date in the third part, for example 1.2.20261202.45
$SolutionVersionFormat = { "{0}.{1}.{2:yyyyMMdd}.{3}" -f $GitVersion.Major, $GitVersion.Minor, (Get-Date), $GitVersion.CommitsSinceVersionSource }
```

A date and time in one part, such as `202612021530`, is larger than 2147483647. Dataverse rejects it, so the build does too.

### Tasks

| Name                 | Description |
| -------------------- | ----------- |
| `setSolutionVersion` | Copies each solution's source to the staging folder, and sets the solution version in the copy. Runs in the `Version` stage, after GitVersion. |

### Functions

| Name                                                                     | Description |
| ------------------------------------------------------------------------ | ----------- |
| [`Get-DataverseSolutionVersion`](docs/functions/Get-DataverseSolutionVersion.md) | Gets the version of an unpacked solution. |
| [`Set-DataverseSolutionVersion`](docs/functions/Set-DataverseSolutionVersion.md) | Sets the version of an unpacked solution, and checks the limits on each part. Supports `-WhatIf`. |

<!-- END_GENERATED_HELP -->
