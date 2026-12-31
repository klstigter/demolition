page 50623 "Job Journal Line API Opt."
{
    // Dedicated PageType = API subpage for Job Journal Lines.
    // Must be PageType = API (not ListPart) so BC does not auto-initialize
    // a blank UI row when processing the nested collection — that blank row
    // was the root cause of the double-insert of the first record.
    // Reference: native BC APIV2 - JournalLines (page 30049).
    PageType = API;
    APIPublisher = 'BC365Optimizer';
    APIGroup = 'Planning';
    APIVersion = 'v1.0';
    EntityName = 'JobJournalLine';
    EntitySetName = 'JobJournalLines';
    SourceTable = "Job Journal Line";
    // DelayedInsert = true is mandatory for PageType = API (AL0505).
    // Single-call posting pattern:
    //   Set "triggerPost": true on the LAST line in the JSON array.
    //   OnInsertRecord inserts every line, then — only when triggerPost = true —
    //   calls Job Jnl.-Post Batch ONCE for the whole batch, producing ONE register
    //   (identical to native BC batch-post behaviour).
    //   All other lines are simply inserted without posting.
    DelayedInsert = true;
    ODataKeyFields = SystemId;
    InsertAllowed = true;
    ModifyAllowed = true;
    DeleteAllowed = true;
    Permissions = tabledata "Res. Ledger Entry" = rm,
                  tabledata "Job Ledger Entry" = rm,
                  tabledata "Day Planning" = r,
                  tabledata "Daily Optimizer Setup" = r;

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field(systemId; Rec.SystemId)
                {
                    Caption = 'System Id';
                    Editable = false;
                    trigger OnValidate()
                    begin
                        SentFields.Add('systemId');
                    end;
                }
                field(lineNo; Rec."Line No.")
                {
                    Caption = 'Line No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('lineNo');
                    end;
                }
                field(lineType; Rec."Line Type")
                {
                    Caption = 'Line Type';
                    trigger OnValidate()
                    begin
                        SentFields.Add('lineType');
                    end;
                }
                field(postingDate; Rec."Posting Date")
                {
                    Caption = 'Posting Date';
                    trigger OnValidate()
                    begin
                        SentFields.Add('postingDate');
                    end;
                }
                field(documentDate; Rec."Document Date")
                {
                    Caption = 'Document Date';
                    trigger OnValidate()
                    begin
                        SentFields.Add('documentDate');
                    end;
                }
                field(documentNo; Rec."Document No.")
                {
                    Caption = 'Document No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('documentNo');
                    end;
                }
                field(externalDocumentNo; Rec."External Document No.")
                {
                    Caption = 'External Document No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('externalDocumentNo');
                    end;
                }
                field(jobNo; Rec."Job No.")
                {
                    Caption = 'Job No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('jobNo');
                    end;
                }
                field(jobTaskNo; Rec."Job Task No.")
                {
                    Caption = 'Job Task No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('jobTaskNo');
                    end;
                }
                field(DayPlanningSystemId; DayPlanningSystemId)
                {
                    Caption = 'DayPlanning System Id';
                    trigger OnValidate()
                    begin
                        SentFields.Add('DayPlanningSystemId');
                    end;
                }
                field(DayPlanningItemSystemId; DayPlanningItemSystemId)
                {
                    Caption = 'DayPlanning Item System Id';
                    trigger OnValidate()
                    begin
                        SentFields.Add('DayPlanningItemSystemId');
                    end;
                }
                field(type; Rec.Type)
                {
                    Caption = 'Type';
                    trigger OnValidate()
                    begin
                        SentFields.Add('type');
                    end;
                }
                field(no; Rec."No.")
                {
                    Caption = 'No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('no');
                    end;
                }
                field(description; Rec.Description)
                {
                    Caption = 'Description';
                    trigger OnValidate()
                    begin
                        SentFields.Add('description');
                    end;
                }
                field(description2; Rec."Description 2")
                {
                    Caption = 'Description 2';
                    trigger OnValidate()
                    begin
                        SentFields.Add('description2');
                    end;
                }
                field(quantity; Rec.Quantity)
                {
                    Caption = 'Quantity';
                    trigger OnValidate()
                    begin
                        SentFields.Add('quantity');
                    end;
                }
                field(unitOfMeasureCode; Rec."Unit of Measure Code")
                {
                    Caption = 'Unit of Measure Code';
                    trigger OnValidate()
                    begin
                        SentFields.Add('unitOfMeasureCode');
                    end;
                }
                field(depth; Rec.Depth)
                {
                    Caption = 'Depth';
                    trigger OnValidate()
                    begin
                        SentFields.Add('depth');
                        // Later fields of a PATCH must not read the repriced amounts as a manual discount
                        if IsDepthPriced() then
                            Rec.AlignAmountsWithSaved();
                    end;
                }
                field(unitCost; Rec."Unit Cost")
                {
                    Caption = 'Unit Cost';
                    trigger OnValidate()
                    begin
                        SentFields.Add('unitCost');
                    end;
                }
                field(unitCostLCY; Rec."Unit Cost (LCY)")
                {
                    Caption = 'Unit Cost (LCY)';
                    trigger OnValidate()
                    begin
                        SentFields.Add('unitCostLCY');
                    end;
                }
                field(totalCost; Rec."Total Cost")
                {
                    Caption = 'Total Cost';
                    trigger OnValidate()
                    begin
                        SentFields.Add('totalCost');
                    end;
                }
                field(totalCostLCY; Rec."Total Cost (LCY)")
                {
                    Caption = 'Total Cost (LCY)';
                    trigger OnValidate()
                    begin
                        SentFields.Add('totalCostLCY');
                    end;
                }
                field(unitPrice; Rec."Unit Price")
                {
                    Caption = 'Unit Price';
                    trigger OnValidate()
                    begin
                        SentFields.Add('unitPrice');
                        SentUnitPrice := Rec."Unit Price";
                    end;
                }
                field(lineAmount; Rec."Line Amount")
                {
                    Caption = 'Line Amount';
                    trigger OnValidate()
                    begin
                        SentFields.Add('lineAmount');
                    end;
                }
                field(lineDiscountAmount; Rec."Line Discount Amount")
                {
                    Caption = 'Line Discount Amount';
                    trigger OnValidate()
                    begin
                        SentFields.Add('lineDiscountAmount');
                        SentDiscountAmount := Rec."Line Discount Amount";
                    end;
                }
                field(lineDiscountPercentage; Rec."Line Discount %")
                {
                    Caption = 'Line Discount %';
                    trigger OnValidate()
                    begin
                        SentFields.Add('lineDiscountPercentage');
                        SentDiscountPct := Rec."Line Discount %";
                    end;
                }
                field(genBusPostingGroup; Rec."Gen. Bus. Posting Group")
                {
                    Caption = 'Gen. Bus. Posting Group';
                    trigger OnValidate()
                    begin
                        SentFields.Add('genBusPostingGroup');
                    end;
                }
                field(genProdPostingGroup; Rec."Gen. Prod. Posting Group")
                {
                    Caption = 'Gen. Prod. Posting Group';
                    trigger OnValidate()
                    begin
                        SentFields.Add('genProdPostingGroup');
                    end;
                }
                field(skill; Rec.Skill)
                {
                    Caption = 'Skill';
                    trigger OnValidate()
                    begin
                        SentFields.Add('skill');
                    end;
                }
                field(invoiceResourceNo; Rec."Invoice Resource No.")
                {
                    Caption = 'Invoice Resource No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('invoiceResourceNo');
                    end;
                }
                field(approvedProjectManager; Rec."Approved Project Manager")
                {
                    Caption = 'Approved Project Manager';
                    trigger OnValidate()
                    begin
                        SentFields.Add('approvedProjectManager');
                    end;
                }
                field(workTypeCode; Rec."Work Type Code")
                {
                    Caption = 'Work Type Code';
                    trigger OnValidate()
                    begin
                        SentFields.Add('workTypeCode');
                    end;
                }
                field(locationCode; Rec."Location Code")
                {
                    Caption = 'Location Code';
                    trigger OnValidate()
                    begin
                        SentFields.Add('locationCode');
                    end;
                }
                field(shortcutDimension1Code; Rec."Shortcut Dimension 1 Code")
                {
                    Caption = 'Shortcut Dimension 1 Code';
                    trigger OnValidate()
                    begin
                        SentFields.Add('shortcutDimension1Code');
                    end;
                }
                field(shortcutDimension2Code; Rec."Shortcut Dimension 2 Code")
                {
                    Caption = 'Shortcut Dimension 2 Code';
                    trigger OnValidate()
                    begin
                        SentFields.Add('shortcutDimension2Code');
                    end;
                }
                field(triggerPost; TriggerPost)
                {
                    // Set to true ONLY on the last line in the array.
                    // When true, OnInsertRecord posts the entire batch in one run
                    // so all lines share a single Job Register entry.
                    Caption = 'Trigger Post';
                    trigger OnValidate()
                    begin
                        SentFields.Add('triggerPost');
                    end;
                }
            }
        }
    }

    trigger OnOpenPage()
    begin
        // Prevent unfiltered access — caller must supply a Journal Batch Id or SystemId filter.
        // When used as a nested subpage, BC injects the SubPageLink filter automatically.
        if (Rec.GetFilter(SystemId) = '') and
           (Rec.GetFilter("Journal Template Name") = '') and
           (Rec.GetFilter("Journal Batch Name") = '')
        then
            Error('You must specify a Journal Template Name and Batch Name filter to access journal lines.');
    end;

    trigger OnModifyRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        // A sent depth reprices the line: a sent price or discount wins, whatever the payload order
        if SentFields.Contains('depth') then
            if IsDepthPriced() then
                ApplySentPriceAndDiscount();
        // AL cannot tell PATCH from PUT; both are logged as PATCH/PUT.
        IncomingRequestLogger.LogRecordWithMap('PATCH/PUT', Page::"Job Journal Line API Opt.", 'JobJournalLines', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"Job Journal Line API Opt.", 'PATCH/PUT');
        exit(true);
    end;

    trigger OnDeleteRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecordWithMap('DELETE', Page::"Job Journal Line API Opt.", 'JobJournalLines', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"Job Journal Line API Opt.", 'DELETE');
        exit(true);
    end;

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
        LogExtra: JsonObject;
        ErrorText: Text;
        DailyOptimizerSetup: Record "Daily Optimizer Setup";
        InvoiceAPIMgt: Codeunit "Invoice API Mgt. Opt.";
        RethrowLbl: Label '%1', Locked = true;
    begin
        // SentFields is cleared below, TryInsertJournalLine needs these
        // A unitPrice of 0 counts as not sent: some callers always send it
        UnitPriceSent := SentFields.Contains('unitPrice') and (SentUnitPrice <> 0);
        DepthSent := SentFields.Contains('depth');
        // A depth sent after unitPrice has repriced the line: keep the sent price
        if UnitPriceSent then
            Rec."Unit Price" := SentUnitPrice;
        // triggerPost and DayPlanningSystemId are page variables, not fields of Rec: add them to the log explicitly.
        if SentFields.Contains('triggerPost') then
            LogExtra.Add('triggerPost', TriggerPost);
        if SentFields.Contains('DayPlanningSystemId') then
            LogExtra.Add('DayPlanningSystemId', DayPlanningSystemId);
        if SentFields.Contains('DayPlanningItemSystemId') then
            LogExtra.Add('DayPlanningItemSystemId', DayPlanningItemSystemId);
        IncomingRequestLogger.LogRecordWithMapAndExtra('POST', Page::"Job Journal Line API Opt.", 'JobJournalLines', Rec, GetPayloadFieldMap(), SentFields, LogExtra);
        Clear(SentFields);

        // The body runs inside a TryFunction only to capture the error text for the log row; the SAME error is raised
        // again right after, so the caller's response and the rollback of the request are unchanged.
        if not TryInsertJournalLine() then begin
            ErrorText := GetLastErrorText();
            IncomingRequestLogger.MarkFailed(Page::"Job Journal Line API Opt.", ErrorText);
            Error(RethrowLbl, ErrorText);
        end;
        IncomingRequestLogger.MarkCompleted(Page::"Job Journal Line API Opt.", 'POST');

        // Not inside the TryFunction: the invoice routine commits before it sends the e-mail. An error here is the
        // error of the request (full rollback), as in the Invoices API.
        if TriggerPost and (not PostedDayPlannings.IsEmpty()) then begin
            DailyOptimizerSetup.SetLoadFields("Post and Send Invoice");
            if DailyOptimizerSetup.Get() then
                if DailyOptimizerSetup."Post and Send Invoice" then
                    InvoiceAPIMgt.ProcessDayPlannings(PostedDayPlannings);
        end;

        // BC must NOT insert again
        exit(false);
    end;

    [TryFunction]
    local procedure TryInsertJournalLine()
    var
        TempLine: Record "Job Journal Line" temporary;
        ExistingLine: Record "Job Journal Line";
        DayPlanning: Record "Day Planning";
        SkillCode: Record "Skill Code";
        DayPlanningJournalPost: Codeunit "DayPlanning Journal Post";
        NextLineNo: Integer;
        JobPlanningLine: Record "Job Planning Line";
        LinkedLine: Record "Job Journal Line";
        GuidVar: Guid;
        ItemGuid: Guid;
        JobRegister: Record "Job Register";
        GlobalSessionVar: Codeunit "Global Session Var Opt.";
        PlannedUnitCost: Decimal;
        PlannedUnitPrice: Decimal;
        PlannedLineDiscount: Decimal;
        ModifyRec: Boolean;
        ErrLbl: Label 'The specified Day Planning (System Id = %1) has already been posted and cannot be referenced in a Job Journal Line.';
        ItemNotMatchErr: Label 'The planned item line (System Id = %1) does not belong to this Day Planning, or its Type differs from the journal line.';
        ItemPostedErr: Label 'The planned item line (System Id = %1, Job No. = %2, Job Task No. = %3, Line No. = %4) has already been posted.';
        ItemInJournalErr: Label 'The planned item line (System Id = %1, Job No. = %2, Job Task No. = %3, Line No. = %4) is already linked to another Job Journal Line.';
    begin
        // Step 1: snapshot ALL incoming API data FIRST, before Rec is touched
        TempLine.Copy(Rec);
        TempLine.TestField("Journal Template Name");
        TempLine.TestField("Journal Batch Name");

        Evaluate(GuidVar, DayPlanningSystemId);
        DayPlanning.GetBySystemId(GuidVar);
        if DayPlanning.Posted and (TempLine.Type <> TempLine.Type::Item) then
            Error(ErrLbl, DayPlanningSystemId);

        // One Day Planning can have several journal lines, also of the same Type and No.: every posted line is a new one.
        // An existing line is only updated when the caller sends its "lineNo" (same Day Planning, Type and No.).
        ExistingLine.Reset();
        ExistingLine.SetRange("Journal Template Name", TempLine."Journal Template Name");
        ExistingLine.SetRange("Journal Batch Name", TempLine."Journal Batch Name");
        ExistingLine.SetRange("Line No.", TempLine."Line No.");
        ExistingLine.SetRange("Opt. DayPlanning Date", DayPlanning."Plan Date");
        ExistingLine.SetRange("Opt. DayPlanning Line No.", DayPlanning."Day Line No.");
        ExistingLine.SetRange(Type, TempLine.Type);
        ExistingLine.SetRange("No.", TempLine."No.");
        if (TempLine."Line No." <> 0) and ExistingLine.FindFirst() then begin
            // Modify path: load existing PK into Rec; payload comes from TempLine (incoming)
            ModifyRec := true;
            Rec := ExistingLine;
            // Old amounts would be read as entered by the user and turned into a line discount: recalculate them.
            Rec."Line Amount" := 0;
            Rec."Line Discount Amount" := 0;
            Rec."Line Discount %" := 0;
            Rec."Total Price" := 0;
        end else begin
            // Insert path: clear stale framework values and rebuild PK
            ModifyRec := false;
            Clear(Rec);
            Rec."Journal Template Name" := TempLine."Journal Template Name";
            Rec."Journal Batch Name" := TempLine."Journal Batch Name";
            if TempLine."Line No." <> 0 then
                NextLineNo := TempLine."Line No."
            else begin
                ExistingLine.Reset();
                ExistingLine.SetRange("Journal Template Name", Rec."Journal Template Name");
                ExistingLine.SetRange("Journal Batch Name", Rec."Journal Batch Name");
                if ExistingLine.FindLast() then
                    NextLineNo := ExistingLine."Line No." + 10000
                else
                    NextLineNo := 10000;
            end;
            Rec."Line No." := NextLineNo;
        end;

        // Apply incoming payload — TempLine always holds the API-submitted values
        Rec."Line Type" := TempLine."Line Type";
        Rec."Posting Date" := TempLine."Posting Date";
        Rec."Document Date" := TempLine."Document Date";
        Rec."Document No." := TempLine."Document No.";
        Rec."External Document No." := TempLine."External Document No.";

        Rec."Opt. DayPlanning Date" := DayPlanning."Plan Date";
        Rec."Opt. DayPlanning Line No." := DayPlanning."Day Line No.";
        Rec."Job No." := DayPlanning."Job No.";
        Rec."Job Task No." := DayPlanning."Job Task No.";
        // Skill is required by the posting check (EventSubs): use the submitted value, else the Day Planning's
        if TempLine.Skill <> '' then
            Rec.Skill := TempLine.Skill
        else
            Rec.Skill := DayPlanning.Skill;

        // Invoice Resource No. (also required by the posting check): submitted value, else the Skill Code's setup
        if TempLine."Invoice Resource No." <> '' then
            Rec."Invoice Resource No." := TempLine."Invoice Resource No."
        else begin
            SkillCode.Get(Rec.Skill);
            SkillCode.TestField("Invoice Resource No.");
            Rec."Invoice Resource No." := SkillCode."Invoice Resource No.";
        end;

        Rec.Type := TempLine.Type;
        Rec."No." := TempLine."No.";
        Rec.Description := TempLine.Description;
        Rec."Description 2" := TempLine."Description 2";
        Rec."Unit of Measure Code" := TempLine."Unit of Measure Code";
        Rec."Qty. per Unit of Measure" := TempLine."Qty. per Unit of Measure";
        Rec."Unit Cost" := TempLine."Unit Cost";
        Rec."Unit Price" := TempLine."Unit Price";
        Rec."Work Type Code" := TempLine."Work Type Code";
        Rec."Location Code" := TempLine."Location Code";
        Rec."Shortcut Dimension 1 Code" := TempLine."Shortcut Dimension 1 Code";
        Rec."Shortcut Dimension 2 Code" := TempLine."Shortcut Dimension 2 Code";
        Rec."Gen. Bus. Posting Group" := TempLine."Gen. Bus. Posting Group";
        Rec."Gen. Prod. Posting Group" := TempLine."Gen. Prod. Posting Group";
        // Before Quantity, so its price lookup sees the depth
        Rec.Depth := TempLine.Depth;
        // Planned item line sent by the caller: link this journal line to it, so posting consumes it (Job Usage Link)
        // instead of creating a new Job Planning Line.
        Rec."Job Planning Line No." := 0;
        if (TempLine.Type = TempLine.Type::Item) and (DayPlanningItemSystemId <> '') then begin
            Evaluate(ItemGuid, DayPlanningItemSystemId);
            JobPlanningLine.GetBySystemId(ItemGuid);
            if (JobPlanningLine."Job No." <> DayPlanning."Job No.") or
               (JobPlanningLine."Job Task No." <> DayPlanning."Job Task No.") or
               (JobPlanningLine."Day Planning Line No." <> DayPlanning."Day Line No.") or
               (JobPlanningLine.Type <> JobPlanningLine.Type::Item)
            then
                Error(ItemNotMatchErr, DayPlanningItemSystemId);
            // A usage-linked line never gets "Job Ledger Entry No."; a posted quantity is what shows it was consumed
            if (JobPlanningLine."Job Ledger Entry No." <> 0) or (JobPlanningLine."Qty. Posted" <> 0) then
                Error(ItemPostedErr, DayPlanningItemSystemId, JobPlanningLine."Job No.", JobPlanningLine."Job Task No.", JobPlanningLine."Line No.");
            LinkedLine.SetRange("Job No.", JobPlanningLine."Job No.");
            LinkedLine.SetRange("Job Task No.", JobPlanningLine."Job Task No.");
            LinkedLine.SetRange("Job Planning Line No.", JobPlanningLine."Line No.");
            if LinkedLine.FindSet() then
                repeat
                    if (LinkedLine."Journal Template Name" <> Rec."Journal Template Name") or
                       (LinkedLine."Journal Batch Name" <> Rec."Journal Batch Name") or
                       (LinkedLine."Line No." <> Rec."Line No.")
                    then
                        Error(ItemInJournalErr, DayPlanningItemSystemId, JobPlanningLine."Job No.", JobPlanningLine."Job Task No.", JobPlanningLine."Line No.");
                until LinkedLine.Next() = 0;
            // The planned line takes the payload quantity / depth, so posting leaves Remaining Qty. consistent
            if JobPlanningLine.Quantity <> TempLine.Quantity then begin
                // Validate(Quantity) looks the price up again: keep the planned cost, price and discount
                PlannedUnitCost := JobPlanningLine."Unit Cost";
                PlannedUnitPrice := JobPlanningLine."Unit Price";
                PlannedLineDiscount := JobPlanningLine."Line Discount %";
                JobPlanningLine.Validate(Quantity, TempLine.Quantity);
                JobPlanningLine.Validate("Unit Cost", PlannedUnitCost);
                JobPlanningLine.Validate("Unit Price", PlannedUnitPrice);
                JobPlanningLine.Validate("Line Discount %", PlannedLineDiscount);
            end;
            // Standard validation also requires Usage Link = true on the planning line; planned item lines are
            // created as Budget / Usage Link = No, so switch them to Billable / Usage Link (raw assignments, as codeunit 50607)
            JobPlanningLine."Usage Link" := true;
            if JobPlanningLine."Line Type" = JobPlanningLine."Line Type"::Budget then
                JobPlanningLine."Line Type" := JobPlanningLine."Line Type"::Billable;
            // "Line Type" is assigned without Validate (that would switch Usage Link off), so set its flags here:
            // without "Contract Line" the item can never be invoiced
            if JobPlanningLine."Line Type" = JobPlanningLine."Line Type"::Billable then begin
                JobPlanningLine."Contract Line" := true;
                JobPlanningLine."Schedule Line" := false;
            end;
            // Nothing is posted yet. A line without Usage Link has no remaining quantity, and posting would then add
            // the posted quantity on top of the planned one
            JobPlanningLine."Remaining Qty." := JobPlanningLine.Quantity;
            JobPlanningLine."Remaining Qty. (Base)" := JobPlanningLine."Quantity (Base)";
            if not DepthSent then
                JobPlanningLine.Depth := TempLine.Depth;
            if JobPlanningLine."Document No." <> TempLine."Document No." then
                JobPlanningLine.Validate("Document No.", TempLine."Document No.");
            JobPlanningLine.UpdateQtyToTransfer();
            JobPlanningLine.UpdateQtyToInvoice();
            JobPlanningLine.Modify();
            // Another actual depth than planned: reprice the planned line by it (after Modify, on a saved line)
            if DepthSent and (JobPlanningLine.Depth <> TempLine.Depth) then begin
                JobPlanningLine.Validate(Depth, TempLine.Depth);
                JobPlanningLine.Modify();
            end;
            Rec.Validate("Job Planning Line No.", JobPlanningLine."Line No.");
        end;
        // Quantity must go through Validate (last, after unit of measure, cost and price are set): it fills
        // "Quantity (Base)" and the total cost / line amount that the posting needs.
        Rec.Validate(Quantity, TempLine.Quantity);
        // Quantity has looked the price up again: a sent unitPrice is kept
        if UnitPriceSent then
            Rec.RevalidateUnitPrice(TempLine."Unit Price");
        Rec."Approved Project Manager" := TempLine."Approved Project Manager";

        // Validation
        Rec.TestField("Posting Date");
        Rec.TestField("Document No.");
        Rec.TestField("Opt. DayPlanning Date");
        Rec.TestField("Opt. DayPlanning Line No.");
        Rec.TestField("Job No.");
        Rec.TestField("Job Task No.");
        Rec.TestField(Quantity);
        Rec.TestField("Unit of Measure Code");
        if ModifyRec then
            Rec.Modify()
        else
            Rec.Insert(true);

        // If this is the last line, post the entire batch in one run
        if TriggerPost then begin
            // a Resource line must never be posted without the planned items of its Day Planning
            DayPlanningJournalPost.AddPlannedItemLinesToBatch(Rec."Journal Template Name", Rec."Journal Batch Name");
            CollectBatchDayPlannings(Rec."Journal Template Name", Rec."Journal Batch Name");
            PostBatchInline(Rec."Journal Template Name", Rec."Journal Batch Name");
            // the invoice step posts more registers: remember the journal's one for the response
            if JobRegister.FindLast() then
                GlobalSessionVar.SetUsageRegisterNo(JobRegister."No.");
        end;
    end;

    var
        DayPlanningSystemId: Text[50];
        DayPlanningItemSystemId: Text[50];
        TriggerPost: Boolean;
        UnitPriceSent: Boolean;
        DepthSent: Boolean;
        SentUnitPrice: Decimal;
        SentDiscountPct: Decimal;
        SentDiscountAmount: Decimal;
        PostedDayPlannings: Record "Day Planning" temporary;

    local procedure ApplySentPriceAndDiscount()
    var
        NewUnitPrice: Decimal;
    begin
        NewUnitPrice := Rec."Unit Price";
        if SentFields.Contains('unitPrice') then
            NewUnitPrice := SentUnitPrice;
        // The amount is recalculated from the percentage, so a sent amount is turned into its percentage
        if SentFields.Contains('lineDiscountPercentage') then
            Rec."Line Discount %" := SentDiscountPct
        else
            if SentFields.Contains('lineDiscountAmount') and (Rec.Quantity * NewUnitPrice <> 0) then
                Rec."Line Discount %" := Round(SentDiscountAmount / (Rec.Quantity * NewUnitPrice) * 100, 0.00001);
        Rec.RevalidateUnitPrice(NewUnitPrice);
    end;

    local procedure IsDepthPriced(): Boolean
    var
        DepthPricingMgt: Codeunit "Depth Pricing Mgt.";
    begin
        if Rec.Type <> Rec.Type::Item then
            exit(false);
        exit(DepthPricingMgt.IsEnabled());
    end;

    // Day Plannings (distinct) of the Resource lines of the batch, read before posting: posting deletes the journal lines
    local procedure CollectBatchDayPlannings(TemplateName: Code[10]; BatchName: Code[10])
    var
        JobJnlLine: Record "Job Journal Line";
        DayPlanning: Record "Day Planning";
    begin
        PostedDayPlannings.Reset();
        PostedDayPlannings.DeleteAll();
        JobJnlLine.SetRange("Journal Template Name", TemplateName);
        JobJnlLine.SetRange("Journal Batch Name", BatchName);
        JobJnlLine.SetRange(Type, JobJnlLine.Type::Resource);
        JobJnlLine.SetFilter("Opt. DayPlanning Line No.", '<>0');
        if JobJnlLine.FindSet() then
            repeat
                if DayPlanning.Get(JobJnlLine."Job No.", JobJnlLine."Job Task No.", JobJnlLine."Opt. DayPlanning Line No.") then begin
                    PostedDayPlannings := DayPlanning;
                    if PostedDayPlannings.Insert() then;
                end;
            until JobJnlLine.Next() = 0;
    end;

    [CommitBehavior(CommitBehavior::Ignore)]
    local procedure PostBatchInline(TemplateName: Code[10]; BatchName: Code[10])
    // CommitBehavior::Ignore suppresses any COMMIT calls inside Job Jnl.-Post Batch.
    // All posted ledger entries and journal line deletions accumulate in the current
    // transaction and are committed atomically when the HTTP response is sent.
    // Called only ONCE (on the last line), so all lines share a single Job Register entry.
    var
        JobJnlLine: Record "Job Journal Line";
        JobJnlLine2: Record "Job Journal Line";
        JobJnlPostBatch: Codeunit "Job Jnl.-Post Batch";
        NextLineNo: Integer;
    begin
        // //<< Test With Item (BORR)
        // JobJnlLine.Reset();
        // JobJnlLine.SetRange("Journal Template Name", TemplateName);
        // JobJnlLine.SetRange("Journal Batch Name", BatchName);
        // if JobJnlLine.FindFirst() then begin
        //     NextLineNo := JobJnlLine."Line No." + 10000;
        //     JobJnlLine2 := JobJnlLine;

        //     JobJnlLine2."Line No." := NextLineNo;
        //     JobJnlLine2.Type := JobJnlLine.Type::Item;
        //     JobJnlLine2.Validate("No.", 'BB010');
        //     JobJnlLine2.Validate(Quantity, 2);

        //     // Validation
        //     JobJnlLine2.TestField("Posting Date");
        //     JobJnlLine2.TestField("Document No.");
        //     JobJnlLine2.TestField("Opt. DayPlanning Date");
        //     JobJnlLine2.TestField("Opt. DayPlanning Line No.");
        //     JobJnlLine2.TestField("Job No.");
        //     JobJnlLine2.TestField("Job Task No.");
        //     JobJnlLine2.TestField(Quantity);
        //     JobJnlLine2.TestField("Unit of Measure Code");

        //     JobJnlLine2.Insert();
        // end;
        // //>>

        JobJnlLine.Reset();
        JobJnlLine.SetRange("Journal Template Name", TemplateName);
        JobJnlLine.SetRange("Journal Batch Name", BatchName);
        if JobJnlLine.FindFirst() then
            JobJnlPostBatch.Run(JobJnlLine);
    end;

    var
        SentFields: List of [Text];

    procedure GetPayloadFieldMap() FieldMap: Dictionary of [Text, Text]
    begin
        FieldMap.Add('SystemId', 'systemId');
        FieldMap.Add('Line No.', 'lineNo');
        FieldMap.Add('Line Type', 'lineType');
        FieldMap.Add('Posting Date', 'postingDate');
        FieldMap.Add('Document Date', 'documentDate');
        FieldMap.Add('Document No.', 'documentNo');
        FieldMap.Add('External Document No.', 'externalDocumentNo');
        FieldMap.Add('Job No.', 'jobNo');
        FieldMap.Add('Job Task No.', 'jobTaskNo');
        FieldMap.Add('Type', 'type');
        FieldMap.Add('No.', 'no');
        FieldMap.Add('Description', 'description');
        FieldMap.Add('Description 2', 'description2');
        FieldMap.Add('Quantity', 'quantity');
        FieldMap.Add('Unit of Measure Code', 'unitOfMeasureCode');
        FieldMap.Add('Unit Cost', 'unitCost');
        FieldMap.Add('Total Cost', 'totalCost');
        FieldMap.Add('Unit Cost (LCY)', 'unitCostLCY');
        FieldMap.Add('Total Cost (LCY)', 'totalCostLCY');
        FieldMap.Add('Unit Price', 'unitPrice');
        FieldMap.Add('Line Amount', 'lineAmount');
        FieldMap.Add('Line Discount Amount', 'lineDiscountAmount');
        FieldMap.Add('Line Discount %', 'lineDiscountPercentage');
        FieldMap.Add('Gen. Bus. Posting Group', 'genBusPostingGroup');
        FieldMap.Add('Gen. Prod. Posting Group', 'genProdPostingGroup');
        FieldMap.Add('Skill', 'skill');
        FieldMap.Add('Invoice Resource No.', 'invoiceResourceNo');
        FieldMap.Add('Approved Project Manager', 'approvedProjectManager');
        FieldMap.Add('Work Type Code', 'workTypeCode');
        FieldMap.Add('Location Code', 'locationCode');
        FieldMap.Add('Shortcut Dimension 1 Code', 'shortcutDimension1Code');
        FieldMap.Add('Shortcut Dimension 2 Code', 'shortcutDimension2Code');
    end;
}
