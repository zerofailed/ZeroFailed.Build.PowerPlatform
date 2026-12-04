---
document type: cmdlet
external help file: ZeroFailed.Build.PowerPlatform-Help.xml
HelpUri: ''
Locale: en-US
Module Name: ZeroFailed.Build.PowerPlatform
ms.date: 12/04/2026
PlatyPS schema version: 2024-05-01
title: Invoke-DataverseSolutionPack
---

# Invoke-DataverseSolutionPack

## SYNOPSIS

Packs an unpacked Dataverse solution into a solution zip file.

## SYNTAX

### __AllParameterSets

```
Invoke-DataverseSolutionPack [-SourcePath] <string> [-OutputPath] <string> [[-PackageType] <string>]
 [<CommonParameters>]
```

## ALIASES

## DESCRIPTION

Runs 'pac solution pack' to pack the solution in the source folder into a zip file.
The zip file holds an unmanaged or a managed solution.
The function creates the output folder if it doesn't exist, and replaces an existing zip file.

Before it runs 'pac', the function checks that the source can produce the requested package type.
The 'Managed' element in 'Solution.xml' records the package types that the source holds: 0 for unmanaged only, 1 for managed only, and 2 for both.
A managed package needs the value 1 or 2.
An unmanaged package needs the value 0 or 2.

## EXAMPLES

### Example 1 - Pack a solution as unmanaged

```powershell
Invoke-DataverseSolutionPack -SourcePath ./solutions/Products -OutputPath ./_packages/Products_1.2.3.45_Unmanaged.zip
```

Packs the solution in './solutions/Products' as an unmanaged solution.

### Example 2 - Pack a solution as managed

```powershell
Invoke-DataverseSolutionPack -SourcePath ./solutions/Products -OutputPath ./_packages/Products_1.2.3.45_Managed.zip -PackageType Managed
```

Packs the same solution as a managed solution.
The source must come from 'pac solution unpack --packagetype Both', or from 'pac solution init'.

## PARAMETERS

### -OutputPath

The path of the zip file to create.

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

### -PackageType

The package type: 'Unmanaged' (the default) or 'Managed'.

```yaml
Type: System.String
DefaultValue: Unmanaged
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 2
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -SourcePath

The path of an 'Other/Solution.xml' file, or of a folder that holds an unpacked solution.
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

### System.IO.FileInfo

The zip file that the function created.

## NOTES

## RELATED LINKS

- [Get-DataverseSolutionVersion]()
