# Postman collection: simulate incoming third-party calls (Incoming Request Log)

Files
- `DailyOptimizer_IncomingRequestLog.postman_collection.json` : collection (v2.1), 90 requests
- `NL_Test.postman_environment.json` : environment with the two variables you fill

Generated from the page sources in `src/api`. Not run against BC (no access from the generator): see "Not verified".

## Import and set up
1. Postman > Import both files. Select the environment `NL_Test CRONUS NL (Daily Optimizer)`.
2. Fill the environment variables (same names as your existing collection):
   - `company_name` = `<tenant id>/NL_Test`
   - `CompVar` = company id of CRONUS NL
3. Authorization: set the collection's Authorization tab to your existing OAuth 2.0 setup (scope `https://api.businesscentral.dynamics.com/.default`). Requests inherit it; the collection has no auth of its own.
4. Optional collection variables (Collection > Variables), defaults in brackets: `customer_no` [10000], `vendor_no` [10000], `test_resource_no` [MEMBER1], `test_skill` [DATABASE], `invoice_resource_no` [DATABASE INVOICE], `journal_template` [PROJECT], `journal_batch` [CONTOSO], `uom_code` [UUR], `gen_prod_posting_group` [SERVICES], `absence_reason_code` [blank; must be set, the absence requests are rejected without it], `test_job_no` [ZZTEST-JOB], `test_task_no` [1000]. `test_date` / `test_date2` are computed (4 weeks ahead, weekdays).

## Before running
In BC (NL_Test, CRONUS NL): Daily Optimizer Setup > enable **Capture Incoming Payload**. Optionally empty the log first.

## Run
Collection Runner, run the whole collection top to bottom, keep the order (later folders use ids captured earlier; ids are stored in collection variables `id_*`). Folder order: `00 SETUP`, one folder per page, `99 CLEANUP`. A short delay (e.g. 500 ms) is fine.

Data created is only `ZZTEST-*` (plus job `ZZTEST-JOB`, task `1000`, day plannings, and one line each in an EXISTING job journal batch / DayPlanning journal batch). Everything is deleted again, except what the APIs cannot delete (see caveats).

## After running
Open **Incoming Request Log Entries** in CRONUS NL (Show Payload / Show Full Request Payload). Rows from `00 SETUP` and `99 CLEANUP` are noise (SETUP rows have "SETUP" in the description; CLEANUP rows are DELETEs).

## What the log contains (from codeunit 50737 + table 50705)
- One row per call of the page's insert/modify/delete trigger. Columns: Request ID, DateTime, User ID, Method, API Page ID/Name, Payload. (`Record Key` exists on the table but the logger does not fill it.)
- Method values: `POST`, `DELETE`, and `PATCH/PUT` (AL cannot tell PATCH from PUT, so both are logged as `PATCH/PUT`).
- Payload = only the properties that were present in the request (detected by field OnValidate), named as on the API page, value as stored after validation. Not the raw HTTP body.
- DELETE rows have payload `{}`: no properties are sent on a DELETE.
- Request ID groups rows of one request: same session and previous log row <= 5 s earlier. Two separate requests in the same session within 5 s would share an ID.
- A request that fails is rolled back together with its log row: no log row.

## Expected rows per request
| Request | Rows |
|---|---|
| Plain POST / PATCH / PUT / DELETE on a flat page | 1 row each |
| 50674 CreateDayPlanning POST (header + 2 lines) | header row + 2 line rows (POST). The first line may appear one extra time (BC "phantom" insert of line 1 before the header; the line trigger logs before it skips). Expect 3 or 4 rows |
| 50728 jobBatch POST (header + 2 jobs), 50730 jobTaskBatch POST (header + 2 tasks) | header row + 2 line rows (+ possibly 1 phantom row) |
| 50616 JobJournal POST (header + 1 line) x2 | header row (properties `templateName`, `batchName`) + 1 line row. The line row also contains `triggerPost` and `DayPlanningSystemId` (page variables, merged in as extra). Case "full" shows many properties, case "partial" only the 9 it sends |
| 50673 Capacity POST | 1 row |
| 50672 ResourceSkill PATCH / PUT | 0 or 1 row: only key fields are exposed, so the body re-sends the same values |

