---
name: project-floating-requests-pass1
description: Floating Requests feature pass 1 (AL only) - object IDs, test gotchas, publish route; JS/CPO is pass 2
metadata:
  type: project
---

Floating Requests pass 1 built 2026-12-22 in src/floating/ (table 50623/50624, enums 50622/50629, codeunits 50618-50621, query 50610, pages 50638/50666; 50657/50618/50609/50610/50605/50695 extended). Tests: test/FloatingRequest.Test.Codeunit.al (codeunit 60040, 34 tests) + helper 60041; they compile INTO THE MAIN APP (test/ is inside the main project), published with it, run via al_run_tests on NL_Test/CRONUS NL.

**Why/gotchas:** AL does NOT short-circuit and/or (SkillCode.Get on over-long key errored even behind a StrLen guard in the same `or`); Record.Init() keeps the AutoIncrement PK (reset Entry No. := 0 in loops); asserterror rolls back uncommitted test data to the last Commit() (Commit() before asserterror when you re-read data afterwards); Group is not allowed inside a repeater (AL0376) - use Visible per field; Skill Code table key is Code[10] though Day Planning Skill is Code[20].
**How to apply:** publish via `al publishapp <app> --project . --environmentname NL_Test --environmenttype Sandbox --tenant a60762e1-...` after al_build; app file *.app is gitignored.
