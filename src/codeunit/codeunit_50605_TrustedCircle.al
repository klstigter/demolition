// API Integeration for Exposing API Pages
codeunit 50605 "API Record Exposed Mgt."
{
    trigger OnRun()
    begin
    end;

    var
        DailyOptimizerSetup: Record "Daily Optimizer Setup";

    local procedure GetApiFieldName(APIPageNo: Integer;
                                    TableNo: Integer;
                                    FieldNo: Integer;
                                    var ControlName: Text): Boolean
    var
        PageControlField: Record "Page Control Field";
    begin
        PageControlField.SetRange(PageNo, APIPageNo);
        PageControlField.SetRange(TableNo, TableNo);
        PageControlField.SetRange(FieldNo, FieldNo);
        if not PageControlField.FindFirst() then
            exit(false);
        ControlName := PageControlField.ControlName;
        exit(true);
    end;

    // Reads the full UTF8 text of the blob fields configured in "API Record Exposed" (key = field no.); other blobs are not read.
    [InherentPermissions(PermissionObjectType::TableData, Database::"API Record Exposed Opti", 'R')]
    procedure ReadMappedBlobTexts(RecRef: RecordRef; var BlobTexts: Dictionary of [Integer, Text])
    var
        APIRecordExposed: Record "API Record Exposed Opti";
        FieldNo: Integer;
    begin
        Clear(BlobTexts);
        APIRecordExposed.SetRange("Table ID", RecRef.Number());
        APIRecordExposed.SetFilter("Blob Field Exposed 1", '<>0');
        if APIRecordExposed.FindSet() then
            repeat
                FieldNo := APIRecordExposed."Blob Field Exposed 1";
                if IsBlobField(RecRef, FieldNo) and not BlobTexts.ContainsKey(FieldNo) then
                    BlobTexts.Add(FieldNo, ReadBlobText(RecRef.Field(FieldNo)));
            until APIRecordExposed.Next() = 0;
    end;

    // A stale or invalid configured field number must never fail a user's save.
    local procedure IsBlobField(RecRef: RecordRef; FieldNo: Integer): Boolean
    var
        FldRef: FieldRef;
    begin
        if not RecRef.FieldExist(FieldNo) then
            exit(false);
        FldRef := RecRef.Field(FieldNo);
        exit((FldRef.Class() = FieldClass::Normal) and (FldRef.Type() = FieldType::Blob));
    end;

    // "Long Description" -> "longDescription"
    local procedure ToCamelCase(FieldName: Text) Result: Text
    var
        Word: Text;
    begin
        foreach Word in FieldName.Split(' ', '.', '-', '_', '/', '(', ')') do
            if Word <> '' then
                if Result = '' then
                    Result := LowerCase(CopyStr(Word, 1, 1)) + CopyStr(Word, 2)
                else
                    Result += UpperCase(CopyStr(Word, 1, 1)) + CopyStr(Word, 2);
    end;

    // The stored content of a blob.
    local procedure ReadBlobText(FldRef: FieldRef): Text
    begin
        FldRef.CalcField();
        exit(ReadLoadedBlobText(FldRef));
    end;

    // The content held in memory, '' when not loaded or empty. No CalcField (and no "Temp Blob".FromFieldRef,
    // which calculates an empty value): that would overwrite content that is about to be written.
    local procedure ReadLoadedBlobText(FldRef: FieldRef): Text
    var
        TempHolder: Record "Day Planning" temporary; // only used as a blob buffer, for any table
        TypeHelper: Codeunit "Type Helper";
        InStream: InStream;
    begin
        TempHolder."Long Description" := FldRef.Value();
        if not TempHolder."Long Description".HasValue() then
            exit('');
        TempHolder."Long Description".CreateInStream(InStream, TextEncoding::UTF8);
        exit(TypeHelper.ReadAsTextWithSeparator(InStream, TypeHelper.LFSeparator()));
    end;

    // Blobs edited with the rich text editor hold HTML; the API and the log work with plain text.
    procedure ContainsHtml(Value: Text): Boolean
    var
        Regex: Codeunit Regex;
    begin
        exit(Regex.IsMatch(Value, '(?i)<!--|</?(p|br|div|span|strong|em|b|i|u|s|ul|ol|li|h[1-6]|blockquote|a|img|table|thead|tbody|tr|td|th|font|pre|code|sub|sup|hr|strike|mark|figure|html|head|body|meta|style)(\s[^<>]*)?/?>'));
    end;

    // Text without markup is returned unchanged.
    procedure HtmlToPlainText(Html: Text): Text
    var
        Regex: Codeunit Regex;
        TypeHelper: Codeunit "Type Helper";
        Result: Text;
        CrLf: Text;
    begin
        if not ContainsHtml(Html) then
            exit(Html);
        Result := Regex.Replace(Html, '(?is)<!--.*?-->|<(style|script)\b[^<>]*>.*?</(style|script)\s*>', '');
        // source line ends after a break are not extra lines
        Result := Regex.Replace(Result, '(?i)(<br\b[^<>]*>|</(p|div|li|h[1-6]|blockquote|tr)\s*>)[\r\n]+', '$1');
        // a <br> that only closes a block (e.g. <p><br></p>) is not a second line
        Result := Regex.Replace(Result, '(?i)<br\b[^<>]*>\s*(?=</(p|div|li|h[1-6]|blockquote|tr)\s*>)', '');
        Result := Regex.Replace(Result, '(?i)<br\b[^<>]*>|</(p|div|li|h[1-6]|blockquote|tr)\s*>', TypeHelper.LFSeparator());
        Result := Regex.Replace(Result, '<[a-zA-Z/!?]("[^"]*"|''[^'']*''|[^''"<>])*>', '');
        CrLf := TypeHelper.CRLFSeparator();
        exit(DecodeEntities(Result).TrimEnd(CrLf + ' '));
    end;

    // One paragraph per line; empty text and text that already is HTML are returned unchanged.
    procedure PlainTextToHtml(PlainText: Text): Text
    var
        TypeHelper: Codeunit "Type Helper";
        Html: TextBuilder;
        Line: Text;
    begin
        if (PlainText = '') or ContainsHtml(PlainText) then
            exit(PlainText);
        PlainText := PlainText.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;');
        foreach Line in NormalizeLineEnds(PlainText).Split(TypeHelper.LFSeparator()) do
            if Line = '' then
                Html.Append('<p><br></p>')
            else
                Html.Append('<p>' + Line + '</p>');
        exit(Html.ToText());
    end;

    // True when NewText is plain text that reads the same as the stored content (writing it would only lose formatting).
    procedure IsSamePlainText(NewText: Text; StoredText: Text): Boolean
    var
        TypeHelper: Codeunit "Type Helper";
        TrimChars: Text;
    begin
        if (NewText = '') or ContainsHtml(NewText) then
            exit(false);
        TrimChars := TypeHelper.CRLFSeparator() + ' ';
        exit(NormalizeLineEnds(NewText).TrimEnd(TrimChars) = NormalizeLineEnds(HtmlToPlainText(StoredText)).TrimEnd(TrimChars));
    end;

    local procedure NormalizeLineEnds(Value: Text): Text
    var
        TypeHelper: Codeunit "Type Helper";
    begin
        exit(Value.Replace(TypeHelper.CRLFSeparator(), TypeHelper.LFSeparator()));
    end;

    // Single pass, so a decoded "&" is never decoded again.
    local procedure DecodeEntities(Value: Text): Text
    var
        Result: TextBuilder;
        Decoded: Text;
        AmpPos: Integer;
        EndPos: Integer;
    begin
        AmpPos := Value.IndexOf('&');
        while AmpPos > 0 do begin
            Result.Append(CopyStr(Value, 1, AmpPos - 1));
            Value := CopyStr(Value, AmpPos);
            EndPos := Value.IndexOf(';');
            Decoded := '';
            if (EndPos > 2) and (EndPos <= 10) then
                Decoded := DecodeEntity(CopyStr(Value, 2, EndPos - 2));
            if Decoded = '' then begin
                Result.Append('&');
                Value := CopyStr(Value, 2);
            end else begin
                Result.Append(Decoded);
                Value := CopyStr(Value, EndPos + 1);
            end;
            AmpPos := Value.IndexOf('&');
        end;
        Result.Append(Value);
        exit(Result.ToText());
    end;

    // Name = the text between "&" and ";". Returns '' for an unknown entity.
    local procedure DecodeEntity(Name: Text): Text
    var
        Digits: Text;
        NumberBase: Integer;
        Code: Integer;
        Digit: Integer;
        i: Integer;
    begin
        case Name of
            'nbsp':
                exit(' ');
            'lt':
                exit('<');
            'gt':
                exit('>');
            'quot':
                exit('"');
            'amp':
                exit('&');
        end;
        if CopyStr(Name, 1, 1) <> '#' then
            exit('');
        NumberBase := 10;
        Digits := UpperCase(CopyStr(Name, 2));
        if CopyStr(Digits, 1, 1) = 'X' then begin
            NumberBase := 16;
            Digits := CopyStr(Digits, 2);
        end;
        for i := 1 to StrLen(Digits) do begin
            Digit := StrPos('0123456789ABCDEF', CopyStr(Digits, i, 1)) - 1;
            if (Digit < 0) or (Digit >= NumberBase) then
                exit('');
            Code := Code * NumberBase + Digit;
        end;
        if (Code <= 0) or (Code > 1114111) then
            exit('');
        if Code <= 65535 then
            exit(CharToText(Code));
        // outside the basic plane: UTF-16 surrogate pair
        Code -= 65536;
        exit(CharToText(55296 + Code div 1024) + CharToText(56320 + Code mod 1024));
    end;

    local procedure CharToText(Code: Integer): Text
    var
        Character: Char;
    begin
        Character := Code;
        exit(Format(Character));
    end;

    // For a blob that is being emptied: ModifiedFieldLog cannot tell an emptied blob from one that was not loaded.
    [InherentPermissions(PermissionObjectType::TableData, Database::"API Record Exposed Opti", 'R')]
    [InherentPermissions(PermissionObjectType::TableData, Database::"Update and Delete Log Opti", 'RI')]
    procedure ClearedBlobLog(RecRef: RecordRef; FieldNo: Integer; OldText: Text)
    var
        APIRecordExposed: Record "API Record Exposed Opti";
        PageMetadata: Record "Page Metadata";
    begin
        if RecRef.IsTemporary() then
            exit;
        OldText := HtmlToPlainText(OldText);
        if OldText = '' then
            exit; // only markup was removed
        APIRecordExposed.SetRange("Table ID", RecRef.Number());
        APIRecordExposed.SetRange("Blob Field Exposed 1", FieldNo);
        if APIRecordExposed.FindSet() then
            repeat
                if PageMetadata.Get(APIRecordExposed."API Page No.") and MatchesFilters(RecRef, APIRecordExposed."API Page No.") then
                    InsertLog(RecRef, PageMetadata.EntitySetName, ToCamelCase(RecRef.Field(FieldNo).Name()), "Update and Delete Log Action"::Modify, FieldNo, OldText, '');
            until APIRecordExposed.Next() = 0;
    end;

    // Runs before the database write: OldBlobTexts holds the stored blobs (ReadMappedBlobTexts), NewRecRef the pending ones.
    [InherentPermissions(PermissionObjectType::TableData, Database::"API Record Exposed Opti", 'R')]
    [InherentPermissions(PermissionObjectType::TableData, Database::"Update and Delete Log Opti", 'RI')]
    procedure ModifiedFieldLog(OldRec: Variant;
                               NewRecRef: RecordRef;
                               TableID: Integer;
                               OldBlobTexts: Dictionary of [Integer, Text])
    var
        OldRecRef: RecordRef;
        OldText: Text;
        NewText: Text;
        OldFldRef: FieldRef;
        NewFldRef: FieldRef;
        APIRecordExposed: Record "API Record Exposed Opti";
        PageMetadata: Record "Page Metadata";
        ControlName: Text;
        i: Integer;
    begin
        OldRecRef.GetTable(OldRec);
        if NewRecRef.IsTemporary() then
            exit;

        APIRecordExposed.SetRange("Table ID", TableID);
        if APIRecordExposed.FindSet() then
            repeat
                // A missing API page must never fail the user's save; skip it.
                if PageMetadata.Get(APIRecordExposed."API Page No.") and MatchesFilters(NewRecRef, APIRecordExposed."API Page No.") then
                    for i := 1 to NewRecRef.FieldCount() do begin
                        NewFldRef := NewRecRef.FieldIndex(i);
                        if NewFldRef.Class() = FieldClass::Normal then
                            if NewFldRef.Type() = FieldType::Blob then begin
                                if NewFldRef.Number() = APIRecordExposed."Blob Field Exposed 1" then
                                    if OldBlobTexts.ContainsKey(NewFldRef.Number()) then begin
                                        OldText := OldBlobTexts.Get(NewFldRef.Number());
                                        NewText := ReadLoadedBlobText(NewFldRef);
                                        // '' = not loaded or emptied: never logged here (emptying: see ClearedBlobLog)
                                        if (NewText <> '') and (HtmlToPlainText(NewText) <> HtmlToPlainText(OldText)) then begin
                                            OldText := HtmlToPlainText(OldText);
                                            NewText := HtmlToPlainText(NewText);
                                            InsertLog(NewRecRef, PageMetadata.EntitySetName, ToCamelCase(NewFldRef.Name()), "Update and Delete Log Action"::Modify, NewFldRef.Number(), OldText, NewText);
                                        end;
                                    end;
                            end else begin
                                OldFldRef := OldRecRef.Field(NewFldRef.Number());
                                if FormatValue(OldFldRef) <> FormatValue(NewFldRef) then
                                    if GetApiFieldName(APIRecordExposed."API Page No.", TableID, NewFldRef.Number(), ControlName) then
                                        InsertLog(NewRecRef, PageMetadata.EntitySetName, ControlName, "Update and Delete Log Action"::Modify, NewFldRef.Number(), FormatValue(OldFldRef), FormatValue(NewFldRef));
                            end;
                    end;
            until APIRecordExposed.Next() = 0;
    end;

    [InherentPermissions(PermissionObjectType::TableData, Database::"API Record Exposed Opti", 'R')]
    [InherentPermissions(PermissionObjectType::TableData, Database::"Update and Delete Log Opti", 'RI')]
    procedure InsertedRecordLog(RecRef: RecordRef)
    var
        APIRecordExposed: Record "API Record Exposed Opti";
        PageMetadata: Record "Page Metadata";
        KeyRef: KeyRef;
        FldRef: FieldRef;
        KeyJson: JsonObject;
        ControlName: Text;
        NewValue: Text;
        i: Integer;
    begin
        if RecRef.IsTemporary() then
            exit;

        // New Value = the key value (single-field primary key) or a JSON object of API field name -> value (composite key)
        KeyRef := RecRef.KeyIndex(1);
        APIRecordExposed.SetRange("Table ID", RecRef.Number());
        if APIRecordExposed.FindSet() then
            repeat
                if PageMetadata.Get(APIRecordExposed."API Page No.") and MatchesFilters(RecRef, APIRecordExposed."API Page No.") then begin
                    if KeyRef.FieldCount() = 1 then
                        NewValue := FormatValue(KeyRef.FieldIndex(1))
                    else begin
                        Clear(KeyJson);
                        for i := 1 to KeyRef.FieldCount() do begin
                            FldRef := KeyRef.FieldIndex(i);
                            if not GetApiFieldName(APIRecordExposed."API Page No.", RecRef.Number(), FldRef.Number(), ControlName) then
                                ControlName := FldRef.Name();
                            KeyJson.Add(ControlName, FormatValue(FldRef));
                        end;
                        KeyJson.WriteTo(NewValue);
                    end;
                    InsertLog(RecRef, PageMetadata.EntitySetName, '', "Update and Delete Log Action"::Insert, 0, '', NewValue);
                end;
            until APIRecordExposed.Next() = 0;

        if RecRef.Number() = Database::"Job Planning Line" then
            LogInitialItemLineValues(RecRef);
    end;

    // With DelayedInsert the item is picked before the first insert, so no modify follows:
    // log the values of the new line as changes against a blank line.
    local procedure LogInitialItemLineValues(RecRef: RecordRef)
    var
        JobPlanningLine: Record "Job Planning Line";
        BlankLine: Record "Job Planning Line";
        OldBlobTexts: Dictionary of [Integer, Text];
    begin
        RecRef.SetTable(JobPlanningLine);
        BlankLine.Init();
        BlankLine."Job No." := JobPlanningLine."Job No.";
        BlankLine."Job Task No." := JobPlanningLine."Job Task No.";
        BlankLine."Line No." := JobPlanningLine."Line No.";
        BlankLine.Type := JobPlanningLine.Type;
        BlankLine.SystemId := JobPlanningLine.SystemId;
        ModifiedFieldLog(BlankLine, RecRef, RecRef.Number(), OldBlobTexts);
    end;

    [InherentPermissions(PermissionObjectType::TableData, Database::"API Record Exposed Opti", 'R')]
    [InherentPermissions(PermissionObjectType::TableData, Database::"Update and Delete Log Opti", 'RI')]
    procedure DeletedRecordLog(RecRef: RecordRef)
    begin
        if RecRef.IsTemporary() then
            exit;
        LogRecordLevelChange(RecRef, "Update and Delete Log Action"::Delete, '', '');
    end;

    [InherentPermissions(PermissionObjectType::TableData, Database::"API Record Exposed Opti", 'R')]
    [InherentPermissions(PermissionObjectType::TableData, Database::"Update and Delete Log Opti", 'RI')]
    procedure RenamedRecordLog(RecRef: RecordRef;
                               xRecRef: RecordRef)
    var
        APIRecordExposed: Record "API Record Exposed Opti";
        PageMetadata: Record "Page Metadata";
        KeyRef: KeyRef;
        FldRef: FieldRef;
        xFldRef: FieldRef;
        ControlName: Text;
        i: Integer;
    begin
        if RecRef.IsTemporary() then
            exit;

        // One row per primary-key field (a single-field key gives one row, a composite key gives n),
        // so every Rename row has the same shape: that field's API name (blank when not exposed),
        // its field number and its old/new value.
        KeyRef := RecRef.KeyIndex(1); // primary key
        APIRecordExposed.SetRange("Table ID", RecRef.Number());
        if APIRecordExposed.FindSet() then
            repeat
                if PageMetadata.Get(APIRecordExposed."API Page No.") and MatchesFilters(RecRef, APIRecordExposed."API Page No.") then
                    for i := 1 to KeyRef.FieldCount() do begin
                        FldRef := KeyRef.FieldIndex(i);
                        xFldRef := xRecRef.Field(FldRef.Number());
                        if not GetApiFieldName(APIRecordExposed."API Page No.", RecRef.Number(), FldRef.Number(), ControlName) then
                            ControlName := '';
                        InsertLog(RecRef, PageMetadata.EntitySetName, ControlName, "Update and Delete Log Action"::Rename, FldRef.Number(), FormatValue(xFldRef), FormatValue(FldRef));
                    end;
            until APIRecordExposed.Next() = 0;
    end;

    // True when the in-memory values of RecRef satisfy all filters of the "API Record Exposed" row (no filters = true).
    // The filtered fields are copied into a temporary record and filtered there: RecRef is only read.
    // A stale field number or a filter that cannot be applied is ignored, so it never fails a user's save.
    [InherentPermissions(PermissionObjectType::TableData, Database::"API Record Exposed Filter Opti", 'R')]
    local procedure MatchesFilters(RecRef: RecordRef; APIPageNo: Integer): Boolean
    var
        APIRecordExposedFilter: Record "API Record Exposed Filter Opti";
        TempRecRef: RecordRef;
    begin
        APIRecordExposedFilter.SetRange("API Page No.", APIPageNo);
        APIRecordExposedFilter.SetRange("Table ID", RecRef.Number());
        APIRecordExposedFilter.SetFilter("Field Filter", '<>%1', '');
        if not APIRecordExposedFilter.FindSet() then
            exit(true);

        TempRecRef.Open(RecRef.Number(), true);
        repeat
            if APIRecordExposedFilter.IsFilterableField(RecRef, APIRecordExposedFilter."Field No.") then
                if not TryApplyFilter(RecRef, TempRecRef, APIRecordExposedFilter."Field No.", APIRecordExposedFilter."Field Filter") then
                    ClearLastError();
        until APIRecordExposedFilter.Next() = 0;
        TempRecRef.Insert(false, true);
        exit(not TempRecRef.IsEmpty());
    end;

    [TryFunction]
    local procedure TryApplyFilter(RecRef: RecordRef; var TempRecRef: RecordRef; FieldNo: Integer; FieldFilter: Text)
    var
        FldRef: FieldRef;
    begin
        FldRef := TempRecRef.Field(FieldNo);
        FldRef.Value := RecRef.Field(FieldNo).Value();
        FldRef.SetFilter(FieldFilter);
    end;

    // DateTime values are logged as ISO 8601 UTC (e.g. 2026-10-20T08:00:00.000Z), matching what the API pages expose.
    local procedure FormatValue(FldRef: FieldRef): Text
    begin
        if FldRef.Type() = FieldType::DateTime then
            exit(Format(FldRef.Value(), 0, 9));
        exit(Format(FldRef.Value()));
    end;

    local procedure LogRecordLevelChange(RecRef: RecordRef;
                                         LogAction: Enum "Update and Delete Log Action";
                                         OldValue: Text;
                                         NewValue: Text)
    var
        APIRecordExposed: Record "API Record Exposed Opti";
        PageMetadata: Record "Page Metadata";
    begin
        APIRecordExposed.SetRange("Table ID", RecRef.Number());
        if APIRecordExposed.FindSet() then
            repeat
                if PageMetadata.Get(APIRecordExposed."API Page No.") and MatchesFilters(RecRef, APIRecordExposed."API Page No.") then
                    InsertLog(RecRef, PageMetadata.EntitySetName, '', LogAction, 0, OldValue, NewValue);
            until APIRecordExposed.Next() = 0;
    end;

    local procedure InsertLog(RecRef: RecordRef;
                              EntitySetName: Text;
                              FieldName: Text;
                              LogAction: Enum "Update and Delete Log Action";
                              FieldNo: Integer;
                              OldValue: Text;
                              NewValue: Text)
    var
        UpdateAndDeleteLog: Record "Update and Delete Log Opti";
    begin
        UpdateAndDeleteLog.Init();
        UpdateAndDeleteLog.Action := LogAction;
        UpdateAndDeleteLog."Record SystemId" := RecRef.Field(RecRef.SystemIdNo()).Value();
        UpdateAndDeleteLog.EntitySetName := CopyStr(EntitySetName, 1, MaxStrLen(UpdateAndDeleteLog.EntitySetName));
        UpdateAndDeleteLog."API Field Name" := CopyStr(FieldName, 1, MaxStrLen(UpdateAndDeleteLog."API Field Name"));
        UpdateAndDeleteLog."Table No." := RecRef.Number();
        UpdateAndDeleteLog."Field No." := FieldNo;
        UpdateAndDeleteLog."Old Value" := CopyStr(OldValue, 1, MaxStrLen(UpdateAndDeleteLog."Old Value"));
        UpdateAndDeleteLog."New Value" := CopyStr(NewValue, 1, MaxStrLen(UpdateAndDeleteLog."New Value"));
        UpdateAndDeleteLog."Modified At" := CurrentDateTime();
        UpdateAndDeleteLog.Status := UpdateAndDeleteLog.Status::Pending;
        UpdateAndDeleteLog.Insert();
    end;
}