## Per page: generated methods
| Page | Entity set | Generated | Notes |
|---|---|---|---|
| 50603 Job | Jobs | POST PATCH PUT DELETE | Insert requires bill-to customer (TestField) |
| 50605 JobTask | jobTasks | POST PATCH PUT DELETE | uses the SETUP job |
| 50606 DayPlanning | DayPlannings | POST PATCH PUT DELETE | uses SETUP job/task and `test_skill` |
| 50606_50674 DayPlanningHeader | CreateDayPlannings | POST (deep insert, 2 lines) | header page is insert-only |
| 50606_50675 DayPlanningLine | dayPlanningLines | PATCH PUT DELETE (line 1), DELETE line 2 in cleanup | lines created by 50674 |
| 50611 Resource | Resources | POST PATCH PUT DELETE | |
| 50615 ResourceGroup | ResourceGroups | POST PATCH PUT DELETE | |
| 50616 JobJournal | JobJournals | POST x2 (full / partial, `triggerPost:false`) | needs EXISTING batch `journal_template`/`journal_batch` |
| 50623 JobJournalLine | JobJournalLines | PATCH PUT DELETE (line A), DELETE (line B) | lines created by 50616 |
| 50649 ProjectType | projectTypes | POST PATCH PUT DELETE | |
| 50658 Customer | Customers | POST PATCH PUT DELETE | `County` is capitalised on the page |
| 50659 Vendor | Vendors | POST PATCH PUT DELETE | |
| 50671 Skill | SkillCodes | POST PATCH PUT DELETE | |
| 50672 ResourceSkill | ResourceSkills | POST PATCH PUT DELETE | SETUP resource + SETUP skill |
| 50673 capacity | Capacities | POST | see "not generated" |
| 50698 OrderIntakeHeader | OrderIntakeHeaders | POST PATCH PUT DELETE | explicit No. needs a manual-allowed series |
| 50699 ProjectLocation | ProjectLocations | POST PATCH PUT DELETE | |
| 50700 RegisterAbsence | RegisterAbsences | POST PATCH PUT DELETE | set `absence_reason_code` first (required) |
| 50701 DayPlanningJournalLine | DayPlanningJournalLines | POST PATCH PUT DELETE | needs EXISTING journal template/batch |
| 50728 JobBatchHeader | jobBatches | POST (deep insert, 2 jobs) | header temporary |
| 50728_50729 JobBatchLine | jobRecords | PATCH PUT DELETE (job 1), DELETE job 2 in cleanup | jobs created by 50728 |
| 50730 JobTaskBatchHeader | jobTaskBatches | POST (deep insert, 2 tasks) | |
| 50730_50731 JobTaskBatchLine | jobTaskRecords | PATCH PUT DELETE (task 1), DELETE task 2 in cleanup | tasks created by 50730 |

All 23 pages have at least one request. PUT bodies contain only safe writable properties (key fields and read-only/calculated properties are left out).

## Not generated, and why
| Page / method | Reason |
|---|---|
| 50606_50674, 50616, 50728, 50730 headers: PATCH, PUT, DELETE | `ModifyAllowed`/`DeleteAllowed = false`, no modify/delete trigger |
| 50673 capacity: PATCH, PUT, DELETE | source table is temporary: nothing persists, and a just-created record cannot be addressed afterwards; would have to target an existing capacity entry id (touches existing data) |
| 50606_50675, 50623, 50728_50729, 50730_50731 line pages: POST | line pages are only meant as nested parts: `OnOpenPage` of 50675/50623 errors without a filter, and the batch line pages are created through their header. Covered by the header POST |
| 50727 UpdateAndDeleteLog, 50732 projectManager | not in the 23-page list; read-only (no logging) |
| Job Journal posting (`triggerPost: true`) | deliberately not generated: would post real ledger entries |
| Multi-line deep inserts for 50616 | the part's EntitySetName on 50616 is PascalCase `JobJournalLines` while the part is `jobJournalLines` (see deep-insert gotcha: wrong casing processes only line 1), so only 1 line per request is sent |

## Caveats / things to verify
- **Needs value / unverified master data:** `MEMBER1` must hold skill `DATABASE`; `DATABASE INVOICE` must be a valid resource no. (Invoice Resource No.); job journal template `PROJECT` / batch `CONTOSO` (taken from the repo test) must exist; `UUR` and `SERVICES` must exist; customer/vendor `10000` must not be blocked; `absence_reason_code` must be a real Cause of Absence code; Job/Customer/Vendor/Resource/Order Intake numbers `ZZTEST-*` need number series that allow manual numbers. Change the collection variables if any differ.
- **Nested key names for 50728/50730:** the parts are named `jobs` / `jobTasks` but their EntitySetName is `jobRecords` / `jobTaskRecords`. The collection uses the EntitySetName (as the page comments do). If only the header gets logged and `postResult` is empty, switch the body key to the part name.
- **Journal line ids (50623):** the test script reads the new line's `systemId` from the nested `jobJournalLines` array of the 50616 response. If BC does not return it, ids stay empty, the 50623 PATCH/PUT/DELETE give 404 and the 2 test lines (document nos `ZZTEST-JNL-A`, `ZZTEST-JNL-B`) must be deleted by hand from the batch. The same applies to 50675/50729/50731: ids come from the `postResult` string.
- **Not removable through the API:** the temporary headers store nothing, but the journal lines are removed in 50623 only if their ids were captured. If a run stops halfway, delete `ZZTEST-*` leftovers (job `ZZTEST-JOB` with its day plannings, resource `ZZTEST-RS`, skill `ZZTEST-SK`) manually or re-run 99 CLEANUP (ids are kept in collection variables until you reset them).
- Day Planning inserts validate capacity/skill logic of the Daily Optimizer; the SETUP day plannings and the deep-insert lines assume `MEMBER1` can be planned on `test_date` (4 weeks ahead).
- A failing request leaves no log row; check the Postman test results first when a row is missing.
- Re-running without cleanup fails on duplicate `ZZTEST-*` keys.

## Not verified
Nothing here was executed: no BC access from the generator. Checked statically only: every URL segment (publisher/group/version/entity set) and every JSON property name (including nested line properties) exists in the page source; allowed methods match the page triggers. Valid-value assumptions above are unverified against CRONUS NL.
