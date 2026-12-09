---
document type: cmdlet
external help file: ZeroFailed.Build.PowerPlatform-Help.xml
HelpUri: ''
Locale: en-US
Module Name: ZeroFailed.Build.PowerPlatform
ms.date: 12/08/2026
PlatyPS schema version: 2024-05-01
title: Test-SolutionCheckerResult
---

# Test-SolutionCheckerResult

## SYNOPSIS

Reads the SARIF files from the Solution Checker, counts the issues by severity, and tests them against thresholds.

## SYNTAX

### __AllParameterSets

```
Test-SolutionCheckerResult [-Path] <string[]> [[-FailOnSeverity] <string>] [[-MaxIssues] <int>]
 [<CommonParameters>]
```

## ALIASES

## DESCRIPTION

Reads each SARIF file that the Power Apps Checker service returns, and lists its issues.
Each issue has one of five severities, from the highest: Critical, High, Medium, Low and Informational.
The function reads the severity from the 'properties.severity' value of the result, or else from the result's rule.
It skips results that aren't failures, because their 'kind' isn't 'fail', and results with a suppression that is in effect.

The results fail when either threshold is exceeded:

- FailOnSeverity: an issue has this severity or a higher one.
- MaxIssues: there are more issues, of any severity, than this number.

The function doesn't throw when the results fail.
It returns an object whose 'Passed' property is false, and whose 'Failures' property says why.
It throws when it can't read a file, or when an issue has no severity that it recognises.

The object has these properties:

- Passed: true when the results pass both thresholds.
- Failures: why the results fail, or nothing when they pass.
- IssueCount: the number of issues.
- Counts: the number of issues of each severity, from Critical to Informational.
- Issues: each issue, with its RuleId, Severity, Message, Location and File, from the highest severity.

## EXAMPLES

### Example 1 - Fail on High or Critical issues

```powershell
$result = Test-SolutionCheckerResult -Path ./_packages/solutionchecker/Products
if (!$result.Passed) { throw ($result.Failures -join ' ') }
```

Fails when the results of the 'Products' solution have an issue of High or Critical severity.

### Example 2 - Limit the number of issues

```powershell
Test-SolutionCheckerResult -Path ./checker -FailOnSeverity None -MaxIssues 20
```

Ignores the severity, and fails when there are more than 20 issues.

## PARAMETERS

### -FailOnSeverity

The lowest severity that fails the results: 'Critical', 'High' (the default), 'Medium', 'Low' or 'Informational'.
'None' never fails the results because of a severity.

```yaml
Type: System.String
DefaultValue: High
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 1
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -MaxIssues

The most issues, of any severity, that the results can have and still pass.
When you leave it out, there is no limit.

```yaml
Type: System.Nullable`1[System.Int32]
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

### -Path

The paths of SARIF files, or of folders.
The function reads every '.sarif' file in a folder and its subfolders.

```yaml
Type: System.String[]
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

### System.Management.Automation.PSObject

The results: whether they passed, why they failed, and the issues. See the description.

## NOTES

## RELATED LINKS

- [Invoke-DataverseSolutionChecker]()
