codeunit 60601 "GMC Graph Mail Client"
{
    Access = Internal;
    Permissions = tabledata "GMC Graph Mail Account" = r;

    var
        GraphScopeTxt: Label 'https://graph.microsoft.com/.default', Locked = true;
        // Graph accepts a sendMail request of up to 4 MB; attachments grow by a third when Base64-encoded.
        MaxAttachmentBytes: Integer;

    /// Sends the message through POST /users/{mailbox}/sendMail with an app-only (client credentials) token.
    /// An error here is what Email Outbox shows as the error message.
    procedure Send(EmailMessage: Codeunit "Email Message"; AccountId: Guid)
    var
        GraphMailAccount: Record "GMC Graph Mail Account";
        GraphAuthorization: Codeunit "Graph Authorization";
        GraphClient: Codeunit "Graph Client";
        GraphOptionalParameters: Codeunit "Graph Optional Parameters";
        HttpContent: Codeunit "Http Content";
        HttpResponseMessage: Codeunit "Http Response Message";
        Uri: Codeunit Uri;
        Payload: JsonObject;
        RelativeUri: Text;
    begin
        GraphMailAccount.Get(AccountId);
        GraphMailAccount.CheckComplete();

        Payload := BuildPayload(EmailMessage, GraphMailAccount."Save to Sent Items");

        GraphClient.Initialize(Enum::"Graph API Version"::"v1.0",
            GraphAuthorization.CreateAuthorizationWithClientCredentials(
                GraphMailAccount."Tenant Id", GraphMailAccount."Client Id", GraphMailAccount.GetClientSecret(), GraphScopeTxt));

        RelativeUri := 'users/' + Uri.EscapeDataString(GraphMailAccount."Email Address") + '/sendMail';
        HttpContent := HttpContent.Create(Payload);

        // The token is requested inside Post; a failure there is an error, not a false result.
        if TryPost(GraphClient, RelativeUri, GraphOptionalParameters, HttpContent, HttpResponseMessage) then
            if HttpResponseMessage.GetIsSuccessStatusCode() then
                exit;

        Error(GetSendError(HttpResponseMessage, GraphMailAccount));
    end;

    [TryFunction]
    local procedure TryPost(var GraphClient: Codeunit "Graph Client"; RelativeUri: Text; GraphOptionalParameters: Codeunit "Graph Optional Parameters"; HttpContent: Codeunit "Http Content"; var HttpResponseMessage: Codeunit "Http Response Message")
    begin
        if not GraphClient.Post(RelativeUri, GraphOptionalParameters, HttpContent, HttpResponseMessage) then
            if HttpResponseMessage.GetHttpStatusCode() = 0 then
                Error(HttpResponseMessage.GetErrorMessage());
    end;

    local procedure BuildPayload(EmailMessage: Codeunit "Email Message"; SaveToSentItems: Boolean) Payload: JsonObject
    var
        Message: JsonObject;
        Body: JsonObject;
    begin
        Message.Add('subject', EmailMessage.GetSubject());

        if EmailMessage.IsBodyHTMLFormatted() then
            Body.Add('contentType', 'HTML')
        else
            Body.Add('contentType', 'Text');
        Body.Add('content', EmailMessage.GetBody());
        Message.Add('body', Body);

        Message.Add('toRecipients', GetRecipients(EmailMessage, Enum::"Email Recipient Type"::"To"));
        Message.Add('ccRecipients', GetRecipients(EmailMessage, Enum::"Email Recipient Type"::Cc));
        Message.Add('bccRecipients', GetRecipients(EmailMessage, Enum::"Email Recipient Type"::Bcc));
        Message.Add('attachments', GetAttachments(EmailMessage));

        Payload.Add('message', Message);
        Payload.Add('saveToSentItems', SaveToSentItems);
    end;

    local procedure GetRecipients(EmailMessage: Codeunit "Email Message"; RecipientType: Enum "Email Recipient Type") Result: JsonArray
    var
        Recipients: List of [Text];
        Address: Text;
        EmailAddress: JsonObject;
        Recipient: JsonObject;
    begin
        EmailMessage.GetRecipients(RecipientType, Recipients);
        foreach Address in Recipients do
            if Address <> '' then begin
                Clear(EmailAddress);
                Clear(Recipient);
                EmailAddress.Add('address', Address);
                Recipient.Add('emailAddress', EmailAddress);
                Result.Add(Recipient);
            end;
    end;

    local procedure GetAttachments(EmailMessage: Codeunit "Email Message") Result: JsonArray
    var
        Attachment: JsonObject;
        TotalBytes: Integer;
        TooLargeErr: Label 'The attachments are %1 KB in total. Sending through Microsoft Graph in one request allows at most %2 KB.', Comment = '%1 = size, %2 = limit';
    begin
        MaxAttachmentBytes := 3 * 1024 * 1024;
        if not EmailMessage.Attachments_First() then
            exit;
        repeat
            TotalBytes += EmailMessage.Attachments_GetLength();
            Clear(Attachment);
            Attachment.Add('@odata.type', '#microsoft.graph.fileAttachment');
            Attachment.Add('name', EmailMessage.Attachments_GetName());
            Attachment.Add('contentType', EmailMessage.Attachments_GetContentType());
            Attachment.Add('contentBytes', EmailMessage.Attachments_GetContentBase64());
            if EmailMessage.Attachments_IsInline() then begin
                Attachment.Add('isInline', true);
                Attachment.Add('contentId', EmailMessage.Attachments_GetContentId());
            end;
            Result.Add(Attachment);
        until EmailMessage.Attachments_Next() = 0;

        if TotalBytes > MaxAttachmentBytes then
            Error(TooLargeErr, Round(TotalBytes / 1024, 1), MaxAttachmentBytes div 1024);
    end;

    /// Turns a failed Graph call into a message that says what to fix.
    local procedure GetSendError(HttpResponseMessage: Codeunit "Http Response Message"; GraphMailAccount: Record "GMC Graph Mail Account") Message: Text
    var
        StatusCode: Integer;
        GraphCode: Text;
        GraphMessage: Text;
        NoResponseErr: Label 'No token was received for application %1 in tenant %2, or Microsoft Graph could not be reached: %3 Check on the Graph Mail account: Client Secret = the secret''s Value (not its Secret ID), not expired; Tenant Id and Client Id of the same app registration. In a sandbox also check Allow HttpClient Requests on the extension.', Comment = '%1 = client id, %2 = tenant id, %3 = error';
        GraphErr: Label 'Microsoft Graph refused sending as %1 (HTTP %2 %3): %4', Comment = '%1 = mailbox, %2 = status, %3 = graph error code, %4 = graph error message';
        Hint401Txt: Label ' Hint: the token was not accepted. Check that Mail.Send is an Application permission of Microsoft Graph with admin consent.';
        Hint403Txt: Label ' Hint: the application may not send as this mailbox. Check the Exchange application access policy / RBAC for Applications scope.';
        Hint404Txt: Label ' Hint: the mailbox was not found in this tenant. Check Email Address and Tenant Id.';
    begin
        StatusCode := HttpResponseMessage.GetHttpStatusCode();
        if StatusCode = 0 then begin
            Message := HttpResponseMessage.GetErrorMessage();
            if Message = '' then
                Message := GetLastErrorText();
            exit(StrSubstNo(NoResponseErr, GraphMailAccount."Client Id", GraphMailAccount."Tenant Id", Message));
        end;

        ReadGraphError(HttpResponseMessage, GraphCode, GraphMessage);
        Message := StrSubstNo(GraphErr, GraphMailAccount."Email Address", StatusCode, GraphCode, GraphMessage);
        case StatusCode of
            401:
                Message += Hint401Txt;
            403:
                Message += Hint403Txt;
            404:
                Message += Hint404Txt;
        end;
    end;

    local procedure ReadGraphError(HttpResponseMessage: Codeunit "Http Response Message"; var GraphCode: Text; var GraphMessage: Text)
    var
        ResponseText: Text;
        Response: JsonObject;
        Token: JsonToken;
    begin
        ResponseText := HttpResponseMessage.GetContent().AsText();
        GraphMessage := CopyStr(ResponseText, 1, 1000);
        if GraphMessage = '' then
            GraphMessage := HttpResponseMessage.GetReasonPhrase();
        if not Response.ReadFrom(ResponseText) then
            exit;
        if Response.SelectToken('error.code', Token) then
            GraphCode := Token.AsValue().AsText();
        if Response.SelectToken('error.message', Token) then
            GraphMessage := Token.AsValue().AsText();
    end;
}
