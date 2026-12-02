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

<!-- END_GENERATED_HELP -->
