controladdin DHXResourceCapacityScheduleAddin
{
    RequestedHeight = 1500;
    MinimumHeight = 600;
    VerticalShrink = true;
    VerticalStretch = true;

    RequestedWidth = 1800;
    MinimumWidth = 700;
    HorizontalStretch = true;
    HorizontalShrink = true;

    // Shared libs reused as-is (same convention as poolresourceschedule/projectschedule) -
    // only wrapper.js/style.css/startupScript.js are specific to this new add-in.
    Images = 'images/filter_image.png', 'images/Remove_Filter_image.png', 'images/View.png', 'images/Sequence.png', 'images/AssignmentBoard.png', 'images/Skill.png', 'images/Capacity.png', 'images/Absence.png', 'images/Day_Planning.png', 'images/Calendar.png', 'images/Set_Capacity.png', 'images/CapacityScheduler.png', 'images/ResourceScheduler.png';
    Scripts =
        'src/dhx/dhtmlxscheduler.js',
        'src/dhx/GlobalFunction.js',
        'src/dhx/tooltipDelay.js',
        'src/dhx/resourceschedule_with_capacity/wrapper.js';

    StartupScript = 'src/dhx/resourceschedule_with_capacity/startupScript.js';

    StyleSheets =
        'src/dhx/dhtmlxscheduler.css',
        'src/dhx/resourceschedule_with_capacity/style.css';

    event ControlReady();
    event OnAfterInit();
    event OnEventDblClick(eventId: Text; eventData: Text);
    event OnSectionDblClick(sectionId: Text; label: Text; viewdate: Text);
    event OnTimelineNavigate(NavigateJson: Text);
    event OnEventsNotMatch(EventIdsJsonTxt: Text);
    event OnGetAllEvents(EventIdsJsonTxt: Text);
    event OnGetAllSections(EventIdsJsonTxt: Text);
    event OnEventContextMenu(eventId: Text; action: Text; payloadJson: Text);
    event OnSectionContextMenu(sectionId: Text; action: Text; payloadJson: Text);
    event OnSectionHover(sectionId: Text);
    event OnFilterIconClick();
    event OnClearResourceFilter();

    procedure Init(elements: Text; EarliestPlanningDate: Date);
    procedure SetBarColors(colorsJson: Text);
    procedure SetDayOffInfo(weekendColorHex: Text; holidayColorHex: Text; holidaysJsonTxt: Text);
    procedure SetSkillFontBorderColors(skillsJson: Text);
    procedure SetTimelineHourStep(hourStep: Integer);
    procedure SetTimelineHourRange(startHour: Integer; endHour: Integer);
    procedure LoadData(EventTxt: Text);
    procedure LoadCapacity(CapacityTxt: Text);
    procedure RefreshTimeline(resourcesJson: Text; eventsJson: Text; capacityJson: Text; DateAnchor: Date);
    procedure SetShowDayPlanning(pShow: Boolean);
    procedure SetShowCapacity(pShow: Boolean);
    procedure SetHideNoEventResources(pHide: Boolean);
    procedure get_events_not_match_with_section();
    procedure getAllEvents();
    procedure getAllSections();
    procedure SetSectionStats(sectionId: Text; statsJson: Text);
    procedure SetResourceFilterInfo(resNo: Text; resName: Text; periodFrom: Text; periodTo: Text; skillFilter: Text);
    // Milliseconds the mouse must rest on an item before its tooltip appears (src/dhx/tooltipDelay.js).
    procedure SetTooltipDelay(DelayMs: Integer);
}
