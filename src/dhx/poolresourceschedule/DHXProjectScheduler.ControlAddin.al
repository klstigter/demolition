controladdin DHXPoolResourceScheduleAddin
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
        'src/dhx/poolresourceschedule/wrapper.js';

    StartupScript = 'src/dhx/poolresourceschedule/startupScript.js';

    StyleSheets =
        'src/dhx/dhtmlxscheduler.css',
        'src/dhx/poolresourceschedule/style.css';

    event ControlReady();
    event OnEventDblClick(eventId: Text; eventData: Text);
    event OnEventChanged(eventId: Text; eventData: Text);
    event OnAfterEventIdUpdated(oldid: Text; newid: Text);
    event onEventAdded(eventId: Text; eventData: Text);
    event OnOpenResourcePage(lightboxId: Text; eventData: Text);
    event OnPlanningLineClick(Id: Text; EventJson: Text);
    event OnTimelineNavigate(NavigateJson: Text);
    event OnSectionDblClick(sectionId: Text; label: Text; viewdate: Text);
    event OnEventsNotMatch(EventIdsJsonTxt: Text);
    event OnGetAllEvents(EventIdsJsonTxt: Text);
    event OnGetAllSections(EventIdsJsonTxt: Text);
    event OnSectionContextMenu(sectionId: Text; action: Text);
    event OnResourceFilterIconClick();
    event OnClearResourceFilter();

    procedure Init(elements: Text; EarliestPlanningDate: Date);
    procedure LoadData(EventTxt: Text);
    procedure UpdateEventId(EventIdsJsonTxt: Text);
    procedure SetLightboxEventValues(lightboxId: Text; ResourceId: Text; ResourceName: Text);
    procedure RefreshTimeline(resourcesJson: Text; eventsJson: Text; DateAnchor: Date);
    procedure RefreshEventData(eventData: Text);
    procedure SetDefaultTabsVisible(Visible: Boolean);
    procedure get_events_not_match_with_section();
    procedure getAllEvents();
    procedure getAllSections();
    procedure SetResourceFilterInfo(resNo: Text; resName: Text; periodFrom: Text; periodTo: Text; skillFilter: Text);
    procedure SetBarColors(ColorsJson: Text);
    procedure SetDayOffInfo(weekendColorHex: Text; holidayColorHex: Text; holidaysJsonTxt: Text);
    // Milliseconds the mouse must rest on an item before its tooltip appears (src/dhx/tooltipDelay.js).
    procedure SetTooltipDelay(DelayMs: Integer);
}