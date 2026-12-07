codeunit 50601 "Global Session Var Opt."
{
    SingleInstance = True;

    trigger OnRun()
    begin

    end;

    var
        JobNo: Code[20];
        DayPlanningTemp: Record "Day Planning" temporary;
        HeaderInsertPending: Boolean;
        PostResults: JsonArray;
        InvoicePendingEntryNos: List of [Integer];
        InvoiceLinesCreated: Integer;
        InvoiceProcessedCount: Integer;
        InvoiceAlreadyLinkedCount: Integer;
        InvoiceDocuments: JsonArray;
        InvoiceRan: Boolean;
        UsageRegisterNo: Integer;

    procedure AddInvoiceDocument(InvoiceDocument: JsonObject)
    begin
        InvoiceDocuments.Add(InvoiceDocument.Clone().AsObject());
    end;

    procedure GetInvoiceDocuments(): JsonArray
    begin
        exit(InvoiceDocuments.Clone().AsArray());
    end;

    // "Invoices" API (pages 50738/50739): Job Ledger Entries collected by the lines, and the totals of the planning lines made from them
    procedure ResetInvoiceRequest()
    begin
        UsageRegisterNo := 0;
        Clear(InvoicePendingEntryNos);
        InvoiceLinesCreated := 0;
        InvoiceProcessedCount := 0;
        InvoiceAlreadyLinkedCount := 0;
        Clear(InvoiceDocuments);
        InvoiceRan := false;
    end;

    procedure SetInvoiceRan(Ran: Boolean)
    begin
        InvoiceRan := Ran;
    end;

    procedure WasInvoiceRun(): Boolean
    begin
        exit(InvoiceRan);
    end;

    procedure AddInvoiceEntryNo(EntryNo: Integer)
    begin
        if not InvoicePendingEntryNos.Contains(EntryNo) then
            InvoicePendingEntryNos.Add(EntryNo);
    end;

    // Returns the collected entries and empties the list, so they are only processed once
    procedure TakeInvoiceEntryNos() EntryNos: List of [Integer]
    var
        EntryNo: Integer;
    begin
        foreach EntryNo in InvoicePendingEntryNos do
            EntryNos.Add(EntryNo);
        Clear(InvoicePendingEntryNos);
    end;

    procedure AddInvoiceResult(LinesCreated: Integer; ProcessedCount: Integer; AlreadyLinkedCount: Integer)
    begin
        InvoiceLinesCreated += LinesCreated;
        InvoiceProcessedCount += ProcessedCount;
        InvoiceAlreadyLinkedCount += AlreadyLinkedCount;
    end;

    procedure GetInvoiceResult(var LinesCreated: Integer; var ProcessedCount: Integer; var AlreadyLinkedCount: Integer)
    begin
        LinesCreated := InvoiceLinesCreated;
        ProcessedCount := InvoiceProcessedCount;
        AlreadyLinkedCount := InvoiceAlreadyLinkedCount;
    end;

    procedure ResetPostResults()
    begin
        Clear(PostResults);
    end;

    procedure AddPostResult(ResultLine: JsonObject)
    begin
        PostResults.Add(ResultLine);
    end;

    procedure GetPostResultsText(ArrayName: Text): Text
    var
        ResultJson: JsonObject;
        ResultText: Text;
    begin
        ResultJson.Add(ArrayName, PostResults);
        ResultJson.WriteTo(ResultText);
        exit(ResultText);
    end;

    procedure SetJobNo(NewJobNo: Code[20])
    begin
        JobNo := NewJobNo;
    end;

    procedure GetJobNo(): Code[20]
    begin
        exit(JobNo);
    end;

    procedure SetHeaderInsertPending(Pending: Boolean)
    begin
        HeaderInsertPending := Pending;
    end;

    procedure IsHeaderInsertPending(): Boolean
    begin
        exit(HeaderInsertPending);
    end;

    procedure ResetDayPlanningTemp()
    begin
        DayPlanningTemp.Reset();
        DayPlanningTemp.DeleteAll();
    end;

    procedure SetDayPlanningTemp(DayPlanning: Record "Day Planning")
    begin
        DayPlanningTemp := DayPlanning;
        if DayPlanningTemp.Insert() then;
    end;

    procedure GetDayPlanningTemp(var pDayPlanningTemp: Record "Day Planning" temporary)
    begin
        pDayPlanningTemp.Reset();
        pDayPlanningTemp.DeleteAll();
        DayPlanningTemp.Reset();
        if DayPlanningTemp.FindSet() then
            repeat
                pDayPlanningTemp := DayPlanningTemp;
                if pDayPlanningTemp.Insert() then;
            until DayPlanningTemp.Next() = 0;
    end;

    procedure SetUsageRegisterNo(NewRegisterNo: Integer)
    begin
        UsageRegisterNo := NewRegisterNo;
    end;

    procedure GetUsageRegisterNo(): Integer
    begin
        exit(UsageRegisterNo);
    end;
}