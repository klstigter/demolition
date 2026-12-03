enumextension 60600 "GMC Email Connector" extends "Email Connector"
{
    value(60600; "GMC Graph App-Only")
    {
        Caption = 'Microsoft Graph (App-only)';
        Implementation = "Email Connector" = "GMC Graph Mail Connector";
    }
}
