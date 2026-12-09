# ZeroFailed.Build.PowerPlatform

[![Build Status](https://github.com/zerofailed/ZeroFailed.Build.PowerPlatform/actions/workflows/build.yml/badge.svg)](https://github.com/zerofailed/ZeroFailed.Build.PowerPlatform/actions/workflows/build.yml)
[![License](https://img.shields.io/github/license/zerofailed/ZeroFailed.Build.PowerPlatform.svg)](https://github.com/zerofailed/ZeroFailed.Build.PowerPlatform/blob/main/LICENSE)

A [ZeroFailed](https://github.com/zerofailed/ZeroFailed) extension that provides build features for Microsoft Power Platform and Dataverse solutions.

> **Status:** under development. So far, the extension makes sure that the Power Platform CLI is available, sets solution versions from the build version, packs solutions into zip files, and writes their deployment settings templates and manifests. It can also sign in to Power Platform, run the Solution Checker, and export solutions from an environment into source control. The project hasn't released a version yet.

## Overview

| Component Type | Included | Notes |
| -------------- | -------- | ----- |
| Tasks          | yes      | |
| Functions      | yes      | |
| Processes      | no       | Designed to be compatible with the default process provided by the [ZeroFailed.Build.Common](https://github.com/zerofailed/ZeroFailed.Build.Common) extension |

For more information about the different component types, please refer to the [ZeroFailed documentation](https://github.com/zerofailed/ZeroFailed/blob/main/README.md#extensions).

This extension will provide the following feature groups. The [HELP page](./HELP.md) documents each group when it arrives.

- Exporting a solution from a development environment and unpacking it into source control
- Packing a solution from source, unmanaged or managed
- Setting the solution version from the build version
- Running the Solution Checker, with configurable thresholds
- Packaging the solution and its deployment settings template as build artefacts

These features run as part of the build process from [ZeroFailed.Build.Common](https://github.com/zerofailed/ZeroFailed.Build.Common). [ZeroFailed.Deploy.PowerPlatform](https://github.com/zerofailed/ZeroFailed.Deploy.PowerPlatform) deploys the artefacts that this extension produces.

## Pre-requisites

Using the features in this extension requires:

- PowerShell 7.4 or later
- The [Power Platform CLI](https://learn.microsoft.com/power-platform/developer/cli/introduction) (`pac`), version 2.16.1 or later. The build installs it as a .NET global tool when it's missing, which needs the .NET SDK.

## Building this extension

```pwsh
./build.ps1
```

This runs the build and the Pester tests, using [ZeroFailed.Build.PowerShell](https://github.com/zerofailed/ZeroFailed.Build.PowerShell).
