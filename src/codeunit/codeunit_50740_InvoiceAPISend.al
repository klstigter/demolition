codeunit 50740 "Invoice API Send Opt."
{
    // The "send" half of "Post and Send" for the "Invoices" API (page 50738). A codeunit of its own so the caller
    // can trap a sending error after the invoice has been posted and committed.
    TableNo = "Sales Invoice Header";

    trigger OnRun()
    var
        SalesInvoiceHeader: Record "Sales Invoice Header";
        DocumentSendingProfile: Record "Document Sending Profile";
    begin
        GetSendingProfile(Rec."Bill-to Customer No.", DocumentSendingProfile);
        SalesInvoiceHeader := Rec;
        SalesInvoiceHeader.SetRecFilter();
        SalesInvoiceHeader.SendProfile(DocumentSendingProfile);
    end;

    // The customer's Document Sending Profile, adjusted for a call without a user: no dialogs, no printing, no
    // download. Changed in memory only.
    procedure GetSendingProfile(CustomerNo: Code[20]; var DocumentSendingProfile: Record "Document Sending Profile")
    begin
        DocumentSendingProfile.GetDefaultForCustomer(CustomerNo, DocumentSendingProfile);
        if DocumentSendingProfile."E-Mail" = DocumentSendingProfile."E-Mail"::"Yes (Prompt for Settings)" then
            DocumentSendingProfile."E-Mail" := DocumentSendingProfile."E-Mail"::"Yes (Use Default Settings)";
        DocumentSendingProfile.Printer := DocumentSendingProfile.Printer::No;
        DocumentSendingProfile.Disk := DocumentSendingProfile.Disk::No;
    end;

    // Checked before sending, because without a dialog the standard sending can skip an e-mail without any error.
    // Returns everything that is missing ('' = ready to send) and the e-mail recipient ('' = no e-mail channel).
    procedure GetSendingProblem(SalesInvoiceHeader: Record "Sales Invoice Header"; var EmailAddress: Text) Problem: Text
    var
        DocumentSendingProfile: Record "Document Sending Profile";
        MailManagement: Codeunit "Mail Management";
        NoChannelLbl: Label 'the Document Sending Profile %1 of customer %2 has no e-mail or electronic document.', Comment = '%1 = profile code, %2 = customer no.';
        NoAddressLbl: Label 'no e-mail address found for customer %1 (fill in Email on the Customer Card).', Comment = '%1 = customer no.';
        NoAccountLbl: Label 'no e-mail account is set up in this environment (Email Accounts).';
    begin
        EmailAddress := '';
        GetSendingProfile(SalesInvoiceHeader."Bill-to Customer No.", DocumentSendingProfile);
        if DocumentSendingProfile."E-Mail" = DocumentSendingProfile."E-Mail"::No then begin
            if DocumentSendingProfile."Electronic Document" = DocumentSendingProfile."Electronic Document"::No then
                Problem := StrSubstNo(NoChannelLbl, DocumentSendingProfile.Code, SalesInvoiceHeader."Bill-to Customer No.");
            exit;
        end;

        EmailAddress := GetEmailRecipient(SalesInvoiceHeader);
        if EmailAddress = '' then
            Problem := StrSubstNo(NoAddressLbl, SalesInvoiceHeader."Bill-to Customer No.");
        if not MailManagement.IsEnabled() then begin
            if Problem <> '' then
                Problem += ' Also: ';
            Problem += NoAccountLbl;
        end;
    end;

    // The recipient the standard sending would use (report selections, document "Sell-to E-Mail", customer)
    local procedure GetEmailRecipient(SalesInvoiceHeader: Record "Sales Invoice Header"): Text
    var
        ReportSelections: Record "Report Selections";
        TempReportSelections: Record "Report Selections" temporary;
    begin
        SalesInvoiceHeader.SetRecFilter();
        ReportSelections.FindEmailAttachmentUsageForCust(Enum::"Report Selection Usage"::"S.Invoice", SalesInvoiceHeader."Bill-to Customer No.", TempReportSelections);
        exit(ReportSelections.GetEmailAddressExt(Enum::"Report Selection Usage"::"S.Invoice".AsInteger(), SalesInvoiceHeader, SalesInvoiceHeader."Bill-to Customer No.", TempReportSelections));
    end;
}
