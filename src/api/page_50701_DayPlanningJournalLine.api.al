page 50701 "DayPlanningJournalLineApi Opt"
{
    PageType = API;
    Caption = 'DayPlanning Journal Line API Optimization';
    APIPublisher = 'BC365Optimizer';
    APIGroup = 'Planning';
    APIVersion = 'v1.0';
    EntityName = 'DayPlanningJournalLine';
    EntitySetName = 'DayPlanningJournalLines';
    SourceTable = "DayPlanning Journal Line";
    DelayedInsert = true;
    ODataKeyFields = SystemId;

    layout
    {
        area(Content)
        {
            repeater(GroupName)
            {
                field(systemId; Rec.SystemId)
                {
                    Caption = 'System Id';
                    trigger OnValidate()
                    begin
                        SentFields.Add('systemId');
                    end;
                }
                field(templateName; Rec."Template Name")
                {
                    Caption = 'Template Name';
                    trigger OnValidate()
                    begin
                        SentFields.Add('templateName');
                    end;
                }
                field(batchName; Rec."Batch Name")
                {
                    Caption = 'Batch Name';
                    trigger OnValidate()
                    begin
                        SentFields.Add('batchName');
                    end;
                }
                field(dayPlanningDate; Rec."DayPlanning Date")
                {
                    Caption = 'DayPlanning Date';
                    trigger OnValidate()
                    begin
                        SentFields.Add('dayPlanningDate');
                    end;
                }
                field(dayPlanningLineNo_; Rec."DayPlanning Line No.")
                {
                    Caption = 'DayPlanning Line No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('dayPlanningLineNo_');
                    end;
                }
                field(documentNo_; Rec."Document No.")
                {
                    Caption = 'Document No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('documentNo_');
                    end;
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
                field(resourceNo_; Rec."Resource No.")
                {
                    Caption = 'Resource No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('resourceNo_');
                    end;
                }
                field(hours; Rec.Hours)
                {
                    Caption = 'Hours';
                    trigger OnValidate()
                    begin
                        SentFields.Add('hours');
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
                field(invoiceResourceNo_; Rec."Invoice Resource No.")
                {
                    Caption = 'Invoice Resource No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('invoiceResourceNo_');
                    end;
                }
                field(globalDimension1Code; Rec."Global Dimension 1 Code")
                {
                    Caption = 'Global Dimension 1 Code';
                    trigger OnValidate()
                    begin
                        SentFields.Add('globalDimension1Code');
                    end;
                }
                field(globalDimension2Code; Rec."Global Dimension 2 Code")
                {
                    Caption = 'Global Dimension 2 Code';
                    trigger OnValidate()
                    begin
                        SentFields.Add('globalDimension2Code');
                    end;
                }
                field(dimensionSetId; Rec."Dimension Set ID")
                {
                    Caption = 'Dimension Set ID';
                    trigger OnValidate()
                    begin
                        SentFields.Add('dimensionSetId');
                    end;
                }
            }
        }
    }

    trigger OnModifyRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        // AL cannot tell PATCH from PUT; both are logged as PATCH/PUT.
        IncomingRequestLogger.LogRecordWithMap('PATCH/PUT', Page::"DayPlanningJournalLineApi Opt", 'DayPlanningJournalLines', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"DayPlanningJournalLineApi Opt", 'PATCH/PUT');
        exit(true);
    end;

    trigger OnDeleteRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecordWithMap('DELETE', Page::"DayPlanningJournalLineApi Opt", 'DayPlanningJournalLines', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"DayPlanningJournalLineApi Opt", 'DELETE');
        exit(true);
    end;

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecordWithMap('POST', Page::"DayPlanningJournalLineApi Opt", 'DayPlanningJournalLines', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        Rec.TestField("Template Name");
        Rec.TestField("Batch Name");
        Rec.TestField("DayPlanning Line No.");
        IncomingRequestLogger.MarkCompleted(Page::"DayPlanningJournalLineApi Opt", 'POST');
        exit(true);
    end;

    var
        SentFields: List of [Text];

    procedure GetPayloadFieldMap() FieldMap: Dictionary of [Text, Text]
    begin
        FieldMap.Add('SystemId', 'systemId');
        FieldMap.Add('Template Name', 'templateName');
        FieldMap.Add('Batch Name', 'batchName');
        FieldMap.Add('DayPlanning Date', 'dayPlanningDate');
        FieldMap.Add('DayPlanning Line No.', 'dayPlanningLineNo_');
        FieldMap.Add('Document No.', 'documentNo_');
        FieldMap.Add('Job No.', 'jobNo_');
        FieldMap.Add('Job Task No.', 'jobTaskNo_');
        FieldMap.Add('Resource No.', 'resourceNo_');
        FieldMap.Add('Hours', 'hours');
        FieldMap.Add('Skill', 'skill');
        FieldMap.Add('Invoice Resource No.', 'invoiceResourceNo_');
        FieldMap.Add('Global Dimension 1 Code', 'globalDimension1Code');
        FieldMap.Add('Global Dimension 2 Code', 'globalDimension2Code');
        FieldMap.Add('Dimension Set ID', 'dimensionSetId');
    end;
}
