---
document type: cmdlet
external help file: ZeroFailed.Build.PowerPlatform-Help.xml
HelpUri: ''
Locale: en-US
Module Name: ZeroFailed.Build.PowerPlatform
ms.date: 12/08/2026
PlatyPS schema version: 2024-05-01
title: Invoke-DataverseSolutionChecker
---

# Invoke-DataverseSolutionChecker

## SYNOPSIS

Runs the Solution Checker on a Dataverse solution zip file, and returns the SARIF files that hold its results.

## SYNTAX

### __AllParameterSets

```
Invoke-DataverseSolutionChecker [-SolutionZipPath] <string> [-OutputPath] <string>
 [[-EnvironmentUrl] <string>] [[-RuleSet] <string>] [[-Geo] <string>]
 [[-RuleOverridesPath] <string>] [[-ExcludedFiles] <string[]>] [<CommonParameters>]
```

## ALIASES

## DESCRIPTION

Runs 'pac solution check' to upload a solution zip file to the Power Apps Checker service.
The service checks the solution against a rule set, and returns its results as zip files.
The function extracts each zip file into a folder of the same name, and returns the SARIF files.

'pac' must be signed in to the tenant.
The function doesn't sign in.

The output folder must be empty or not exist, so that the function returns only the results of this run.
The function creates the folder if it doesn't exist.

To decide whether the results pass, pass the SARIF files to Test-SolutionCheckerResult.

## EXAMPLES

### Example 1 - Check a packed solution

```powershell
Invoke-DataverseSolutionChecker -SolutionZipPath ./_packages/powerplatform/Products/Products_1.2.3.45_Unmanaged.zip -OutputPath ./_packages/solutionchecker/Products
```

Checks the 'Products' solution against the 'Solution Checker' rule set, and returns the SARIF files.

### Example 2 - Check in a chosen geography, and test the results

```powershell
$sarifFiles = Invoke-DataverseSolutionChecker -SolutionZipPath ./Products.zip -OutputPath ./checker -Geo Europe -RuleOverridesPath ./ruleOverrides.json
Test-SolutionCheckerResult -Path $sarifFiles.FullName -FailOnSeverity Medium
```

Checks a solution in the European service, with changed rule severities, and fails on issues of Medium severity or higher.

## PARAMETERS

### -EnvironmentUrl

The URL or ID of the Dataverse environment that 'pac' uses to reach the service.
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

### -ExcludedFiles

Files in the solution for the service to skip.
Each value is a file name or a pattern, and can't contain a comma.

```yaml
Type: System.String[]
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 6
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Geo

The geography of the Power Apps Checker service to use, for example 'Europe' or 'UnitedKingdom'.
When empty, 'pac' chooses it.

```yaml
Type: System.String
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

### -OutputPath

The folder for the results.
It must be empty or not exist.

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

### -RuleOverridesPath

The path of a JSON file that changes the severity of rules, for example [{"Id":"meta-remove-dup-reg","OverrideLevel":"Medium"}].

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 5
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -RuleSet

The rule set to check against: 'Solution Checker', 'AppSource Certification', or the ID of a rule set.
When empty, 'pac' uses 'Solution Checker'.

```yaml
Type: System.String
DefaultValue: ''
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

### -SolutionZipPath

The path of the solution zip file to check.
'pac' reads the path as a pattern, so it can't contain the characters * ? [ ] { }.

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

The SARIF files that hold the results.

## NOTES

## RELATED LINKS

- [Test-SolutionCheckerResult]()
