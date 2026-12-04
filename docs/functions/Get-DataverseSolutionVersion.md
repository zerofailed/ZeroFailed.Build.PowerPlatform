---
document type: cmdlet
external help file: ZeroFailed.Build.PowerPlatform-Help.xml
HelpUri: ''
Locale: en-US
Module Name: ZeroFailed.Build.PowerPlatform
ms.date: 12/04/2026
PlatyPS schema version: 2024-05-01
title: Get-DataverseSolutionVersion
---

# Get-DataverseSolutionVersion

## SYNOPSIS

Gets the version of an unpacked Dataverse solution.

## SYNTAX

### __AllParameterSets

```
Get-DataverseSolutionVersion [-Path] <string> [<CommonParameters>]
```

## ALIASES

## DESCRIPTION

Reads the version from the 'SolutionManifest/Version' element of the solution's 'Solution.xml' file.
A solution version has two to four parts, for example '1.0' or '1.2.3.4'.

## EXAMPLES

### Example 1 - Get the version of an unpacked solution

```powershell
Get-DataverseSolutionVersion -Path ./solutions/MySolution
```

Returns the solution's version as a [version], for example 1.0.

## PARAMETERS

### -Path

The path of a 'Solution.xml' file, or of a folder that holds an unpacked solution.
For a folder, the function looks for 'Other/Solution.xml', then for 'src/Other/Solution.xml'.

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

### System.Version

The version of the solution, with two to four parts.

## NOTES

## RELATED LINKS

- [Set-DataverseSolutionVersion]()
