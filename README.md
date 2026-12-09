# ZeroFailed.Build.PowerPlatform

[![Build Status](https://github.com/zerofailed/ZeroFailed.Build.PowerPlatform/actions/workflows/build.yml/badge.svg)](https://github.com/zerofailed/ZeroFailed.Build.PowerPlatform/actions/workflows/build.yml)
[![License](https://img.shields.io/github/license/zerofailed/ZeroFailed.Build.PowerPlatform.svg)](https://github.com/zerofailed/ZeroFailed.Build.PowerPlatform/blob/main/LICENSE)

A [ZeroFailed](https://github.com/zerofailed/ZeroFailed) extension that provides build features for Microsoft Power Platform and Dataverse solutions.

> **Status:** under development. The feature groups below are complete, but the project hasn't released a version yet. The tasks that need a tenant have been tested only against mocks so far.

## Overview

| Component Type | Included | Notes |
| -------------- | -------- | ----- |
| Tasks          | yes      | |
| Functions      | yes      | |
| Processes      | no       | Designed to be compatible with the default process provided by the [ZeroFailed.Build.Common](https://github.com/zerofailed/ZeroFailed.Build.Common) extension |

For more information about the different component types, please refer to the [ZeroFailed documentation](https://github.com/zerofailed/ZeroFailed/blob/main/README.md#extensions).

This extension has the following feature groups. The [HELP page](./HELP.md) documents each one.

- Making sure that the Power Platform CLI is available
- Setting the solution version from the build version
- Packing a solution from source, unmanaged or managed
- Writing a deployment settings template and a manifest for each solution
- Signing in to Power Platform, for the tasks that need a tenant
- Running the Solution Checker, with configurable thresholds
- Exporting a solution from a development environment and unpacking it into source control

The diagram below shows where the main tasks run in the default build process from [ZeroFailed.Build.Common](https://github.com/zerofailed/ZeroFailed.Build.Common). `exportSolution` isn't in a stage: it runs only when you ask for it. The `connectPowerPlatform` task, which signs in, isn't shown. It runs just before `runSolutionChecker` and `exportSolution`, and only for them.

```mermaid
kanban
    init
        ensurePacCli[Make sure that pac is available]
    version
        setSolutionVersion[Set the version in a staged copy]
    build
        packSolutions[Pack each solution]
    test
    analysis
        runSolutionChecker[Run the Solution Checker, when switched on]
    package
        createDeploymentSettingsTemplate[Write the deployment settings template]
        writeSolutionManifest[Write the manifest]
    ondemand[on demand]
        exportSolution[Export and unpack into source]
```

[ZeroFailed.Deploy.PowerPlatform](https://github.com/zerofailed/ZeroFailed.Deploy.PowerPlatform) deploys the artefacts that this extension produces.

## Pre-requisites

Using the features in this extension requires:

- PowerShell 7.4 or later
- The [Power Platform CLI](https://learn.microsoft.com/power-platform/developer/cli/introduction) (`pac`), version 2.16.1 or later. The build installs it as a .NET global tool when it's missing. That needs the .NET SDK that the `pac` version targets: .NET 10 for version 2.16.1.

## Dependencies

Using this extension also installs the following ZeroFailed extensions.

| Extension                                                                        | Reference Type | Version          |
| -------------------------------------------------------------------------------- | -------------- | ---------------- |
| [ZeroFailed.Build.Common](https://github.com/zerofailed/ZeroFailed.Build.Common) | git            | `1.2` or later, before `2.0` |
| [ZeroFailed.DevOps.Common](https://github.com/zerofailed/ZeroFailed.DevOps.Common) | git      | The version that ZeroFailed.Build.Common needs |

## Getting started

Add the extension to the list of extensions in your build configuration, for example `.zf/config.ps1`. The project hasn't released a version yet, so reference its `main` branch:

```powershell
$zerofailedExtensions = @(
    @{
        Name = "ZeroFailed.Build.PowerPlatform"
        GitRepository = "https://github.com/zerofailed/ZeroFailed.Build.PowerPlatform"
        GitRef = "main"     # or a tag or commit, to pin a version
    }
)
```

Then list your solutions in `PowerPlatformSolutions`. `SourcePath` is the folder that holds the unpacked solution, relative to the repository root. It can be the folder that `pac solution init` or `pac solution clone` created, or a folder from `pac solution unpack`.

```powershell
# Load the tasks and process
. ZeroFailed.tasks -ZfPath $here/.zf

$PowerPlatformSolutions = @(
    @{
        Name = "ContosoProducts"
        SourcePath = "solutions/ContosoProducts"
    }
)

# Customise the build process
task . FullBuild
```

## Usage

For an end-to-end example, see the [sample repository](https://github.com/zerofailed/ZeroFailed.Sample.PowerPlatform). It builds a solution locally and in GitHub Actions.

### Building

`./build.ps1` runs the build process. It doesn't need a tenant. For each solution, the build:

1. Copies the source to `_staging/<Name>`, and sets the version there. The build never changes the source, so add `_staging/` to your `.gitignore`.
2. Packs the staged copy.
3. Writes the output to `<PackagesDir>/powerplatform/<Name>/`:
   - `<Name>_<Version>_Unmanaged.zip`: the solution.
   - `deploymentSettings.template.json`: the connection references and environment variables to set for each environment.
   - `manifest.json`: the solution's unique name, version and zip files, for the deployment to use.

### Running the Solution Checker

The Solution Checker is a Microsoft service, so it needs a sign-in. It's off by default. To switch it on, set `ZF_BUILD_PP_SKIP_SOLUTION_CHECKER` to `false`. The build then signs in through `connectPowerPlatform`, and fails when an issue is at or above `SolutionCheckerFailOnSeverity` (default `High`).

In GitHub Actions, the sign-in uses OIDC federated credentials. Give the job the permission `id-token: write`, and set `ZF_BUILD_PP_TENANT_ID` and `ZF_BUILD_PP_CLIENT_ID`. That sign-in doesn't choose an environment, so also set `ZF_BUILD_PP_SOLUTION_CHECKER_ENVIRONMENT_URL` to an environment where the service principal is an application user.

### Exporting from a development environment

To bring changes made in a development environment into source control, run:

```pwsh
$env:ZF_BUILD_PP_EXPORT_ENVIRONMENT_URL = "https://contoso-dev.crm.dynamics.com"
./build.ps1 exportSolution
```

On a local computer, the build asks you to sign in with a device code. It exports each solution, and by default replaces the unpacked solution with the export. That's the `SourcePath` folder, or its `src` folder for a project from `pac solution init`.

Then review the changes. Run `git status` as well as `git diff`, because `git diff` doesn't show new files. The [HELP page](./HELP.md#solution-export) explains the other export settings, and the temporary folders to add to `.gitignore`.

### Functions

The tasks use the following public functions, which you can also call yourself. Each one has a reference page in [docs/functions](./docs/functions/).

| Function | Description |
| -------- | ----------- |
| [`Get-DataverseSolutionVersion`](./docs/functions/Get-DataverseSolutionVersion.md) | Gets the version of an unpacked solution. |
| [`Set-DataverseSolutionVersion`](./docs/functions/Set-DataverseSolutionVersion.md) | Sets the version of an unpacked solution. |
| [`Invoke-DataverseSolutionPack`](./docs/functions/Invoke-DataverseSolutionPack.md) | Packs an unpacked solution into a zip file. |
| [`New-DataverseDeploymentSettingsTemplate`](./docs/functions/New-DataverseDeploymentSettingsTemplate.md) | Creates a deployment settings template for a solution zip file. |
| [`Invoke-DataverseSolutionChecker`](./docs/functions/Invoke-DataverseSolutionChecker.md) | Runs the Solution Checker on a solution zip file. |
| [`Test-SolutionCheckerResult`](./docs/functions/Test-SolutionCheckerResult.md) | Counts the Solution Checker's issues by severity, and tests them against thresholds. |
| [`Export-DataverseSolutionSource`](./docs/functions/Export-DataverseSolutionSource.md) | Exports a solution from an environment, and unpacks it into a source folder. |

## Building this extension

```pwsh
./build.ps1
```

This runs the build and the Pester tests, using [ZeroFailed.Build.PowerShell](https://github.com/zerofailed/ZeroFailed.Build.PowerShell).
