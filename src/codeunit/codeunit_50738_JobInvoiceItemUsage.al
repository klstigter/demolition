codeunit 50738 "Job Invoice Item Usage"
{
    Permissions = tabledata "Job Usage Link" = ri;

    // When invoicing / crediting Resource Job Planning Lines, also include the Item Job Planning Lines
    // that were posted together with the resource usage. Sequence:
    //   1. Resource Job Planning Line -> "Job Usage Link" -> Job Ledger Entry of the resource.
    //   2. Job Ledger Entries (Usage, Type = Item) with the same Job No., Job Task No., Day Planning Date/Line No.,
    //      Skill and Invoice Resource No.
    //   3. Each item ledger entry -> "Job Usage Link" -> Item Job Planning Line.
    //      Fallback when the item entry has no usage link (native posting writes no link for a plain Billable
    //      line): the Item planning line whose "Job Ledger Entry No." is that item ledger entry.
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Job Create-Invoice", 'OnCreateSalesInvoiceLinesOnBeforeJobPlanningLineFindSet', '', false, false)]
    local procedure AddRelatedItemLines(var JobPlanningLine: Record "Job Planning Line")
    var
        ResourceLine: Record "Job Planning Line";
        ItemLine: Record "Job Planning Line";
        TempItemLine: Record "Job Planning Line" temporary;
        TempAllLine: Record "Job Planning Line" temporary;
        ResourceUsageLink: Record "Job Usage Link";
        ItemUsageLink: Record "Job Usage Link";
        ResourceEntry: Record "Job Ledger Entry";
        ItemEntry: Record "Job Ledger Entry";
    begin
        ResourceLine.Copy(JobPlanningLine);
        ResourceLine.SetRange(Type, ResourceLine.Type::Resource);
        if ResourceLine.FindSet() then
            repeat
                ResourceUsageLink.SetRange("Job No.", ResourceLine."Job No.");
                ResourceUsageLink.SetRange("Job Task No.", ResourceLine."Job Task No.");
                ResourceUsageLink.SetRange("Line No.", ResourceLine."Line No.");
                if ResourceUsageLink.FindSet() then
                    repeat
                        if ResourceEntry.Get(ResourceUsageLink."Entry No.") then begin
                            ItemEntry.SetRange("Job No.", ResourceEntry."Job No.");
                            ItemEntry.SetRange("Job Task No.", ResourceEntry."Job Task No.");
                            ItemEntry.SetRange("Entry Type", ItemEntry."Entry Type"::Usage);
                            ItemEntry.SetRange(Type, ItemEntry.Type::Item);
                            ItemEntry.SetRange("Opt. DayPlanning Date", ResourceEntry."Opt. DayPlanning Date");
                            ItemEntry.SetRange("Opt. DayPlanning Line No.", ResourceEntry."Opt. DayPlanning Line No.");
                            ItemEntry.SetRange(Skill, ResourceEntry.Skill);
                            ItemEntry.SetRange("Invoice Resource No.", ResourceEntry."Invoice Resource No.");
                            if ItemEntry.FindSet() then
                                repeat
                                    ItemUsageLink.SetRange("Entry No.", ItemEntry."Entry No.");
                                    if ItemUsageLink.FindSet() then
                                        repeat
                                            if ItemLine.Get(ItemUsageLink."Job No.", ItemUsageLink."Job Task No.", ItemUsageLink."Line No.") then
                                                AddItemLine(ItemLine, TempItemLine);
                                        until ItemUsageLink.Next() = 0;

                                    ItemLine.Reset();
                                    ItemLine.SetRange("Job No.", ItemEntry."Job No.");
                                    ItemLine.SetRange("Job Task No.", ItemEntry."Job Task No.");
                                    ItemLine.SetRange("Job Ledger Entry No.", ItemEntry."Entry No.");
                                    if ItemLine.FindSet() then
                                        repeat
                                            AddItemLine(ItemLine, TempItemLine);
                                        until ItemLine.Next() = 0;
                                    ItemLine.Reset();
                                until ItemEntry.Next() = 0;
                        end;
                    until ResourceUsageLink.Next() = 0;
            until ResourceLine.Next() = 0;

        if TempItemLine.IsEmpty() then
            exit;

        // Collect the lines already in the set plus the item lines, then rebuild the set as marked records only,
        // on a record without any leftover filter (a leftover filter, e.g. on "No.", would hide the item lines).
        ResourceLine.Reset();
        ResourceLine.Copy(JobPlanningLine);
        if ResourceLine.FindSet() then
            repeat
                TempAllLine := ResourceLine;
                TempAllLine.Insert();
            until ResourceLine.Next() = 0;

        TempItemLine.FindSet();
        repeat
            // These lines are transferred into the sales document right after this event: link them to their
            // item ledger entry now (same transaction, rolled back with the invoice if the transfer fails).
            LinkItemLine(TempItemLine, TempItemLine."Job Ledger Entry No.");
            TempAllLine := TempItemLine;
            if TempAllLine.Insert() then;
        until TempItemLine.Next() = 0;

        JobPlanningLine.Reset();
        JobPlanningLine.ClearMarks();
        TempAllLine.FindSet();
        repeat
            JobPlanningLine.Get(TempAllLine."Job No.", TempAllLine."Job Task No.", TempAllLine."Line No.");
            JobPlanningLine.Mark(true);
        until TempAllLine.Next() = 0;
        JobPlanningLine.MarkedOnly(true);
    end;

    // Called by codeunit 50607 when "Create Planning Lines for Invoice" creates the resource planning line:
    // links the Item planning lines of the matching item ledger entries (same Job, Task, Day Planning Date/Line,
    // Skill and Invoice Resource No. as the given resource entries) to their item ledger entry.
    procedure LinkItemEntries(ResourceEntryNos: List of [Integer])
    var
        ResourceEntry: Record "Job Ledger Entry";
        ItemEntry: Record "Job Ledger Entry";
        ItemLine: Record "Job Planning Line";
        ResourceEntryNo: Integer;
    begin
        foreach ResourceEntryNo in ResourceEntryNos do
            if ResourceEntry.Get(ResourceEntryNo) then begin
                ItemEntry.SetRange("Job No.", ResourceEntry."Job No.");
                ItemEntry.SetRange("Job Task No.", ResourceEntry."Job Task No.");
                ItemEntry.SetRange("Entry Type", ItemEntry."Entry Type"::Usage);
                ItemEntry.SetRange(Type, ItemEntry.Type::Item);
                ItemEntry.SetRange("Opt. DayPlanning Date", ResourceEntry."Opt. DayPlanning Date");
                ItemEntry.SetRange("Opt. DayPlanning Line No.", ResourceEntry."Opt. DayPlanning Line No.");
                ItemEntry.SetRange(Skill, ResourceEntry.Skill);
                ItemEntry.SetRange("Invoice Resource No.", ResourceEntry."Invoice Resource No.");
                if ItemEntry.FindSet() then
                    repeat
                        ItemLine.Reset();
                        ItemLine.SetRange("Job No.", ItemEntry."Job No.");
                        ItemLine.SetRange("Job Task No.", ItemEntry."Job Task No.");
                        ItemLine.SetRange("Job Ledger Entry No.", ItemEntry."Entry No.");
                        if ItemLine.FindSet() then
                            repeat
                                LinkItemLine(ItemLine, ItemEntry."Entry No.");
                            until ItemLine.Next() = 0;
                    until ItemEntry.Next() = 0;
            end;
    end;

    // Sales invoice / credit memo line of an Item that comes from a posted Job Ledger Entry:
    // Description = "<Item Description> <Depth>", Depth taken from that Job Ledger Entry (the entry the Item planning
    // line was created from, "Job Ledger Entry No."). A blank / zero Depth leaves the description as it is.
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Job Create-Invoice", 'OnAfterCreateSalesLine', '', false, false)]
    local procedure AppendDepthToItemDescription(var SalesLine: Record "Sales Line"; var JobPlanningLine: Record "Job Planning Line")
    var
        JobLedgerEntry: Record "Job Ledger Entry";
        Depth: Decimal;
    begin
        if SalesLine.Type <> SalesLine.Type::Item then
            exit;
        if JobPlanningLine."Job Ledger Entry No." <> 0 then begin
            if not JobLedgerEntry.Get(JobPlanningLine."Job Ledger Entry No.") then
                exit;
            if JobLedgerEntry."Opt. DayPlanning Line No." = 0 then
                exit;
            Depth := JobLedgerEntry.Depth;
        end else begin
            // A planned item line consumed by the posting has no "Job Ledger Entry No.": it carries the posted Depth itself
            if (JobPlanningLine."Day Planning Line No." = 0) or (JobPlanningLine."Qty. Posted" = 0) then
                exit;
            Depth := JobPlanningLine.Depth;
        end;
        if Depth = 0 then
            exit;
        SalesLine.Description := CopyStr(SalesLine.Description + ' ' + Format(Depth), 1, MaxStrLen(SalesLine.Description));
        SalesLine.Modify();
    end;

    // Native posting writes no Job Usage Link for a plain Billable item line. Insert the plain link row (same as
    // codeunit 50607 does for resource lines, no quantity side effects) so "Show Linked Project Planning Lines"
    // on the Job Ledger Entries page works for the item entry.
    local procedure LinkItemLine(ItemLine: Record "Job Planning Line"; EntryNo: Integer)
    var
        JobUsageLink: Record "Job Usage Link";
    begin
        // No entry no.: a consumed planned line, the posting already wrote its Job Usage Link
        if (ItemLine.Type <> ItemLine.Type::Item) or (EntryNo = 0) then
            exit;
        if JobUsageLink.Get(ItemLine."Job No.", ItemLine."Job Task No.", ItemLine."Line No.", EntryNo) then
            exit;
        JobUsageLink.Init();
        JobUsageLink."Job No." := ItemLine."Job No.";
        JobUsageLink."Job Task No." := ItemLine."Job Task No.";
        JobUsageLink."Line No." := ItemLine."Line No.";
        JobUsageLink."Entry No." := EntryNo;
        JobUsageLink.Insert(true);
    end;

    local procedure AddItemLine(ItemLine: Record "Job Planning Line"; var TempItemLine: Record "Job Planning Line" temporary)
    begin
        if (ItemLine.Type = ItemLine.Type::Item) and
           (ItemLine."Line Type" in [ItemLine."Line Type"::Billable, ItemLine."Line Type"::"Both Budget and Billable"]) and
           (ItemLine."Qty. to Transfer to Invoice" <> 0)
        then
            if not TempItemLine.Get(ItemLine."Job No.", ItemLine."Job Task No.", ItemLine."Line No.") then begin
                TempItemLine := ItemLine;
                TempItemLine.Insert();
            end;
    end;
}
