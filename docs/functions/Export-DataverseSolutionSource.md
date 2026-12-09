---
document type: cmdlet
external help file: ZeroFailed.Build.PowerPlatform-Help.xml
HelpUri: ''
Locale: en-US
Module Name: ZeroFailed.Build.PowerPlatform
ms.date: 12/09/2026
PlatyPS schema version: 2024-05-01
title: Export-DataverseSolutionSource
---

# Export-DataverseSolutionSource

## SYNOPSIS

Exports a solution from a Dataverse environment, and unpacks it into a source folder.

## SYNTAX

### __AllParameterSets

```
Export-DataverseSolutionSource [-SolutionName] <string> [-SourcePath] <string>
 [[-EnvironmentUrl] <string>] [[-PackageType] <string>] [[-Include] <string[]>] [-Clean]
 [<CommonParameters>]
```

## ALIASES

## DESCRIPTION

Runs 'pac solution export' to export the solution as a zip file, then 'pac solution unpack' to unpack it.
With the package type 'Both', the function exports the solution twice, as unmanaged and as managed, and unpacks both into one source.
The build can then pack either package type from that source.

The function unpacks into a temporary folder first.
It changes the source folder only after the export and the unpack have both succeeded, so a failed export leaves the source as it was.

With -Clean, the function replaces the source folder with the new files.
Components that someone deleted in the environment then disappear from the source.
The function writes a warning that names each top-level item it removes.
It copies the new files to a folder next to the source folder first, so that a failed copy leaves the source as it was.
Without -Clean, the function only adds and replaces files, and a failed copy can leave some files replaced.
'pac solution unpack' doesn't delete files itself on every operating system, so the function does the cleaning.

The source folder is 'SourcePath', or its 'src' folder for a project from 'pac solution init'.
The function treats 'SourcePath' as a project when it has no 'Other/Solution.xml', and holds a '.cdsproj' file or a 'src/Other/Solution.xml' file.
The source folder must be empty or not exist, or hold an unpacked copy of the same solution.
The function refuses to write to another folder, so that it can't mix the solution's files with others, delete them, or replace one solution with another.

'pac' must be signed in to the tenant.
The function doesn't sign in.

## EXAMPLES

### Example 1 - Replace the source with the latest export

```powershell
Export-DataverseSolutionSource -SolutionName contoso_Products -SourcePath ./solutions/Products -EnvironmentUrl https://contoso-dev.crm.dynamics.com -Clean
```

Exports the unmanaged solution from the development environment, and replaces the source in './solutions/Products' with it.

### Example 2 - Export both package types, with settings

```powershell
Export-DataverseSolutionSource -SolutionName contoso_Products -SourcePath ./solutions/Products -PackageType Both -Include autonumbering, calendar
```

Exports the solution as unmanaged and as managed, with two of its settings, and unpacks both into the source.
Keeps files that the export doesn't replace.

## PARAMETERS

### -Clean

Replace the source folder with the new files, so that files the export no longer has disappear.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: False
SupportsWildcards: false
Aliases: []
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

### -EnvironmentUrl

The URL or ID of the Dataverse environment to export from.
When empty, 'pac' uses the environment of the active authentication profile.

```yaml
Type: System.String
DefaultValue: ''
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

### -Include

The solution settings to include in the export, such as 'autonumbering' or 'calendar'.
'pac solution export' lists the values.

```yaml
Type: System.String[]
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 4
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -PackageType

The package types to unpack: 'Unmanaged' (the default) or 'Both'.
Use 'Both' when the build must pack a managed solution from the source.

```yaml
Type: System.String
DefaultValue: Unmanaged
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 3
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -SolutionName

The unique name of the solution in Dataverse, for example 'contoso_Products'.
It holds only letters, digits and underscores.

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

### -SourcePath

The folder that holds the solution's source, or the project from 'pac solution init'.
The function creates it if it doesn't exist.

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

### CommonParameters

This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable,
-InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable,
-ProgressAction, -Verbose, -WarningAction, and -WarningVariable. For more information, see
[about_CommonParameters](https://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

## OUTPUTS

### System.IO.DirectoryInfo

The folder that holds the unpacked solution.

## NOTES

## RELATED LINKS

- [Invoke-DataverseSolutionPack]()
