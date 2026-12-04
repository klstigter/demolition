// Item lines of Day Plannings (Job Planning Line, Type = Item, "Day Planning Line No." filled).
// Only GET and DELETE are allowed.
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
    InsertAllowed = false;
    ModifyAllowed = false;
    DeleteAllowed = true;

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
                    Editable = false;
                }
                field(jobTaskNo_; Rec."Job Task No.")
                {
                    Caption = 'Job Task No.';
                    Editable = false;
                }
                field(lineNo; Rec."Line No.")
                {
                    Caption = 'Line No.';
                    Editable = false;
                }
                field(dayPlanningLineNo; Rec."Day Planning Line No.")
                {
                    Caption = 'Day Planning Line No.';
                    Editable = false;
                }
                field(dayPlanningSystemId; DayPlanningSystemId)
                {
                    Caption = 'Day Planning System Id';
                    Editable = false;
                }
                field(type; Rec.Type)
                {
                    Caption = 'Type';
                    Editable = false;
                }
                field(no; Rec."No.")
                {
                    Caption = 'No.';
                    Editable = false;
                }
                field(description; Rec.Description)
                {
                    Caption = 'Description';
                    Editable = false;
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

    trigger OnDeleteRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecord('DELETE', Page::"DayPlanningItemApi Opt", 'dayPlanningItems', Rec);
        IncomingRequestLogger.MarkCompleted(Page::"DayPlanningItemApi Opt", 'DELETE');
        exit(true);
    end;

    var
        DayPlanningSystemId: Guid;
}
