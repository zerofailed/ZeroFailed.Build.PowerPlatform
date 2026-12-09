# <copyright file="checker.properties.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

. $PSScriptRoot/properties.helpers.ps1

# Synopsis: When true, the 'runSolutionChecker' task doesn't run. True by default, because the Solution Checker needs a sign-in to a tenant.
$SkipSolutionChecker = _getBooleanProperty ZF_BUILD_PP_SKIP_SOLUTION_CHECKER $true

# Synopsis: The URL or ID of the Dataverse environment that 'pac' uses to reach the Solution Checker. When empty, 'pac' uses the environment of the active authentication profile.
$SolutionCheckerEnvironmentUrl = property ZF_BUILD_PP_SOLUTION_CHECKER_ENVIRONMENT_URL ""

# Synopsis: The rule set to check against: 'Solution Checker', 'AppSource Certification', or the ID of a rule set.
$SolutionCheckerRuleSet = property ZF_BUILD_PP_SOLUTION_CHECKER_RULE_SET "Solution Checker"

# Synopsis: The geography of the Power Apps Checker service, for example 'Europe' or 'UnitedKingdom'. When empty, 'pac' chooses it.
$SolutionCheckerGeo = property ZF_BUILD_PP_SOLUTION_CHECKER_GEO ""

# Synopsis: The lowest severity that fails the build: 'Critical', 'High', 'Medium', 'Low' or 'Informational'. 'None' never fails the build because of a severity.
$SolutionCheckerFailOnSeverity = property ZF_BUILD_PP_SOLUTION_CHECKER_FAIL_ON_SEVERITY "High"

# Synopsis: The most issues, of any severity, that a solution can have before the build fails. When empty, there is no limit.
$SolutionCheckerMaxIssues = property ZF_BUILD_PP_SOLUTION_CHECKER_MAX_ISSUES ""

# Synopsis: The path of a JSON file that changes the severity of rules. A relative path is relative to the repository root.
$SolutionCheckerRuleOverridesPath = property ZF_BUILD_PP_SOLUTION_CHECKER_RULE_OVERRIDES_PATH ""

# Synopsis: Files in each solution for the Solution Checker to skip. A list, or one string of values separated by commas.
$SolutionCheckerExcludedFiles = property ZF_BUILD_PP_SOLUTION_CHECKER_EXCLUDED_FILES @()
