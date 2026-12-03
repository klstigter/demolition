page 60600 "GMC Graph Mail Account"
{
    Caption = 'Graph Mail Account (App-only)';
    PageType = Card;
    SourceTable = "GMC Graph Mail Account";
    InsertAllowed = false;
    UsageCategory = None;

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'General';

                field(Name; Rec.Name)
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the name of the account as shown in Email Accounts.';
                }
                field("Email Address"; Rec."Email Address")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the mailbox the e-mail is sent from (POST /users/{mailbox}/sendMail). The application must be allowed to send as this mailbox.';
                }
                field("Save to Sent Items"; Rec."Save to Sent Items")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies whether Exchange keeps a copy in the Sent Items folder of the mailbox.';
                }
            }
            group(Application)
            {
                Caption = 'Microsoft Entra application';

                field("Tenant Id"; Rec."Tenant Id")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the Directory (tenant) ID of the app registration.';
                }
                field("Client Id"; Rec."Client Id")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the Application (client) ID of the app registration. It needs the Microsoft Graph application permission Mail.Send with admin consent.';
                }
                field(ClientSecretField; ClientSecretTxt)
                {
                    ApplicationArea = All;
                    Caption = 'Client Secret';
                    ExtendedDatatype = Masked;
                    ToolTip = 'Specifies the client secret Value (not the Secret ID). It is stored in isolated storage, never in the table.';

                    trigger OnValidate()
                    begin
                        Rec.SetClientSecret(DelChr(ClientSecretTxt, '<>', ' '));
                        ClientSecretTxt := GetSecretPlaceholder();
                    end;
                }
            }
        }
    }

    var
        ClientSecretTxt: Text;

    trigger OnAfterGetRecord()
    begin
        ClientSecretTxt := GetSecretPlaceholder();
    end;

    local procedure GetSecretPlaceholder(): Text
    begin
        if Rec.HasClientSecret() then
            exit('********');
        exit('');
    end;
}
