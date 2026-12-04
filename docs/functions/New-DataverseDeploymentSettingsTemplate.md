---
document type: cmdlet
external help file: ZeroFailed.Build.PowerPlatform-Help.xml
HelpUri: ''
Locale: en-US
Module Name: ZeroFailed.Build.PowerPlatform
ms.date: 12/04/2026
PlatyPS schema version: 2024-05-01
title: New-DataverseDeploymentSettingsTemplate
---

# New-DataverseDeploymentSettingsTemplate

## SYNOPSIS

Creates a deployment settings template for a Dataverse solution zip file.

## SYNTAX

### __AllParameterSets

```
New-DataverseDeploymentSettingsTemplate [-SolutionZipPath] <string> [-OutputPath] <string>
 [<CommonParameters>]
```

## ALIASES

## DESCRIPTION

Runs 'pac solution create-settings' to create a deployment settings file from a solution zip file.
The file lists the solution's environment variables and connection references, with empty values.
Each target environment needs its own copy, with the values for that environment.
The deployment then passes that copy to the solution import.

The function creates the output folder if it doesn't exist, and replaces an existing file.
It doesn't need a connection to a Dataverse environment.

## EXAMPLES

### Example 1 - Create the template for a packed solution

```powershell
New-DataverseDeploymentSettingsTemplate -SolutionZipPath ./_packages/powerplatform/Products/Products_1.2.3.45_Unmanaged.zip -OutputPath ./_packages/powerplatform/Products/deploymentSettings.template.json
```

Creates the deployment settings template for the 'Products' solution, next to its zip file.

## PARAMETERS

### -OutputPath

The path of the deployment settings file to create.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 1
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -SolutionZipPath

The path of the solution zip file.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 0
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### CommonParameters

This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable,
-InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable,
-ProgressAction, -Verbose, -WarningAction, and -WarningVariable. For more information, see
[about_CommonParameters](https://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

## OUTPUTS

### System.IO.FileInfo

The deployment settings file that the function created.

## NOTES

## RELATED LINKS

- [Invoke-DataverseSolutionPack]()
