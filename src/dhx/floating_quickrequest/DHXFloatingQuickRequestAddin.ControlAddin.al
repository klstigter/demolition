/// <summary>One-row request editor of the "New Quick Request" dialog (page 50666): skill, Work-Hour Template, exclude days, start/end date. Same look as the New sequence dialog of the Day Planning Sequence add-in.</summary>
controladdin DHXFloatingQuickRequestAddin
{
    RequestedHeight = 130;
    MinimumHeight = 130;
    MaximumHeight = 130;
    VerticalShrink = false;
    VerticalStretch = false;

    RequestedWidth = 900;
    MinimumWidth = 600;
    HorizontalStretch = true;
    HorizontalShrink = true;

    Scripts = 'src/dhx/floating_quickrequest/wrapper.js';
    StartupScript = 'src/dhx/floating_quickrequest/startupScript.js';
    StyleSheets = 'src/dhx/floating_quickrequest/style.css';

    /// Skills = [{code, description}], Templates = [{code, description, activeWeekdays "1|2|3"}] (codeunit 50695 BuildSkillsJson/BuildTemplatesJson).
    procedure Init(SkillsJsonTxt: Text; TemplatesJsonTxt: Text; DefaultSkill: Text; DefaultTemplate: Text);

    event ControlReady();
    /// Payload {skill, template, excludedWeekdays (CSV of ISO weekdays), startDate, endDate (yyyy-MM-dd), noOfPeople}; raised on every change.
    event OnValuesChanged(PayloadJsonTxt: Text);
}
