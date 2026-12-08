---
name: resource-absence-own-table
description: Absence moved out of Res. Capacity Entry into table 50745 "Resource Absence" (2026-12-08); API contract rule; compile-only, never run live
metadata:
  type: project
---

Absence is no longer a negative Res. Capacity Entry: it lives in table 50745 "Resource Absence", no posting. Fields 50605/50606 and enum 50682 stay (ObsoleteState Pending) only for the data move in report 50600. Staging table 50687 was deleted outright (user decision, publish needs ForceSync).

**Why:** user was unhappy that absence got mixed up with capacity in the Capacity Scheduler.

**How to apply:** capacity sums no longer deduct absence anywhere; do not re-introduce that without being asked. Third-party apps use the API pages: never rename or remove an existing API property (add optional ones only), see [[user-role]]. Scheduler absence overlay (wrapper.js onScaleAdd) was only compile/node-checked, not verified in the browser.
