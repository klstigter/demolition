// Item lines of Day Plannings (Job Planning Line, Type = Item, "Day Planning Line No." filled).
page 50743 "DayPlanningItemApi Opt"
{
    PageType = API;
    Caption = 'Day Planning Item API';
    APIPublisher = 'BC365Optimizer';
    APIGroup = 'Planning';
    APIVersion = 'v1.0';
    EntityName = 'dayPlanningItem';
    EntitySetName = 'dayPlanningItems';
    SourceTable = "Job Planning Line";
    SourceTableView = where(Type = const(Item), "Day Planning Line No." = filter(<> 0));
    DelayedInsert = true;
    ODataKeyFields = SystemId;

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
                }
                field(jobNo_; Rec."Job No.")
                {
                    Caption = 'Job No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('jobNo_');
                    end;
                }
                field(jobTaskNo_; Rec."Job Task No.")
                {
                    Caption = 'Job Task No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('jobTaskNo_');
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
                field(dayPlanningLineNo; Rec."Day Planning Line No.")
                {
                    Caption = 'Day Planning Line No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('dayPlanningLineNo');
                    end;
                }
                // Alternative to jobNo_ + jobTaskNo_ + dayPlanningLineNo: send it before "no".
                field(dayPlanningSystemId; DayPlanningSystemId)
                {
                    Caption = 'Day Planning System Id';
                    trigger OnValidate()
                    begin
                        SentFields.Add('dayPlanningSystemId');
                        ApplyDayPlanningSystemId();
                    end;
                }
                field(type; Rec.Type)
                {
                    Caption = 'Type';
                    trigger OnValidate()
                    begin
                        Rec.TestField(Type, Rec.Type::Item);
                        SentFields.Add('type');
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
                field(unitCost; Rec."Unit Cost")
                {
                    Caption = 'Unit Cost';
                    trigger OnValidate()
                    begin
                        SentFields.Add('unitCost');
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
                    Editable = false;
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
            }
        }
    }

    trigger OnAfterGetRecord()
    var
        DayPlanning: Record "Day Planning";
    begin
        Clear(DayPlanningSystemId);
        DayPlanning.SetLoadFields(SystemId);
        if DayPlanning.Get(Rec."Job No.", Rec."Job Task No.", Rec."Day Planning Line No.") then
            DayPlanningSystemId := DayPlanning.SystemId;
    end;

    trigger OnNewRecord(BelowxRec: Boolean)
    begin
        Clear(DayPlanningSystemId);
        Rec.Type := Rec.Type::Item;
        Rec."Line No." := -1; // the API framework rejects a zero key before OnInsertRecord; replaced there when still untouched
    end;

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        // A depth sent after unitPrice has repriced the line: the sent price wins
        if SentFields.Contains('unitPrice') then
            Rec."Unit Price" := SentUnitPrice;
        IncomingRequestLogger.LogRecordWithMapAndExtra('POST', Page::"DayPlanningItemApi Opt", 'dayPlanningItems', Rec, GetPayloadFieldMap(), SentFields, GetLogExtra());
        BuildNewLine();
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"DayPlanningItemApi Opt", 'POST');
        exit(true);
    end;

    trigger OnModifyRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        // A sent depth reprices the line: a sent unitPrice wins, whatever the payload order
        if SentFields.Contains('depth') then
            if IsDepthPriced() then
                if SentFields.Contains('unitPrice') then
                    Rec.RevalidateUnitPrice(SentUnitPrice)
                else
                    Rec.RevalidateUnitPrice(Rec."Unit Price");
        // AL cannot tell PATCH from PUT; both are logged as PATCH/PUT.
        IncomingRequestLogger.LogRecordWithMapAndExtra('PATCH/PUT', Page::"DayPlanningItemApi Opt", 'dayPlanningItems', Rec, GetPayloadFieldMap(), SentFields, GetLogExtra());
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"DayPlanningItemApi Opt", 'PATCH/PUT');
        exit(true);
    end;

    trigger OnDeleteRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecord('DELETE', Page::"DayPlanningItemApi Opt", 'dayPlanningItems', Rec);
        IncomingRequestLogger.MarkCompleted(Page::"DayPlanningItemApi Opt", 'DELETE');
        exit(true);
    end;

    local procedure IsDepthPriced(): Boolean
    var
        DepthPricingMgt: Codeunit "Depth Pricing Mgt.";
    begin
        exit(DepthPricingMgt.IsEnabled());
    end;

    local procedure ApplyDayPlanningSystemId()
    var
        DayPlanning: Record "Day Planning";
        OtherTaskErr: Label 'The Day Planning belongs to project %1, task %2, not to project %3, task %4.', Comment = '%1 %2 = project and task of the Day Planning, %3 %4 = project and task of the line';
    begin
        DayPlanning.GetBySystemId(DayPlanningSystemId);
        if ((Rec."Job No." <> '') and (Rec."Job No." <> DayPlanning."Job No.")) or
           ((Rec."Job Task No." <> '') and (Rec."Job Task No." <> DayPlanning."Job Task No."))
        then
            Error(OtherTaskErr, DayPlanning."Job No.", DayPlanning."Job Task No.", Rec."Job No.", Rec."Job Task No.");
        Rec."Job No." := DayPlanning."Job No.";
        Rec."Job Task No." := DayPlanning."Job Task No.";
        Rec."Day Planning Line No." := DayPlanning."Day Line No.";
    end;

    // Same defaults as the item lines on the Day Planning Card. The line is built again from the received values,
    // so the order of the fields in the payload cannot overwrite a sent value with a default.
    local procedure BuildNewLine()
    var
        Incoming: Record "Job Planning Line";
        PreviousLine: Record "Job Planning Line";
        DayPlanning: Record "Day Planning";
        APIKeyMgt: Codeunit "API Key Mgt Opt.";
        LineNo: Integer;
    begin
        Incoming := Rec;
        Incoming.TestField("Job No.");
        Incoming.TestField("Job Task No.");
        Incoming.TestField("Day Planning Line No.");
        Incoming.TestField("No.");
        DayPlanning.Get(Incoming."Job No.", Incoming."Job Task No.", Incoming."Day Planning Line No.");

        LineNo := Incoming."Line No.";
        if (LineNo = -1) or (LineNo = 0) then
            LineNo := APIKeyMgt.GetNextJobPlanningLineNo(Incoming."Job No.", Incoming."Job Task No.");

        Rec.Init();
        Rec."Job No." := Incoming."Job No.";
        Rec."Job Task No." := Incoming."Job Task No.";
        Rec."Line No." := LineNo;
        Rec.SetUpNewLine(PreviousLine);
        Rec.Type := Rec.Type::Item;
        // Before "No." and Quantity, so their price lookup sees the depth
        Rec.Depth := Incoming.Depth;
        // Planned items are Billable lines by default.
        Rec.Validate("Line Type", Rec."Line Type"::Billable);
        if DayPlanning."Plan Date" <> 0D then
            Rec.Validate("Planning Date", DayPlanning."Plan Date");
        if SentFields.Contains('documentNo') then
            Rec.Validate("Document No.", Incoming."Document No.");
        Rec.Validate("No.", Incoming."No.");
        if SentFields.Contains('unitOfMeasureCode') then
            Rec.Validate("Unit of Measure Code", Incoming."Unit of Measure Code");
        if SentFields.Contains('quantity') then
            Rec.Validate(Quantity, Incoming.Quantity);
        if SentFields.Contains('unitCost') then
            Rec.Validate("Unit Cost", Incoming."Unit Cost");
        if SentFields.Contains('unitPrice') then
            Rec.Validate("Unit Price", Incoming."Unit Price");
        if SentFields.Contains('description') then
            Rec.Description := Incoming.Description;
        Rec."Day Planning Line No." := DayPlanning."Day Line No.";
        DayPlanningSystemId := DayPlanning.SystemId;
    end;

    // dayPlanningSystemId is a page variable, not a field of Rec: add it to the request log explicitly.
    local procedure GetLogExtra() LogExtra: JsonObject
    begin
        if SentFields.Contains('dayPlanningSystemId') then
            LogExtra.Add('dayPlanningSystemId', Format(DayPlanningSystemId, 0, 4));
    end;

    local procedure GetPayloadFieldMap() FieldMap: Dictionary of [Text, Text]
    begin
        FieldMap.Add('Job No.', 'jobNo_');
        FieldMap.Add('Job Task No.', 'jobTaskNo_');
        FieldMap.Add('Line No.', 'lineNo');
        FieldMap.Add('Day Planning Line No.', 'dayPlanningLineNo');
        FieldMap.Add('Type', 'type');
        FieldMap.Add('Document No.', 'documentNo');
        FieldMap.Add('No.', 'no');
        FieldMap.Add('Description', 'description');
        FieldMap.Add('Quantity', 'quantity');
        FieldMap.Add('Unit of Measure Code', 'unitOfMeasureCode');
        FieldMap.Add('Unit Cost', 'unitCost');
        FieldMap.Add('Unit Price', 'unitPrice');
        FieldMap.Add('Depth', 'depth');
    end;

    var
        DayPlanningSystemId: Guid;
        SentFields: List of [Text];
        SentUnitPrice: Decimal;
}
