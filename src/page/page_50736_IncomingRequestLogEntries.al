page 50736 "Incoming Request Log Entries"
{
    PageType = List;
    ApplicationArea = All;
    UsageCategory = Lists;
    SourceTable = "Incoming Request Log Entry";
    Caption = 'Incoming Request Log Entries';
    SourceTableView = sorting("Entry No.") order(descending);

    layout
    {
        area(Content)
        {
            repeater(Log)
            {
                field("Entry No."; Rec."Entry No.")
                {
                    ApplicationArea = All;
                }
                field("Request DateTime"; Rec."Request DateTime")
                {
                    ApplicationArea = All;
                }
                field("User ID"; Rec."User ID")
                {
                    ApplicationArea = All;
                }
                field(Method; Rec.Method)
                {
                    ApplicationArea = All;
                }
                field("API Page Name"; Rec."API Page Name")
                {
                    ApplicationArea = All;
                }
                field("API Page ID"; Rec."API Page ID")
                {
                    ApplicationArea = All;
                }
                field("Request ID"; Rec."Request ID")
                {
                    ApplicationArea = All;
                    Width = 6;
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(ShowPayload)
            {
                Caption = 'Show Payload';
                ToolTip = 'Show the JSON payload reconstructed for this request.';
                ApplicationArea = All;
                Image = View;

                trigger OnAction()
                begin
                    Message(Rec.GetPayloadText());
                end;
            }
            action(ShowFullRequestPayload)
            {
                Caption = 'Show Full Request Payload';
                ToolTip = 'Show one JSON with the payloads of all entries that share the Request ID of the selected row.';
                ApplicationArea = All;
                Image = ViewDetails;

                trigger OnAction()
                begin
                    Message(BuildFullRequestPayload());
                end;
            }
        }
        area(Promoted)
        {
            actionref(ShowPayload_Promoted; ShowPayload)
            {
            }
            actionref(ShowFullRequestPayload_Promoted; ShowFullRequestPayload)
            {
            }
        }
    }

    local procedure BuildFullRequestPayload(): Text
    var
        LogEntry: Record "Incoming Request Log Entry";
        Result: JsonObject;
        Entries: JsonArray;
        Entry: JsonObject;
        PayloadObj: JsonObject;
        PayloadText: Text;
        ResultText: Text;
    begin
        Result.Add('requestId', Format(Rec."Request ID", 0, 4));
        LogEntry.SetCurrentKey("Request ID");
        LogEntry.SetRange("Request ID", Rec."Request ID");
        if LogEntry.FindSet() then
            repeat
                Clear(Entry);
                Entry.Add('entryNo', LogEntry."Entry No.");
                Entry.Add('method', LogEntry.Method);
                Entry.Add('apiPage', LogEntry."API Page Name");
                PayloadText := LogEntry.GetPayloadText();
                Clear(PayloadObj);
                if PayloadObj.ReadFrom(PayloadText) then
                    Entry.Add('payload', PayloadObj)
                else
                    Entry.Add('payload', PayloadText);
                Entries.Add(Entry);
            until LogEntry.Next() = 0;
        Result.Add('entries', Entries);
        Result.WriteTo(ResultText);
        exit(ResultText);
    end;
}
