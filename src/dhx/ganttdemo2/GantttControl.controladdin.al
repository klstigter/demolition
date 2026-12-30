controladdin "DHX Gantt Control 2"
{
    RequestedHeight = 1500;
    MinimumHeight = 600;
    VerticalShrink = true;
    VerticalStretch = true;

    RequestedWidth = 1800;
    MinimumWidth = 700;
    HorizontalStretch = true;
    HorizontalShrink = true;
    Images = 'images/filter_image.png', 'images/Remove_Filter_image.png', 'images/View.png', 'images/Sequence.png', 'images/AssignmentBoard.png', 'images/Set_Capacity.png', 'images/Skill.png', 'images/Capacity.png', 'images/Absence.png', 'images/ResourceScheduler.png', 'images/Calendar.png', 'images/Day_Planning.png', 'images/CapacityScheduler.png';
    Scripts = 'src/dhx/dhtmlxgantt.js',
              'src/dhx/tooltipDelay.js',
              'src/dhx/ganttdemo2/wrapper.js';

    StyleSheets = 'src/dhx/dhtmlxgantt.css',
                  'src/dhx/ganttdemo2/style.css';

    StartupScript = 'src/dhx/ganttdemo2/startupScript.js';

    event ControlReady();
    event OnAfterInit();
    event onAddTask(jobNo: Text; jobTaskNo: Text);
    event onTaskDblClick(eventId: Text; eventData: Text);
    event onOpenDayPlanning(taskId: Text; eventData: Text);
    event onOpenDayPlanningVisual(taskId: Text; eventData: Text);
    event OnJobTaskUpdated(eventData: Text);
    event OpenResourceLoadDay(resourceId: Text; taskDate: Text; planStatus: Text; idList: Text);
    event OpenSequences(idList: Text);
    event OpenResourceCapacity(resourceList: Text);
    event OpenCapacityScheduler(resourceId: Text; taskDate: Text);
    event OpenSkillResourceScheduler(idList: Text; taskDate: Text);
    event OpenDailySkill(taskDate: Text);
    event OnLinkCreated(linkData: Text);
    event OnLinkDeleted(linkData: Text);
    event OnShowResourcesForTask(taskId: Text; childrenJson: Text; periodFrom: Text; periodTo: Text);
    event OnShowSummaryForTask(taskId: Text; childrenJson: Text; periodFrom: Text; periodTo: Text);
    event OnHideResourcePanel();
    event OnOpenTaskBoard(kind: Text; jobNo: Text; jobTaskNo: Text);
    event OnResourceDblClick(resourceId: Text);
    event OnResourceHover(resourceId: Text);
    event OnResourceMenuAction(resourceId: Text; action: Text);
    event onOpenResourceCalendar(resourceId: Text);
    event onOpenResourceScheduler(resourceId: Text);
    event OnResetResourceFilter();
    event onAddDayPlanning(resourceId: Text; taskDate: Text);
    event OnResourceFilterRetrieved(filterJson: Text);
    event OnGanttFilterIconClick();
    event OnGanttClearTaskFilter();
    event OnGanttContextAddFilter(jobNo: Text; jobTaskNo: Text);
    // Added for the async resource-panel background-task pipeline (page 50620): live testing
    // confirmed BC Server rejects any CurrPage.DHXGanttControl2.<Method>() call issued directly
    // from OnPageBackgroundTaskCompleted/OnPageBackgroundTaskError ("attempted to issue a client
    // callback on an Automation object... not supported... disallowed callback was issued from
    // the OnPageBackgroundTaskCompleted or OnPageBackgroundTaskError trigger") - those triggers
    // may only touch plain AL data (Notifications included) once returned from the read-only
    // background session, never the control add-in directly. wrapper.js polls this event on a
    // light interval; the page's handler pushes any pending background-task result into the
    // control add-in from THIS normal, JS-initiated synchronous call instead - the same call
    // shape every other CurrPage.DHXGanttControl2.* call in this file already uses successfully.
    event OnPollResourcePanelResult();

    procedure SetResourceStats(resourceId: Text; statsJson: Text);
    procedure LoadProject(projectstartdate: date; projectenddate: date);
    procedure Undo();
    procedure Redo();
    procedure AddMarker(datestr: Text; text: Text);
    procedure RefreshEventData(eventData: Text);
    procedure LoadProjectData(jsonText: Text);
    procedure SetColumnVisibility(
        ShowStartDate: Boolean;
        ShowDuration: Boolean;
        ShowTaskType: Boolean
    );
    procedure LoadResourcesData(resourcesJsonTxt: Text);
    procedure LoadDayPlanningsData(DayPlanningsJsonTxt: Text; IsFirstChunk: Boolean; HasMore: Boolean);
    procedure ApplyDayPlanningChanges(changedJsonTxt: Text; resourcesJsonTxt: Text);
    // Real daily capacity per listed resource (flat [{r,d,h}] array) for the resource-panel cell
    // colour. replaceAll=true on full loads (call BEFORE LoadResourcesData/LoadDayPlanningsData so it
    // is in place for the render), false to merge the given resources in (incremental patch).
    procedure LoadResourceCapacity(capacityJsonTxt: Text; replaceAll: Boolean);
    procedure ClearData();
    procedure RenderGantt(skipTrigger_OnJobTaskUpdated: Boolean);
    procedure GetGanttData();
    procedure SetResourcePanelVisibility(resource_toggle: Boolean);
    procedure SetResourcePanelFilterInfo(jobNo: Text; taskNo: Text; periodFrom: Text; periodTo: Text; skill: Text; resource: Text; jobCaption: Text; taskCaption: Text);
    procedure ClearResourceFilter();
    procedure UpsertLink(linkJsonTxt: Text);
    procedure DeleteLink(linkId: Text);
    procedure LoadLinksData(linksJsonTxt: Text);
    procedure LoadHolidaysData(holidaysJsonTxt: Text);
    procedure GetResourceFilter();
    procedure SetGanttTaskFilterInfo(jobNo: Text; taskNo: Text; periodFrom: Text; periodTo: Text; skill: Text; resource: Text);
    procedure SetBarFontColor(fontColorHex: Text);
    procedure SetDayOffColors(weekendColorHex: Text; holidayColorHex: Text);
    procedure SetGanttTaskBarDefaults(borderColorHex: Text; progressColorHex: Text; fontColorHex: Text; fontSizePx: Integer; heightPx: Integer);
    // Hover/tooltip popup colours - codeunit 50609's GetTooltipBackgroundColor/GetTooltipFontColor,
    // applied to every hover popup this add-in renders: the vendored .gantt_tooltip (task-bar
    // hover), the custom #bc_DayPlanning_tooltip (resource-marker Day Planning hover), and the
    // shared #res-filter-tooltip-popup/#gnt-filter-tooltip-popup filter-icon hover popups. Same
    // convention as SetBarFontColor/SetDayOffColors above.
    procedure SetTooltipColors(backgroundColorHex: Text; fontColorHex: Text);
    // Companion to OnPollResourcePanelResult above - called right after every resource-panel
    // background task is enqueued (a normal synchronous AL call, not from the completion trigger)
    // so JS knows to (re)start its bounded poll loop instead of polling forever on every page.
    procedure NotifyResourcePanelTaskPending();
    // Called once a pending background-task result was actually delivered into the control
    // add-in, so JS can stop its poll burst early instead of waiting out the full timeout.
    procedure StopResourcePanelPolling();
    // Milliseconds the mouse must rest on an item before its tooltip appears (src/dhx/tooltipDelay.js).
    procedure SetTooltipDelay(DelayMs: Integer);
}