ZeroFailed.Build.PowerPlatform - Reference Sheet

<!-- START_GENERATED_HELP -->

## Setting properties

You can set each property in the tables below in the build script. Most also have an environment variable, in the "ENV Override" column.

For a property whose default is `$true` or `$false`, the environment variable takes `true`, `1`, `yes` or `on` for true. It takes `false`, `0`, `no` or `off` for false. Case doesn't matter. An empty value gives the default. Any other value stops the build with an error that names the variable.

In the build script, set these properties to `$true` or `$false`. PowerShell treats any text that isn't empty as true, so a value such as `'false'` would count as true.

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
| `PowerPlatformStagingDir` | "_staging"                                            | `ZF_BUILD_PP_STAGING_DIR`              | The folder for the staged copies, relative to the repository root. Each solution gets a subfolder with its name. The folder can't be the repository root, or a folder that holds it. A staged copy can't be the same folder as any solution's source, or contain it, or be inside it. |
| `SkipSolutionVersioning`  | $false                                                | `ZF_BUILD_PP_SKIP_SOLUTION_VERSIONING` | When true, the `setSolutionVersion` task doesn't stage the solutions or set their versions. |
| `SolutionVersionFormat`   | { Major.Minor.Patch.CommitsSinceVersionSource }       |                                        | The solution version, as a scriptblock or a fixed string. See [note below](#solutionversionformat). |

#### PowerPlatformSolutions

Each solution is a hashtable with these keys:

- `Name`: the name of the solution, which also names its staging and packages subfolders. Each solution must have a different name, and the name must be a plain folder name: not `.` or `..`, without `/` or `\`, and without a space at the start or end or a `.` at the end.
- `SourcePath`: the folder that holds the unpacked solution, relative to the repository root.
- `PackageTypes` (optional): the package types that the `packSolutions` task creates. See [Solution packing](#solution-packing). The default is `@('Unmanaged')`.
- `UniqueName` (optional): the solution's unique name in Dataverse, which the `exportSolution` task exports. It holds only letters, digits and underscores. See [Solution export](#solution-export).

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

## Solution packing

This group packs each solution into a solution zip file, with `pac solution pack`. The `packSolutions` task packs the staged copy that `setSolutionVersion` created, so the zip file has the build version. When `setSolutionVersion` doesn't run, the task packs the source in the repository.

Each zip file goes in `<PackagesDir>/powerplatform/<Name>`, named `<Name>_<Version>_<PackageType>.zip`. For example: `_packages/powerplatform/Products/Products_1.2.3.45_Unmanaged.zip`. Before it packs, the task checks every solution, then empties `<PackagesDir>/powerplatform`, so no zip files from earlier builds remain. Later tasks can read the list of zip files from `$PowerPlatformSolutionPackages`.

### Properties

| Name                           | Default Value | ENV Override                                  | Description |
| ------------------------------ | ------------- | --------------------------------------------- | ----------- |
| `SkipSolutionPacking`          | $false        | `ZF_BUILD_PP_SKIP_SOLUTION_PACKING`           | When true, the `packSolutions` task doesn't pack the solutions. |
| `EnableManagedSolutionPacking` | $false        | `ZF_BUILD_PP_ENABLE_MANAGED_SOLUTION_PACKING` | When true, a solution can list `Managed` in its `PackageTypes`. See [note below](#managed-packages). |

The `PackageTypes` key in [`PowerPlatformSolutions`](#powerplatformsolutions) sets the package types for each solution. The task packs each type once, whatever its case or how often it's listed:

```powershell
$PowerPlatformSolutions = @(
    @{
        Name = "Products"
        SourcePath = "solutions/Products"
        PackageTypes = @("Unmanaged", "Managed")
    }
)
```

#### Managed packages

Packing a managed solution from source is off by default. A managed solution usually comes from an export from a Dataverse environment. To pack one from source, set `EnableManagedSolutionPacking` to true.

You must also unpack the source with `--packagetype Both`. The `Managed` element in `Solution.xml` records the package types that the source holds: 0 for unmanaged only, 1 for managed only, and 2 for both. A project from `pac solution init` has the value 2. When the source can't produce a package type, the build fails before it runs `pac`.

### Tasks

| Name            | Description |
| --------------- | ----------- |
| `packSolutions` | Packs each solution into a zip file for each of its package types. Runs in the `Build` stage. |

### Functions

| Name                                                                             | Description |
| -------------------------------------------------------------------------------- | ----------- |
| [`Invoke-DataverseSolutionPack`](docs/functions/Invoke-DataverseSolutionPack.md) | Packs an unpacked solution into a zip file, as unmanaged or managed. Checks first that the source can produce that package type. |

## Deployment settings and manifest

This group adds two files to each solution's folder in `<PackagesDir>/powerplatform/<Name>`, next to its zip files. They run in the `Package` stage, after the `Build` stage packs the solutions.

- `deploymentSettings.template.json` lists the solution's environment variables and connection references, with empty values. It comes from `pac solution create-settings`, which doesn't need a connection to Dataverse. Each target environment needs its own copy, with the values for that environment. The deployment then passes that copy to the solution import.
- `manifest.json` describes the solution and its files, so that a deployment can use the build artefact without the build's configuration.

The manifest has this form:

```json
{
  "schemaVersion": 1,
  "name": "Products",
  "uniqueName": "contoso_Products",
  "version": "1.2.3.45",
  "packages": [
    {
      "packageType": "Unmanaged",
      "path": "Products_1.2.3.45_Unmanaged.zip"
    }
  ],
  "deploymentSettingsTemplate": "deploymentSettings.template.json"
}
```

- `name` is the solution's `Name` in [`PowerPlatformSolutions`](#powerplatformsolutions).
- `uniqueName` is the solution's unique name in Dataverse, from the zip file.
- The paths are relative to the manifest's folder, so the manifest still works after the artefact moves.
- `deploymentSettingsTemplate` is null when the `createDeploymentSettingsTemplate` task doesn't run.

Before it writes a manifest, the task reads each zip file. It fails the build if a zip file's version or package type differs from what the build packed. It also fails if the zip files of one solution have different unique names.

When `SkipSolutionPacking` is true, neither task runs. When the `Build` stage doesn't run, for example with `./build.ps1 Package`, the build packs no solutions. Both tasks then write a warning and create no files.

### Properties

| Name                             | Default Value | ENV Override                                    | Description |
| -------------------------------- | ------------- | ----------------------------------------------- | ----------- |
| `SkipDeploymentSettingsTemplate` | $false        | `ZF_BUILD_PP_SKIP_DEPLOYMENT_SETTINGS_TEMPLATE` | When true, the `createDeploymentSettingsTemplate` task doesn't create the deployment settings templates. |
| `SkipSolutionManifest`           | $false        | `ZF_BUILD_PP_SKIP_SOLUTION_MANIFEST`            | When true, the `writeSolutionManifest` task doesn't write the solution manifests. |

### Tasks

| Name                               | Description |
| ---------------------------------- | ----------- |
| `createDeploymentSettingsTemplate` | Creates a deployment settings template for each packed solution, from its unmanaged zip file when it has one. Runs in the `Package` stage. |
| `writeSolutionManifest`            | Writes a manifest for each packed solution. Runs in the `Package` stage, after `createDeploymentSettingsTemplate`. |

### Functions

| Name                                                                                                     | Description |
| -------------------------------------------------------------------------------------------------------- | ----------- |
| [`New-DataverseDeploymentSettingsTemplate`](docs/functions/New-DataverseDeploymentSettingsTemplate.md) | Creates a deployment settings template from a solution zip file. |

## Signing in

This group signs the Power Platform CLI in to Microsoft Entra, for the tasks that need a Dataverse environment. The `connectPowerPlatform` task doesn't run in a stage of its own. Tasks that need a tenant list it as a dependency. A build that only versions and packs solutions never signs in.

The task signs in with a named `pac` authentication profile, `zf-build` by default. `PowerPlatformAuthMode` sets how it signs in:

| Mode                   | Signs in as     | Use it                                       | Needs |
| ---------------------- | --------------- | -------------------------------------------- | ----- |
| `Auto`                 | Depends on where the build runs | Anywhere: see below          | |
| `DeviceCode`           | A person        | On a local computer, including a dev container without a browser | |
| `Interactive`          | A person        | On a local computer with a browser           | |
| `GitHubFederated`      | An application  | In GitHub Actions, with OIDC federated credentials | `PowerPlatformTenantId`, `PowerPlatformClientId` |
| `AzureDevOpsFederated` | An application  | In Azure Pipelines, with workload identity federation | `PowerPlatformTenantId`, `PowerPlatformClientId` |
| `ManagedIdentity`      | An application  | On an Azure resource with a managed identity | `PowerPlatformClientId` for a user-assigned identity |
| `Existing`             | Whoever signed in | When you signed `pac` in before the build | |

`Auto` chooses the mode from where the build runs:

- In GitHub Actions, it chooses `GitHubFederated`.
- In Azure Pipelines, it chooses `AzureDevOpsFederated`.
- In another CI system, the build fails. A sign-in that needs a person can't work there, so set the mode instead. `Auto` recognises a CI system when `CI` is `true` or `1`. It also recognises the variables of Jenkins, TeamCity, Buildkite and AWS CodeBuild. Other CI systems must set the mode. Otherwise, the build waits for a device code sign-in.
- On a local computer, it chooses `DeviceCode`.

The federated modes need a way to request an OIDC token, however they're chosen. The task checks for it before it calls `pac`:

- In GitHub Actions, give the job the permission `id-token: write`. This sets `ACTIONS_ID_TOKEN_REQUEST_URL` and `ACTIONS_ID_TOKEN_REQUEST_TOKEN`.
- In Azure Pipelines, set `PAC_ADO_ID_TOKEN_REQUEST_URL` and `PAC_ADO_ID_TOKEN_REQUEST_TOKEN` in the pipeline step, from a service connection that uses workload identity federation.

Each time it runs, the task deletes the profile and signs in again. The profile then always has the configured tenant and identity. If the sign-in fails, the profile is gone, and `pac` makes another of your profiles active. On a local computer, that means a new device code each time. To sign in once and reuse the sign-in, run `pac auth create` yourself, and set `PowerPlatformAuthMode` to `Existing`. The task then checks that `pac` has a profile, and uses the active one.

`pac` keeps its profiles, and the choice of active profile, for each operating system user. Two builds that run at the same time as one user can replace each other's sign-in. This can happen on a self-hosted agent. Run them as different users, or one at a time.

### Properties

| Name                           | Default Value | ENV Override                    | Description |
| ------------------------------ | ------------- | ------------------------------- | ----------- |
| `PowerPlatformAuthMode`        | "Auto"        | `ZF_BUILD_PP_AUTH_MODE`         | How the `connectPowerPlatform` task signs `pac` in. See the table above. |
| `PowerPlatformTenantId`        | ""            | `ZF_BUILD_PP_TENANT_ID`         | The ID of the Microsoft Entra tenant to sign in to. |
| `PowerPlatformClientId`        | ""            | `ZF_BUILD_PP_CLIENT_ID`         | The application (client) ID of the service principal, or of a user-assigned managed identity. `DeviceCode` and `Interactive` don't use it. |
| `PowerPlatformAuthProfileName` | "zf-build"    | `ZF_BUILD_PP_AUTH_PROFILE_NAME` | The name of the `pac` authentication profile that the task creates. From 1 to 30 characters. |

### Tasks

| Name                   | Description |
| ---------------------- | ----------- |
| `connectPowerPlatform` | Signs `pac` in with the configured mode, after `ensurePacCli`. Runs only as a dependency of a task that needs a tenant, such as `runSolutionChecker` or `exportSolution`. |

## Solution Checker

This group runs the [Solution Checker](https://learn.microsoft.com/power-apps/maker/data-platform/use-powerapps-checker) on each packed solution. It fails the build when the results exceed the thresholds. The checker is a Microsoft service, so it needs a sign-in to a tenant. For that reason, the `runSolutionChecker` task is off by default. To switch it on, set `SkipSolutionChecker`, or `ZF_BUILD_PP_SKIP_SOLUTION_CHECKER`, to false.

The task runs in the `Analysis` stage. For each solution, it does the following:

1. It uploads one zip file to the service, with `pac solution check`. It uses the unmanaged zip when the solution has one, because every package type has the same components.
2. It writes the results to `<PackagesDir>/solutionchecker/<Name>`. The service returns them as zip files that hold [SARIF](https://sarifweb.azurewebsites.net/) files. The task extracts each zip file into a folder of the same name.
3. It counts the issues by severity, and tests them against two thresholds:
   - `SolutionCheckerFailOnSeverity`: an issue has this severity or a higher one. The severities, from the highest, are Critical, High, Medium, Low and Informational.
   - `SolutionCheckerMaxIssues`: the solution has more issues, of any severity, than this number.

The task checks every solution before it fails the build. The build log gives the number of issues of each severity, and lists each issue at or above `SolutionCheckerFailOnSeverity`. When a solution has more issues than `SolutionCheckerMaxIssues`, the log lists all of them. The task doesn't count suppressed results, or results that aren't failures.

`pac` reads the path of each zip file as a pattern. The path therefore can't contain the characters `*`, `?`, `[`, `]`, `{` or `}`.

Before it signs in, the task checks its settings. It runs `connectPowerPlatform` only when the settings are valid, so a configuration mistake doesn't cost a sign-in. See [Signing in](#signing-in) above.

When `SkipSolutionPacking` is true, the task doesn't run. When the `Build` stage doesn't run, for example with `./build.ps1 Analysis`, the build packs no solutions. The task then writes a warning, and doesn't sign in.

To change the severity of a rule, give a JSON file in `SolutionCheckerRuleOverridesPath`, for example:

```json
[
  { "Id": "meta-remove-dup-reg", "OverrideLevel": "Medium" }
]
```

### Properties

| Name                               | Default Value      | ENV Override                                      | Description |
| ---------------------------------- | ------------------ | ------------------------------------------------- | ----------- |
| `SkipSolutionChecker`              | $true              | `ZF_BUILD_PP_SKIP_SOLUTION_CHECKER`               | When true, the `runSolutionChecker` task doesn't run. |
| `SolutionCheckerEnvironmentUrl`    | ""                 | `ZF_BUILD_PP_SOLUTION_CHECKER_ENVIRONMENT_URL`    | The URL or ID of the Dataverse environment that `pac` uses to reach the service. When empty, `pac` uses the environment of the active authentication profile. |
| `SolutionCheckerRuleSet`           | "Solution Checker" | `ZF_BUILD_PP_SOLUTION_CHECKER_RULE_SET`           | The rule set to check against: `Solution Checker`, `AppSource Certification`, or the ID of a rule set. |
| `SolutionCheckerGeo`               | ""                 | `ZF_BUILD_PP_SOLUTION_CHECKER_GEO`                | The geography of the service, for example `Europe` or `UnitedKingdom`. When empty, `pac` chooses it. |
| `SolutionCheckerFailOnSeverity`    | "High"             | `ZF_BUILD_PP_SOLUTION_CHECKER_FAIL_ON_SEVERITY`   | The lowest severity that fails the build: `Critical`, `High`, `Medium`, `Low` or `Informational`. `None` never fails the build because of a severity. |
| `SolutionCheckerMaxIssues`         | ""                 | `ZF_BUILD_PP_SOLUTION_CHECKER_MAX_ISSUES`         | The most issues, of any severity, that a solution can have before the build fails. When empty, there is no limit. |
| `SolutionCheckerRuleOverridesPath` | ""                 | `ZF_BUILD_PP_SOLUTION_CHECKER_RULE_OVERRIDES_PATH` | The path of a JSON file that changes the severity of rules. A relative path is relative to the repository root. |
| `SolutionCheckerExcludedFiles`     | @()                | `ZF_BUILD_PP_SOLUTION_CHECKER_EXCLUDED_FILES`     | Files in each solution for the service to skip. A list, or one string of values separated by commas. |

### Tasks

| Name                 | Description |
| -------------------- | ----------- |
| `runSolutionChecker` | Runs the Solution Checker on each packed solution, after `connectPowerPlatform`, and fails the build when the results exceed the thresholds. Runs in the `Analysis` stage. Off by default. |

### Functions

| Name                                                                                     | Description |
| ---------------------------------------------------------------------------------------- | ----------- |
| [`Invoke-DataverseSolutionChecker`](docs/functions/Invoke-DataverseSolutionChecker.md) | Runs the Solution Checker on a solution zip file, and returns the SARIF files that hold its results. |
| [`Test-SolutionCheckerResult`](docs/functions/Test-SolutionCheckerResult.md)           | Counts the issues in SARIF files by severity, and tests them against thresholds. |

## Solution export

This group exports each solution from a Dataverse environment, usually the development one. It unpacks the export into the solution's source folder. You then review the changes and commit them. The `exportSolution` task doesn't run in a build stage. It runs only when you ask for it, for example with `./build.ps1 exportSolution`.

First, the task checks its settings and every solution's source folder. Then it signs in through `connectPowerPlatform`, and exports each solution in [`PowerPlatformSolutions`](#powerplatformsolutions). It finds each solution's unique name in this order:

1. The solution's `UniqueName`.
2. The unique name in the solution's current source.
3. The solution's `Name`.

For each solution, the task does the following:

1. It runs `pac solution export`, and `pac solution unpack`, into a temporary folder. It doesn't change the source if either step fails.
2. It checks that the export has the expected unique name.
3. It copies the unpacked files into the source folder. When `PowerPlatformExportCleanTarget` is true, the default, it replaces the folder. Components that someone deleted in the environment then disappear from the source. The task writes a warning that names each top-level item it removes. It copies the files to a folder next to the source folder first. A failed copy then leaves the source as it was. `pac solution unpack` doesn't delete files itself on every operating system, so the task does the cleaning.

The source folder is the solution's `SourcePath`, or its `src` folder for a project from `pac solution init`. It must be empty or not exist, or hold an unpacked copy of the same solution. The task refuses another folder, so that an export can't replace one solution with another. Keep other files, such as a README, outside it.

The temporary folders next to a source folder are named `.<folder>.zf-new-<id>` and `.<folder>.zf-old-<id>`. The task deletes them when it finishes. An interrupted run can leave them behind. The next export deletes the `zf-new` folders. It warns about the `zf-old` folders, because one of them can hold the only copy of the source. To keep them out of commits, add `.*.zf-new-*/` and `.*.zf-old-*/` to `.gitignore`.

The exported `Solution.xml` has the version from the environment. The build doesn't use that version: the `setSolutionVersion` task sets the version in a staged copy.

To pack a managed solution from the source, set `PowerPlatformExportPackageType` to `Both`. The task then exports the solution as unmanaged and as managed, and unpacks both into one source. The task fails when a solution lists `Managed` in its `PackageTypes` and the export is unmanaged only.

### Properties

| Name                                | Default Value | ENV Override                          | Description |
| ----------------------------------- | ------------- | ------------------------------------- | ----------- |
| `PowerPlatformExportEnvironmentUrl` | ""            | `ZF_BUILD_PP_EXPORT_ENVIRONMENT_URL`  | The URL or ID of the environment to export from. The task needs it. |
| `PowerPlatformExportPackageType`    | "Unmanaged"   | `ZF_BUILD_PP_EXPORT_PACKAGE_TYPE`     | The package types to unpack into the source: `Unmanaged` or `Both`. |
| `PowerPlatformExportCleanTarget`    | $true         | `ZF_BUILD_PP_EXPORT_CLEAN_TARGET`     | When true, the task replaces each source folder with the export. When false, it only adds and replaces files. |
| `PowerPlatformExportInclude`        | @()           | `ZF_BUILD_PP_EXPORT_INCLUDE`          | The solution settings to include in the export, such as `autonumbering` or `calendar`. A list, or one string of values separated by commas. |

### Tasks

| Name             | Description |
| ---------------- | ----------- |
| `exportSolution` | Exports each solution, after `connectPowerPlatform`, and unpacks it into its source folder. Runs only when you ask for it. |

### Functions

| Name                                                                                   | Description |
| -------------------------------------------------------------------------------------- | ----------- |
| [`Export-DataverseSolutionSource`](docs/functions/Export-DataverseSolutionSource.md) | Exports a solution from a Dataverse environment, and unpacks it into a source folder. |

<!-- END_GENERATED_HELP -->
