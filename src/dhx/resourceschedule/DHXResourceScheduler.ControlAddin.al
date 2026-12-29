controladdin DHXResourceScheduleAddin
{
    RequestedHeight = 1500;
    MinimumHeight = 600;
    VerticalShrink = true;
    VerticalStretch = true;

    RequestedWidth = 1800;
    MinimumWidth = 700;
    HorizontalStretch = true;
    HorizontalShrink = true;

    Images = 'images/filter_image.png', 'images/Remove_Filter_image.png', 'images/View.png', 'images/Sequence.png', 'images/AssignmentBoard.png', 'images/Skill.png', 'images/Capacity.png', 'images/Absence.png', 'images/Day_Planning.png', 'images/Calendar.png', 'images/Set_Capacity.png', 'images/ResourceScheduler.png';
    Scripts =
        'src/dhx/dhtmlxscheduler.js',
        'src/dhx/GlobalFunction.js',
        'src/dhx/tooltipDelay.js',
        'src/dhx/resourceschedule/wrapper.js';

    StartupScript = 'src/dhx/resourceschedule/startupScript.js';

    StyleSheets =
        'src/dhx/dhtmlxscheduler.css',
        'src/dhx/resourceschedule/style.css';

    event ControlReady();
    event OnAfterInit();
    event OnEventDoubleClick(EventId: Text; ResourceId: Text);
    event OnResourceDoubleClick(ResourceId: Text);
    event OnDateRangeChanged(StartDate: Text; EndDate: Text);
    event OnEventContextMenu(EventId: Text; action: Text; PeriodStart: Text; PeriodEnd: Text; payloadJson: Text);
    event OnResourceContextMenu(ResourceId: Text; action: Text; PeriodStart: Text; PeriodEnd: Text; payloadJson: Text);
    event OnResourceFilterIconClick();
    event OnClearResourceFilter();

    procedure Init(elements: Text; EarliestPlanningDate: Date);
    procedure LoadData(EventTxt: Text);
    procedure LoadCapacity(CapacityTxt: Text);
    procedure ReloadData(EventTxt: Text; CapacityTxt: Text);
    procedure SetShowDayPlanning(pShow: Boolean);
    procedure SetShowCapacity(pShow: Boolean);
    procedure SetResourceFilterInfo(resNo: Text; resName: Text; periodFrom: Text; periodTo: Text; skillFilter: Text);
    procedure SetBarFontColor(fontColorHex: Text);
    procedure SetDayOffInfo(weekendColorHex: Text; holidayColorHex: Text; holidaysJsonTxt: Text);
    // Hover/tooltip popup colours - codeunit 50609's GetTooltipBackgroundColor/
    // GetTooltipFontColor, applied to .dhtmlXTooltip.tooltip (style.css) and
    // #res-filter-tooltip-popup (wrapper.js). Same convention as SetBarFontColor above.
    procedure SetTooltipColors(backgroundColorHex: Text; fontColorHex: Text);

    // Milliseconds the mouse must rest on an item before its tooltip appears (src/dhx/tooltipDelay.js).
    procedure SetTooltipDelay(DelayMs: Integer);
}