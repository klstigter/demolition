---
name: depth-pricing-and-job-line-xrec-reload
description: Depth based sales pricing (codeunit 50743, 2026-12-31) and the BC trap that job planning/journal lines read unsaved amounts as a manual discount in API calls
metadata:
  type: project
---

Depth based sales pricing built 2026-12-31 (exact depth on Price List Line, codeunit 50743, tests 60043). Compiled, not published or run at that time.

**Trap:** Job Planning Line and Job Journal Line `UpdateAmountsAndDiscounts` do `if not GuiAllowed() then if xRec.Get(xRec.RecordId())`. In API/background code, validating a price on a saved line with unsaved amount changes turns the difference into a bogus line discount. This app uses `RevalidateUnitPrice` (tableext 50617/50622) for this.

**Why:** depth repricing plus a sent unitPrice changes the amounts twice before the line is saved.
**How to apply:** use `RevalidateUnitPrice`, not a bare `Validate("Unit Price")`, when the line has unsaved price or amount changes.
