---
document type: cmdlet
external help file: ZeroFailed.Build.PowerPlatform-Help.xml
HelpUri: ''
Locale: en-US
Module Name: ZeroFailed.Build.PowerPlatform
ms.date: 12/04/2026
PlatyPS schema version: 2024-05-01
title: Set-DataverseSolutionVersion
---

# Set-DataverseSolutionVersion

## SYNOPSIS

Sets the version of an unpacked Dataverse solution.

## SYNTAX

### __AllParameterSets

```
Set-DataverseSolutionVersion [-Path] <string> [-Version] <string> [-WhatIf] [-Confirm]
 [<CommonParameters>]
```

## ALIASES

## DESCRIPTION

Writes the version to the 'SolutionManifest/Version' element of the solution's 'Solution.xml' file.
The function changes only the text of that element, so the rest of the file, including its byte order mark, stays exactly as it was.
The file must be UTF-8, which is the encoding that 'pac' writes.

The version must have four parts: major.minor.build.revision.
Dataverse reads a solution version as a System.Version from .NET, so each part must be a whole number from 0 to 2147483647.
The function checks the version before it changes the file.

## EXAMPLES

### Example 1 - Set the version of an unpacked solution

```powershell
Set-DataverseSolutionVersion -Path ./solutions/MySolution -Version 1.2.3.45
```

Sets the version of the solution in './solutions/MySolution' to 1.2.3.45.

### Example 2 - Report the change without making it

```powershell
Set-DataverseSolutionVersion -Path ./solutions/MySolution -Version 1.2.3.45 -WhatIf
```

Reports the change, without changing the file.

## PARAMETERS

### -Confirm

Prompts you for confirmation before running the cmdlet.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: ''
SupportsWildcards: false
Aliases:
- cf
ParameterSets:
- Name: (All)
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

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

### -Version

The version to set, for example '1.2.3.45'.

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

### -WhatIf

Runs the command in a mode that only reports what would happen without performing the actions.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: ''
SupportsWildcards: false
Aliases:
- wi
ParameterSets:
- Name: (All)
  Position: Named
  IsRequired: false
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

## NOTES

## RELATED LINKS

- [Get-DataverseSolutionVersion]()
