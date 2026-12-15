var scheduler_here; // global variable for dhx Scheduler
var resourceBlockVisible = false; // true only for a new event
var bcPlanningVisible = false;    // show only for existing events
var timelineHourStep = 3;         // hours between marks on the timeline scale; overridable via SetTimelineHourStep (AL setup)
var timelineStartHour = 0;        // start of the visible daily window (0 = midnight); overridable via SetTimelineHourRange
var timelineEndHour = 24;         // end of the visible daily window (24 = midnight); overridable via SetTimelineHourRange

// Job/Job Task filter toolbar state (top-left of the timeline grid).
// null -> unfiltered; the filter (▽) button is still shown so the user can open the
// filter dialog, it just has no reset (✕) button and no filter details to show on hover.
// Mirrors the { job, task, periodFrom, periodTo } shape used by the Gantt resource-panel
// filter info (src/dhx/ganttdemo2/wrapper.js: _resourceFilterInfo / SetResourcePanelFilterInfo).
var _taskFilterInfo = null;

// Collapse/expand-all state for the tree timeline's folder rows (Job/Job Task
// sections). Toggled by the icon at the top-left of the grid — mirrors
// _allTasksCollapsed / ToggleCollapseExpandAll in src/dhx/ganttdemo2/wrapper.js.
var _allSectionsCollapsed = false;

// -------------------------------------------------------
// Loading overlay - shown while a full data (re)load is in progress. Same
// look/lifecycle as _loadingOverlay in src/dhx/ganttdemo2/wrapper.js: created
// once in BOOT (earliest point this add-in's JS runs), shown again at the
// start of every full reload entry point (Init/RefreshTimeline), hidden once
// that reload cycle's own render is done (LoadData for the initial
// Init->LoadData sequence, RefreshTimeline for subsequent reloads).
// -------------------------------------------------------
var _loadingOverlay = null;
var _loadingSafetyTimer = null;

// -------------------------------------------------------
// Part B pagination: bounded poll for the "remaining sections" background task result. AL fetches
// the first ~50-row page synchronously and enqueues a Page Background Task for the rest (see page
// 50621's EnqueueSectionsBackgroundTask); the fetched JSON is stashed in plain page vars from
// OnPageBackgroundTaskCompleted - this poll loop is what actually pulls it into the control add-in,
// via a normal JS-initiated synchronous trigger (OnPollSectionsResult), which AL answers by calling
// AppendSections itself - from a normal call stack, not the background-task completion - if
// something is pending. Bounded (not indefinite), same 500ms/60-attempt ceiling as
// src/dhx/ganttdemo2/wrapper.js's NotifyResourcePanelTaskPending/_resourcePanelPollTimer, but a
// self-rescheduling setTimeout (not a raw setInterval) - see the next comment.
// -------------------------------------------------------
var _sectionsPollTimer = null;
var _sectionsPollAttempts = 0;
var _sectionsPollActive = false;
var _sectionsPollInFlight = false; // guards against two OnPollSectionsResult calls ever being in flight together
var SECTIONS_POLL_INTERVAL_MS = 500;
var SECTIONS_POLL_MAX_ATTEMPTS = 60; // 60 x 500ms = 30s generous ceiling

// Rewritten from a raw setInterval to a self-rescheduling setTimeout that only fires the next
// InvokeExtensibilityMethod once the previous one has actually returned (success or error) - a
// fixed-cadence setInterval that ignores whether the prior round trip completed is the exact
// "wrong way" pattern Microsoft's control add-in performance guidance calls out as a trigger for
// the client's "reduced functionality" / unhealthy-add-in warning (see learn.microsoft.com/
// dynamics365/business-central/dev-itpro/developer/devenv-control-addin-bestpractices). Ported 1:1
// from src/dhx/request_assignment/wrapper.js's NotifyDayTaskLinesTaskPending/
// _scheduleDayTaskLinesPoll/_runDayTaskLinesPoll - the confirmed fix for the identical symptom on
// that sibling add-in (page 50710) - renamed to this file's existing Sections*/_sections* naming.
// _sectionsPollInFlight guards against ever having two OnPollSectionsResult calls in flight
// together.
function NotifySectionsTaskPending() {
    try {
        if (_sectionsPollTimer) {
            clearTimeout(_sectionsPollTimer);
            _sectionsPollTimer = null;
        }
        _sectionsPollAttempts = 0;
        _sectionsPollActive = true;
        _scheduleSectionsPoll();
    } catch (e) {
        console.error("NotifySectionsTaskPending failed:", e);
    }
}
window.NotifySectionsTaskPending = NotifySectionsTaskPending;

function _scheduleSectionsPoll() {
    if (!_sectionsPollActive) return;
    _sectionsPollTimer = setTimeout(_runSectionsPoll, SECTIONS_POLL_INTERVAL_MS);
}

function _runSectionsPoll() {
    _sectionsPollTimer = null;
    if (!_sectionsPollActive) return;

    _sectionsPollAttempts++;
    if (_sectionsPollAttempts > SECTIONS_POLL_MAX_ATTEMPTS) {
        _sectionsPollActive = false; // generous 30s ceiling already elapsed - give up
        return;
    }
    if (_sectionsPollInFlight) {
        // Previous round trip hasn't returned yet - reschedule instead of piling another call on
        // top of it.
        _scheduleSectionsPoll();
        return;
    }

    _sectionsPollInFlight = true;
    var onSettled = function () {
        _sectionsPollInFlight = false;
        _scheduleSectionsPoll();
    };
    try {
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod(
            "OnPollSectionsResult",
            [],
            false,
            onSettled,
            function (e) {
                console.error("OnPollSectionsResult poll failed:", e);
                onSettled();
            }
        );
    } catch (e) {
        console.error("OnPollSectionsResult poll failed:", e);
        onSettled();
    }
}

// Called by AL (from the OnPollSectionsResult trigger handler, via AppendSections) once a pending
// result was actually delivered - stops the poll burst early instead of waiting out the full
// timeout. Setting _sectionsPollActive false (not just clearing the timer) also blocks the
// in-flight call's own onSettled callback - which fires after this, from the same round trip -
// from resurrecting the loop.
function StopSectionsPolling() {
    _sectionsPollActive = false;
    if (_sectionsPollTimer) {
        clearTimeout(_sectionsPollTimer);
        _sectionsPollTimer = null;
    }
}
window.StopSectionsPolling = StopSectionsPolling;

function _createTskLoadingOverlay(host) {
    if (_loadingOverlay) return;

    var style = document.createElement("style");
    style.textContent = [
        "#tsk-loading-overlay {",
        "  position:absolute; inset:0; z-index:100000;",
        "  display:none; align-items:center; justify-content:center;",
        "  background:rgba(255,255,255,0.35);",
        "}",
        "#tsk-loading-overlay .tlo-box {",
        "  background:#fff; border:1px solid #d8d8d8; border-radius:6px;",
        "  box-shadow:0 6px 24px rgba(0,0,0,0.25);",
        "  padding:18px 26px; width:170px; text-align:center;",
        "  font:13px/1.4 'Segoe UI', Tahoma, sans-serif;",
        "}",
        "#tsk-loading-overlay .tlo-bar {",
        "  height:16px; border:1px solid #2f6fdb; border-radius:2px; overflow:hidden;",
        "  margin-bottom:10px; background:#fff;",
        "}",
        "#tsk-loading-overlay .tlo-bar-fill {",
        "  height:100%; width:200%;",
        "  background-image: repeating-linear-gradient(-55deg, #2f6fdb 0 8px, #eaf1fd 8px 16px);",
        "  animation: tlo-slide 0.9s linear infinite;",
        "}",
        "@keyframes tlo-slide { from { transform: translateX(-50%); } to { transform: translateX(0%); } }",
        "#tsk-loading-overlay .tlo-title { color:#2f6fdb; font-weight:700; font-size:16px; letter-spacing:1px; }",
        "#tsk-loading-overlay .tlo-sub { color:#8a8a8a; margin-top:2px; }"
    ].join("\n");
    document.head.appendChild(style);

    var overlay = document.createElement("div");
    overlay.id = "tsk-loading-overlay";
    overlay.innerHTML =
        '<div class="tlo-box">' +
            '<div class="tlo-bar"><div class="tlo-bar-fill"></div></div>' +
            '<div class="tlo-title">LOADING</div>' +
            '<div class="tlo-sub">Please wait...</div>' +
        '</div>';

    if (!host.style.position) host.style.position = "relative";
    host.appendChild(overlay);
    _loadingOverlay = overlay;
}

function _showTskLoading() {
    if (!_loadingOverlay) return;
    _loadingOverlay.style.display = "flex";
    // Safety fallback: never let the overlay get stuck forever if a reload cycle's hide
    // call is never reached (e.g. an error earlier in the AL load sequence).
    if (_loadingSafetyTimer) clearTimeout(_loadingSafetyTimer);
    _loadingSafetyTimer = setTimeout(_hideTskLoading, 180000);
}

function _hideTskLoading() {
    if (_loadingOverlay) _loadingOverlay.style.display = "none";
    if (_loadingSafetyTimer) { clearTimeout(_loadingSafetyTimer); _loadingSafetyTimer = null; }
}

//<< Inject CSS to hide default tabs : Day, Week, Month **** 2025.12.24
// Toggle helpers
function SetDefaultTabsVisible(visible) {
  var root = document.getElementById("scheduler_here");
  if (!root) return;
  if (visible) {
    root.classList.remove("dhx-hide-default-tabs");
  } else {
    root.classList.add("dhx-hide-default-tabs");
  }
}
//>>

// -------------------------------------------------------
// BOOT in startupScript.js calls this to build DOM and trigger ControlReady
// -------------------------------------------------------
window.BOOT = function() {
  try {    
    //<< Inject CSS to hide default tabs : Day, Week, Month **** 2025.12.24
    //only hides when root has the class dhx-hide-default-tabs
    const style = document.createElement("style");
    style.textContent = `
    /* Hide all built-in tabs (Day/Week/Month/Timeline) */
    #scheduler_here.dhx-hide-default-tabs .dhx_cal_tab { 
        display: none !important; 
    }

    /* Hide navigation buttons */
    #scheduler_here.dhx-hide-default-tabs .dhx_cal_prev_button,
    #scheduler_here.dhx-hide-default-tabs .dhx_cal_next_button,
    #scheduler_here.dhx-hide-default-tabs .dhx_cal_today_button {
        display: none !important;
    }

    /* Show only the date title and align it to the center */
    #scheduler_here.dhx-hide-default-tabs .dhx_cal_date {
        left: 50% !important;
        transform: translateX(-50%);
        margin: 0 !important;
        text-align: center !important;
    }

    /* Hide the entire header area to remove blank space */
    #scheduler_here .dhx_cal_navline {
        display: none !important;
    }

    /* Tree folder/parent labels - remove bold and use black color */
    .dhx_matrix_scell.folder,
    .dhx_matrix_scell.folder div,
    .dhx_scell_level0,
    .dhx_scell_level1,
    .dhx_scell_level2 {
        font-weight: normal !important;
        color: #000000 !important;
        text-transform: none !important;
        text-align: left !important;
    }

    /* Ensure all tree labels use normal font weight and black color */
    .dhx_matrix_scell {
        font-weight: normal !important;
        color: #000000 !important;
        text-transform: none !important;
        text-align: left !important;
    }

    /* Event styling: Day Planning bar, 3-part Requested/Assigned split.
       Colors are CSS custom properties so AL can override them at runtime
       (see SetBarColors below) — the values here are just defaults used
       until/unless AL sends different ones from setup. */
    #scheduler_here {
        --dp-color-envelope: #1B3A6B;
        --dp-color-envelope-border: #14294D;
        --dp-color-assigned: #548235; /* source of truth: AL codeunit 50609 "Color Constants Opti." AssColorTok */
        --dp-color-requested: #6FCF97; /* unrelated to codeunit 50609's skill palette - see ev.requested_color below */
        /* Default 3-part split (Assigned/Requested both valid and different) — overridable
           at runtime from Task Scheduler Setup's "Assigned High (%)"/"Requested High (%)"
           via SetBarColors below. Defaults stay 80/20 even when setup has no override. */
        --dp-height-assigned: 80%;
        --dp-height-requested: 20%;
        /* dp-bar-font-color (NOT --bar-font-color/"Daily Optimizer Setup"."Bar Font Color" -
           this scheduler has no Capacity bar of its own, so every bar here is skill-bearing and
           text/border colour comes exclusively from per-skill overrides injected by
           SetSkillFontBorderColors below, keyed to the "pts-skill-<token>" class added in
           event_class). This var is only the fallback default for a skill with no per-skill
           colour resolved (blank Skill, or codeunit 50609's own BarFontColorTok fallback). */
        --dp-bar-font-color: #000000;
    }

    /* Outer bar = envelope (earliest..latest of Requested/Assigned) — solid dark blue base.
       border-color default here is overridden per-skill via the injected "pts-skill-<token>"
       rules from SetSkillFontBorderColors (higher specificity, added later in <head>). */
    .dhx_cal_event.event-DayPlanning,
    .dhx_cal_event_line.event-DayPlanning,
    .dhx_event_line.event-DayPlanning {
        background: var(--dp-color-envelope) !important;
        border-color: var(--dp-color-envelope-border) !important;
        font-size: 14px !important;
        padding: 0 !important;
    }

    /* Wrapper filling the whole bar; positions the two inner strips + label */
    .dp-bar-wrap {
        position: relative;
        width: 100%;
        height: 100%;
        overflow: hidden;
    }

    /* Top strip: Assigned start/end sub-range. Height is --dp-height-assigned (default
       80%) of the envelope when both Assigned and Requested are valid and different
       (the 3-part case in event_bar_text below) — Requested gets the rest. Only
       applies to that 3-part split; the single full-height case overrides via inline
       style. */
    .dp-bar-assigned {
        position: absolute;
        top: 0;
        height: var(--dp-height-assigned);
        background: var(--dp-color-assigned) !important;
    }

    /* Bottom strip: Requested start/end sub-range (--dp-height-requested, default 20% —
       see .dp-bar-assigned above) */
    .dp-bar-requested {
        position: absolute;
        bottom: 0;
        height: var(--dp-height-requested);
        background: var(--dp-color-requested) !important;
    }

    /* Left-aligned label on top of both strips - keeps the Skill portion of the text
       visible first when the bar is too narrow for the full "<Skill> | <Resource>" text. */
    .dp-bar-label {
        position: absolute;
        inset: 0;
        display: flex;
        align-items: center;
        justify-content: flex-start;
        color: var(--dp-bar-font-color);
        font-size: 12px;
        white-space: nowrap;
        overflow: hidden;
        text-overflow: ellipsis;
        pointer-events: none;
        text-shadow: 0 0 2px rgba(0,0,0,0.7);
        z-index: 2;
        padding-left: 4px;
        text-align: left;
        min-width: 0;
    }

    /* ── Right-click context menu ─────────────────────────────── */
    #dhx-ctx-menu {
        position: fixed;
        z-index: 99999;
        background: #fff;
        border: 1px solid #c8c8c8;
        border-radius: 4px;
        box-shadow: 0 4px 12px rgba(0,0,0,0.18);
        padding: 4px 0;
        min-width: 190px;
        font-family: "Segoe UI", sans-serif;
        font-size: 13px;
        user-select: none;
    }
    #dhx-ctx-menu.hidden { display: none; }
    /* Any scheduler tooltip is suppressed while the right-click menu is open (class toggled in showMenu/hideMenu) */
    body.dhx-ctx-open .dhtmlXTooltip, body.dhx-ctx-open #tsk-filter-tooltip-popup { display: none !important; }
    .dhx-ctx-item {
        display: flex;
        align-items: center;
        gap: 8px;
        padding: 7px 14px;
        cursor: pointer;
        color: #333;
        white-space: nowrap;
    }
    .dhx-ctx-item:hover { background: #f0f4ff; color: #1a56db; }
    .dhx-ctx-item.ctx-cancel { color: #c00; }
    .dhx-ctx-item.ctx-cancel:hover { background: #fff0f0; }
    .dhx-ctx-separator {
        height: 1px;
        background: #e0e0e0;
        margin: 4px 0;
    }
    .dhx-ctx-icon {
        width: 16px;
        height: 16px;
        display: inline-flex;
        align-items: center;
        justify-content: center;
        flex-shrink: 0;
    }

    /* ── Job/Job Task filter toolbar (top-left of the timeline grid) ─── */
    #scheduler_here {
        position: relative;
    }
    #tsk-filter-toolbar {
        position: absolute;
        top: 6px;
        left: 34px;
        z-index: 70;
        display: flex;
        align-items: center;
        gap: 4px;
    }
    /* Collapse/Expand-all toggle icon — sits left of the filter toolbar, same
       overlay approach (a DOM sibling of the scheduler's own markup, so it
       survives internal re-renders). */
    #tsk-collapseall-icon {
        position: absolute;
        top: 6px;
        left: 6px;
        z-index: 71;
        display: inline-flex;
        align-items: center;
        justify-content: center;
        width: 22px;
        height: 22px;
        padding: 0;
        border: none;
        border-radius: 50%;
        background: #5f6368;
        cursor: pointer;
    }
    #tsk-collapseall-icon:hover {
        background: #2f8bfb;
    }
    #tsk-collapseall-icon:active {
        background: #1f6fe0;
    }
    /* Fixed body-level tooltip popup (never clipped by the grid's overflow:hidden) —
       same styling as the Gantt resource-panel filter tooltip for visual consistency.
       Background/font colour sourced from codeunit 50609's GetTooltipBackgroundColor/
       GetTooltipFontColor, same channel/vars as .dhtmlXTooltip.tooltip in style.css. */
    #tsk-filter-tooltip-popup {
        display: none;
        position: fixed;
        background: var(--tooltip-bg-color, #ffffff);
        color: var(--tooltip-font-color, #23272A);
        border: 1px solid #4a6fa5;
        border-radius: 5px;
        padding: 8px 12px;
        font-size: 12px;
        font-weight: normal;
        white-space: nowrap;
        z-index: 999999;
        box-shadow: 0 3px 10px rgba(0,0,0,0.25);
        min-width: 180px;
        pointer-events: none;
    }
    `;
    document.head.appendChild(style);
    //>>

    var div = document.getElementById("controlAddIn");
    // Ensure full fill
    div.style.width = "100%";
    div.style.height = "100%";
    div.style.margin = "0";
    div.style.padding = "0";
    div.style.background = "lightgrey";

    // Show immediately — earliest point this add-in's own JS runs, well before
    // ControlReady/Init/LoadData ever fire.
    _createTskLoadingOverlay(div);
    _showTskLoading();

    var scheduler_element = document.createElement("div");
    scheduler_element.id = "scheduler_here";
    scheduler_element.name = "scheduler_here";
    scheduler_element.style.width = "100%";
    scheduler_element.style.height = "100%";
    div.appendChild(scheduler_element);
    scheduler_element.classList.add("dhx-hide-default-tabs"); //**** 2025.12.24
    scheduler_here = scheduler_element;

    // Check library
    if (typeof scheduler === "undefined") {
        console.error("DHX scheduler library (dhtmlxscheduler.js) not found. Please include it in ControlAddIn Scripts.");
        return;
    }

    scheduler.plugins({
        timeline: true,
        treetimeline: true,
        tooltip: true,
    });

    // GLOBAL (not per-view) scheduler config, read internally as e.config.preserve_scale_length
    // by the timeline column-search loop. Without it, that loop stops once it exhausts its
    // initial (un-adjusted-for-ignores) date range, landing short of x_size DISPLAYED columns
    // whenever ignore_timeline is skipping a large share of hours (e.g. a narrow start/end
    // window) — it needs to keep extending the search range until it actually finds x_size
    // non-ignored columns, not just x_size raw ticks.
    scheduler.config.preserve_scale_length = true;

    // All Day Planning bars share the "event-DayPlanning" base class; the 3-part
    // Requested/Assigned split is drawn by event_text below, not by vacant/assigned color.
    // "pts-skill-<token>" is added so SetSkillFontBorderColors' injected per-skill <style>
    // rules (text colour + border colour) can target this specific bar's skill.
    scheduler.templates.event_class = function(start, end, ev) {
        return "event-DayPlanning pts-skill-" + safeCssToken(ev.skill);
    };

    // Compacts (not just hides) hour columns outside [timelineStartHour, timelineEndHour)
    // on the "timeline" view — a documented dhtmlx extension point: defining
    // scheduler.ignore_<viewname> makes that view's column-generation give ignored
    // columns zero width, unlike a CSS-based hide which would leave empty gaps.
    // Reads the live module-level vars, so it stays correct across RecreateTimelineView
    // calls without needing to be redefined.
    scheduler.ignore_timeline = function(date) {
        var h = date.getHours();
        return (h < timelineStartHour) || (h >= timelineEndHour);
    };

    function escapeHtml(text) {
        return String(text || "")
            .replace(/&/g, "&amp;")
            .replace(/</g, "&lt;")
            .replace(/>/g, "&gt;");
    }

    /// <summary>ISO-8601 week number - ported verbatim from src/dhx/request_assignment/wrapper.js's own isoWeekNumber (the reference implementation, see the standard-tooltip tooltip_text's own doc comment).</summary>
    function isoWeekNumber(dateValue) {
        var date = dateValue instanceof Date ? new Date(dateValue) : new Date(dateValue);
        if (isNaN(date.getTime())) return "";
        var utcDate = new Date(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()));
        var day = utcDate.getUTCDay() || 7;
        utcDate.setUTCDate(utcDate.getUTCDate() + 4 - day);
        var yearStart = new Date(Date.UTC(utcDate.getUTCFullYear(), 0, 1));
        return Math.ceil((((utcDate - yearStart) / 86400000) + 1) / 7);
    }

    function parseHHmmToMinutes(str) {
        if (!str) return null;
        var parts = String(str).split(':');
        if (parts.length < 2) return null;
        var h = parseInt(parts[0], 10), m = parseInt(parts[1], 10);
        if (isNaN(h) || isNaN(m)) return null;
        return h * 60 + m;
    }

    // Bar label: "<Skill> | <Resource Name>" - Assigned resource's name wins (it is the 6th
    // part of the event id), else the Requested resource's name; just "<Skill>" when neither.
    // (Replaces the old "<Skill> <H:mm>-<H:mm> | <Name>" - the time is drawn by the strips.)
    function barLabelText(ev) {
        var skill = String(ev.text == null ? '' : ev.text).split(' | ')[0];
        var idParts = ev.id ? String(ev.id).split('|') : [];
        var name = (idParts.length >= 6 && idParts[5]) || ev.requested_resource_name || '';
        return name ? skill + ' | ' + name : skill;
    }

    // A time value is "valid" only when both its Start and End are set (<> 0T on the AL
    // side, which serializes to a non-empty "HH:mm" string; missing/zero comes through blank).
    //
    // Renders the bar as:
    //  - Requested and Assigned both valid and DIFFERENT  -> 3 parts: full-width dark-blue
    //    envelope (start..end = earliest..latest of the two) + light-blue top-half strip for
    //    the Assigned sub-range + green bottom-half strip for the Requested sub-range.
    //  - Requested and Assigned both valid and EQUAL       -> 1 part: Assigned only, full height
    //    (same period, nothing to compare).
    //  - Only Assigned valid                                -> 1 part: Assigned only, full height.
    //  - Only Requested valid                                -> 1 part: Requested only, full height.
    //  - Neither valid                                       -> no strip, plain envelope + label.
    scheduler.templates.event_bar_text = function(start, end, ev) {
        var totalMin = (end - start) / 60000;
        var label = escapeHtml(barLabelText(ev));
        if (!(totalMin > 0)) {
            return '<div class="dp-bar-wrap"><div class="dp-bar-label">' + label + '</div></div>';
        }

        var envStartMin = start.getHours() * 60 + start.getMinutes();

        var assignedStartMin = parseHHmmToMinutes(ev.start_time_assigned);
        var assignedEndMin = parseHHmmToMinutes(ev.end_time_assigned);
        var assignedValid = (assignedStartMin !== null) && (assignedEndMin !== null);

        var requestedStartMin = parseHHmmToMinutes(ev.start_time_requested);
        var requestedEndMin = parseHHmmToMinutes(ev.end_time_requested);
        var requestedValid = (requestedStartMin !== null) && (requestedEndMin !== null);

        var sameRange = assignedValid && requestedValid &&
            (assignedStartMin === requestedStartMin) && (assignedEndMin === requestedEndMin);

        // colorOverride: an event's own resolved per-skill color (ev.requested_color, set by
        // AL's ResolveRequestedColor - see codeunit "DHX Data Handler") applied as an inline
        // !important style so it wins over the CSS "--dp-color-requested" rule (itself
        // !important - see the .dp-bar-requested rule above), which stays in place as the
        // fallback for a blank/unresolved color (no Skill Code on the row).
        function segmentHtml(cls, segStartMin, segEndMin, fullHeight, colorOverride) {
            var left = Math.max(0, Math.min(100, ((segStartMin - envStartMin) / totalMin) * 100));
            var width = Math.max(0, Math.min(100 - left, ((segEndMin - segStartMin) / totalMin) * 100));
            var extra = fullHeight ? ' top:0; bottom:auto; height:100%;' : '';
            var colorStyle = colorOverride ? ' background:' + colorOverride + ' !important;' : '';
            return '<div class="' + cls + '" style="left:' + left + '%; width:' + width + '%;' + extra + colorStyle + '"></div>';
        }

        var segmentsHtml = "";
        if (assignedValid && requestedValid && !sameRange) {
            segmentsHtml += segmentHtml('dp-bar-assigned', assignedStartMin, assignedEndMin, false);
            segmentsHtml += segmentHtml('dp-bar-requested', requestedStartMin, requestedEndMin, false, ev.requested_color);
        } else if (sameRange || assignedValid) {
            segmentsHtml += segmentHtml('dp-bar-assigned', assignedStartMin, assignedEndMin, true);
        } else if (requestedValid) {
            segmentsHtml += segmentHtml('dp-bar-requested', requestedStartMin, requestedEndMin, true, ev.requested_color);
        }

        return '<div class="dp-bar-wrap">' + segmentsHtml +
               '<div class="dp-bar-label">' + label + '</div></div>';
    };

    // Standard single-Day-Planning-line hover tooltip (2026-09-11, standard-tooltip unification -
    // see this add-in's project memory) - structure/CSS class names ported from the reference
    // implementation, src/dhx/request_assignment/wrapper.js's requestTooltipHtml/
    // assignmentTooltipHtml, so every DHX add-in shows the same "Job and Task" table / Skill+Sqnc+
    // weekday+date head / Request-vs-Assigned Time+Resource table for a single line. Shell stays
    // DHTMLX's own .dhtmlXTooltip.tooltip (scheduler's tooltip plugin, see style.css) - only the
    // INNER content markup changes here.
/// <summary>Single-line tooltip number cell: em-dash when the value is missing, otherwise rounded to 2 decimals + unit.</summary>
    function ttNum(v, unit) {
        if (v === undefined || v === null || v === "") return "\u2014";
        return (Math.round(Number(v) * 100) / 100) + unit;
    }
    
    scheduler.templates.tooltip_text = function(start, end, ev) {
        var formatDateOnly = scheduler.date.date_to_str("%d %M %Y");
        // Parse event ID: "JobNo|JobTaskNo|DayNo|DayLineNo|ResNo|ResName" - job/task/jobDescription/
        // taskDescription/sequenceNo below now come straight from their own real fields
        // (codeunit 50604's GetYUnitElementsJSON_Project(_Paged) - 2026-09-11 addition) rather than
        // being parsed out of 'id' the way resno/resname still are here (no equivalent real field
        // for those two yet - 'id' stays the source for them, unchanged from before).
        var resno = "";
        var resname = "";
        var parts = ev.id ? String(ev.id).split('|') : [];
        if (parts.length >= 5) {
            resno = parts[4] || "";
            resname = parts[5] || "";
        }

        var reqTime = (ev.start_time_requested || "—") + "–" + (ev.end_time_requested || "—");
        var assignedTimeKnown = !!(ev.start_time_assigned || ev.end_time_assigned);
        var assignedTime = assignedTimeKnown ? ((ev.start_time_assigned || "—") + "–" + (ev.end_time_assigned || "—")) : "—";
        var timeDiffers = assignedTimeKnown &&
            (parseHHmmToMinutes(ev.start_time_assigned) !== parseHHmmToMinutes(ev.start_time_requested) ||
                parseHHmmToMinutes(ev.end_time_assigned) !== parseHHmmToMinutes(ev.end_time_requested));

        var reqResourceLabel = ev.requested_resource_name || ev.requested_resource_no || "—";
        var assignedResourceLabel = resname || resno || "—";

        return (
            '<div class="standard-tooltip-context">' +
                '<div class="standard-tooltip-context-title">Job and Task</div>' +
                '<table class="standard-tooltip-table standard-tooltip-context-table"><tbody>' +
                    '<tr><td>' + escapeHtml(ev.job || "—") + '</td><td>' + escapeHtml(ev.jobDescription || "—") + '</td></tr>' +
                    '<tr><td>' + escapeHtml(ev.task || "—") + '</td><td>' + escapeHtml(ev.taskDescription || "—") + '</td></tr>' +
                '</tbody></table>' +
            '</div>' +
            '<div class="standard-tooltip-head">' +
                '<div class="standard-tooltip-title">Skill: ' + escapeHtml(ev.skill || "—") + '</div>' +
                '<div class="standard-tooltip-detail">Sqnc ' + escapeHtml(ev.sequenceNo != null ? ev.sequenceNo : "—") + '</div>' +
                '<div class="standard-tooltip-detail">' + escapeHtml(scheduler.date.date_to_str("%l")(start)) + ' (wk ' + isoWeekNumber(start) + ')</div>' +
                '<div class="standard-tooltip-detail">' + escapeHtml(formatDateOnly(start)) + '</div>' +
                '<div class="standard-tooltip-detail">Status: ' + escapeHtml(ev.plan_status || "—") + '</div>' +
            '</div>' +
            '<table class="standard-tooltip-table"><thead><tr><th></th><th>Request</th><th>Assigned</th></tr></thead><tbody>' +
                '<tr><th>Time</th><td>' + escapeHtml(reqTime) + '</td><td class="' + (timeDiffers ? "standard-tooltip-different" : "") + '">' + escapeHtml(assignedTime) + '</td></tr>' +
                '<tr><th>Hours</th><td>' + escapeHtml(ttNum(ev.requested_hours, " h")) + '</td><td>' + escapeHtml(ttNum(ev.assigned_hours, " h")) + '</td></tr>' +
                '<tr><th>Idle</th><td>' + escapeHtml(ttNum(ev.non_working_minutes_requested, " min")) + '</td><td>' + escapeHtml(ttNum(ev.non_working_minutes_assigned, " min")) + '</td></tr>' +
                '<tr><th>Resource</th><td>' + escapeHtml(reqResourceLabel) + '</td><td>' + escapeHtml(assignedResourceLabel) + '</td></tr>' +
            '</tbody></table>'
        );
    };

    scheduler.locale.labels.timeline_tab = "Timeline";
    scheduler.locale.labels.section_custom="Section";
    scheduler.config.details_on_create=true;
    scheduler.config.details_on_dblclick=false; // Disable opening lightbox on double click

    // Start weeks on Monday
    scheduler.config.start_on_monday = true;

    // Top title for the timeline tab (show week period)
    const weekTitleFmt = scheduler.date.date_to_str("%d %M %Y");
    scheduler.templates.timeline_date = function (start, end) {
        // end is exclusive; subtract 1 day
        const endIncl = scheduler.date.add(end, -1, "day");
        return "Week date from " + weekTitleFmt(start) + " to " + weekTitleFmt(endIncl);
    };

    scheduler.date.timeline_start = function(date){
        return scheduler.date.week_start(date); // respects start_on_monday
    };
    
    scheduler.config.lightbox.sections=[	
        {name:"description", height:60, map_to:"text", type:"textarea" , focus:true},
        {name:"custom", height:30, type:"timeline", options:null , map_to:"section_id" }, //type should be the same as name of the tab
        {name:"time", height:72, type:"time", map_to:"auto"},
        // << NEW: resource picker block >>
        {name:"resource", height:80, type:"resourcePicker", map_to:"resource_id"},
        // NEW: BC Planning (visible for existing)
        {name:"bcPlanning", height:50, type:"bcPlanning", map_to:"bc_dummy"}
    ];

    // Add a custom button to the lightbox to open a BC page
    // - Clicking it will raise an event to AL without closing the lightbox
    // Labels
    scheduler.locale.labels.section_bcPlanning = "BC Planning";
    scheduler.locale.labels.planning_line_btn = "Planning Line";
    scheduler.locale.labels.open_resource_btn = "Get Resource";

    // === NEW: BC Planning block (button inside section, never in footer) ===
    scheduler.form_blocks.bcPlanning = {
        render: function () {
            return (
                '<div class="bc-planning" style="padding:6px 12px;' + (bcPlanningVisible ? '' : 'display:none;') + '">' +
                    '<div style="margin:6px 0;">' +
                        '<button type="button" id="btnPlanningLine" class="dhx_btn">' +
                            (scheduler.locale.labels.planning_line_btn || 'Planning Line') +
                        '</button>' +
                    '</div>' +
                '</div>'
            );
        },
        set_value: function (node, value, ev) {
            // toggle visibility per event type
            node.style.display = bcPlanningVisible ? '' : 'none';

            var btn = node.querySelector('#btnPlanningLine');
            if (btn && !btn._wired) {
                btn._wired = true;
                btn.addEventListener('click', function (e) {
                    e.preventDefault();
                    e.stopPropagation();
                    var lbId = scheduler.getState().lightbox_id;
                    var cur = lbId ? scheduler.getEvent(lbId) : null;
                    var payload = cur ? {
                        id: lbId,
                        text: cur.text,
                        start_date: cur.start_date,
                        end_date: cur.end_date,
                        section_id: cur.section_id,
                        resource_id: cur.resource_id || '',
                        resource_name: cur.resource_name || ''
                    } : {};
                    console.log('Planning Line button clicked for event:', lbId, payload);
                    Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('OnPlanningLineClick', [String(lbId || ''), JSON.stringify(payload)]);
                });
            }
        },
        get_value: function (node, ev) {
            // no data to persist from this section
            return ev.text;
        },
        focus: function (node) {}
    };

    // Custom lightbox form block
    scheduler.form_blocks.resourcePicker = {
        render: function () {
            return (
                '<div class="resource-picker" style="padding:6px 12px;' + (resourceBlockVisible ? '' : 'display:none;') + '">' +
                    '<div style="margin:6px 0;">' +
                        '<label style="width:120px;display:inline-block;">Resource Id</label>' +
                        '<input type="text" id="resource_id_input" style="width:220px;">' +
                        '<button type="button" id="btnGetResource" style="margin-left:8px;">' +
                            (scheduler.locale.labels.get_resource_btn || "Get Resource") +
                        '</button>' +
                    '</div>' +
                    '<div style="margin:6px 0;">' +
                        '<label style="width:120px;display:inline-block;">Resource Name</label>' +
                        '<input type="text" id="resource_name_input" style="width:220px;">' +
                    '</div>' +
                '</div>'
            );
        },
        set_value: function (node, value, ev) {
            // keep current visibility
            node.style.display = resourceBlockVisible ? '' : 'none';
            var idInput = node.querySelector('#resource_id_input');
            var nameInput = node.querySelector('#resource_name_input');
            if (idInput) idInput.value = ev.resource_id || '';
            if (nameInput) nameInput.value = ev.resource_name || '';

            var btn = node.querySelector('#btnGetResource');
            if (btn && !btn._wired) {
                btn._wired = true;
                btn.addEventListener('click', function () {
                    var lbId = scheduler.getState().lightbox_id;
                    var cur = lbId ? scheduler.getEvent(lbId) : null;
                    var payload = cur ? {
                        id: cur.id,
                        text: cur.text,
                        start_date: cur.start_date,
                        end_date: cur.end_date,
                        section_id: cur.section_id,
                        resource_id: idInput?.value || cur.resource_id || '',
                        resource_name: nameInput?.value || cur.resource_name || ''
                    } : {};
                    Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OnOpenResourcePage", [lbId || "", JSON.stringify(payload)]);
                });
            }
        },
        get_value: function (node, ev) {
            var idInput = node.querySelector('#resource_id_input');
            var nameInput = node.querySelector('#resource_name_input');
            ev.resource_id = idInput ? idInput.value : '';
            ev.resource_name = nameInput ? nameInput.value : '';
            return ev.resource_id; // saved into map_to ("resource_id")
        },
        focus: function (node) {
            var idInput = node.querySelector('#resource_id_input');
            if (idInput) idInput.focus();
        }
    };

    scheduler.config.drag_create = true;

    // //console.log("EarliestPlanningDate: ",EarliestPlanningDate);
    // scheduler.init('scheduler_here');

    // ***** events triger block

    // Custom event registration for section double-click
    scheduler.attachEvent("onSectionDblClick", function(sectionId, label, viewdate) {
        // Get the current view period (start and end dates)
        var state = scheduler.getState();
        var periodStartDate = state.min_date;
        var periodEndDate = state.max_date;
        
        // Optional: Get all events in this section within the current view period
        var eventsInSection = scheduler.getEvents(periodStartDate, periodEndDate).filter(function(ev) {
            return ev.section_id === sectionId;
        });
        
        // Create payload with section info and period dates
        var payload = {
            sectionId: sectionId,
            label: label,
            viewdate: viewdate,
            periodStart: periodStartDate.toISOString(),
            periodEnd: periodEndDate.toISOString(),
            eventCount: eventsInSection.length
        };
        
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OnSectionDblClick", [sectionId, label, JSON.stringify(payload)]);
    });

    // DOM handler to fire the custom event
    (function wireSectionDblClick() {
        var root = document.getElementById("scheduler_here");
        if (!root) return;

        root.addEventListener("dblclick", function(e) {
            // Find the label cell and row
            var sectionCell = e.target.closest(".dhx_matrix_scell");
            var sectionRow = e.target.closest(".dhx_timeline_label_row");        
            if (sectionCell && sectionRow) {
                // Get the sectionId from the row's data-row-id attribute
                var sectionId = sectionRow.getAttribute("data-row-id") || "";
                // Get the label from the cell
                var label = sectionCell.textContent.trim();
                var viewdate = scheduler.getState().date;
                scheduler.callEvent("onSectionDblClick", [sectionId, label, viewdate]);
                e.stopPropagation();
                e.preventDefault();
            }
        });
    })();

    //<<<<< Left-right navigation bottons click event
    (function wireTimelineArrows() {
        function notify() {
            var st = scheduler.getState();
            var payload = {
                mode: st.mode,
                start: new Date(st.min_date).toISOString(),
                end: new Date(st.max_date).toISOString()
            };
            Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OnTimelineNavigate", [JSON.stringify(payload)]);
        }

        var root = document.getElementById("scheduler_here");
        if (root && !root._navWired) {
            root._navWired = true;
            // Delegate so it survives header re-renders
            root.addEventListener("click", function (e) {
                if (e.target.closest(".dhx_cal_prev_button")) {
                    setTimeout(notify, 0);
                } else if (e.target.closest(".dhx_cal_next_button")) {
                    setTimeout(notify, 0);
                }
            });
        }
    })();
    //>>

    scheduler.attachEvent("onDblClick", function (id, ev){
        console.log("Event onDblClick:", id, ev);
        
        // Capture event data after resize/drag
        var eventData = {
            id: id,
            text: ev.text,
            start_date: ev.start_date,
            end_date: ev.end_date,
            section_id: ev.section_id
        };        
        
        // Send to BC
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OnEventDblClick", [id, JSON.stringify(eventData)]);

        // Block default lightbox opening
        return false;
    });

    // After the lightbox is built, toggle resource block and footer button
    scheduler.attachEvent("onLightbox", function (id) {
        // Apply section visibility after DOM exists
        var res = document.querySelector(".dhx_cal_light .resource-picker");
        if (res) res.style.display = resourceBlockVisible ? "" : "none";

        var bc = document.querySelector(".dhx_cal_light .bc-planning");
        if (bc) bc.style.display = bcPlanningVisible ? "" : "none";
    });

    // Mark events created from the UI (drag-create) - unchanged from before: the temp event
    // is left in the data store as-is here, so it renders immediately as a normal draft bar
    // on the timeline while the user is still mid-interaction, before any lightbox decision
    // is made.
    scheduler.attachEvent("onEventCreated", function (id) {
        var ev = scheduler.getEvent(id);
        if (ev) ev._isNewForLightbox = true;
        return true;
    });

    // New event creation (drag-create on the timeline) is handled entirely by BC now - the
    // Day Planning Card (page 50668), not the native DHTMLX lightbox. onBeforeLightbox (not
    // onEventCreated) is the right interception point: it can cancel just the LIGHTBOX while
    // leaving the draft event/bar drawn on the timeline exactly where the user dragged it -
    // that draft stays visible for as long as the BC Card is open, and only disappears once
    // RefreshSchedule() (called from AL after the Card closes, Save or Cancel either way)
    // does its normal scheduler.clearAll() + reparse-from-BC cycle: on Save the real saved
    // event takes its place, on Cancel nothing new comes back and the draft is simply gone -
    // no separate "delete the draft" step needed on either path.
    //
    // start_date/end_date of the drag both get sent - AL uses start_date for Plan Date and
    // prefills Start/End Time Requested from the drag's own start/end clock time (the user can
    // still change either on the Card). The drag is still constrained to a single day by
    // construction: only the Plan Date comes from start_date, so a drag that happens to cross
    // midnight simply has its end time's DATE component ignored, not its time-of-day.
    scheduler.attachEvent("onBeforeLightbox", function (id) {
        var ev = scheduler.getEvent(id);
        var isNew = !!(ev && ev._isNewForLightbox);

        if (isNew) {
            var sectionId = ev.section_id || '';
            var startDateIso = ev.start_date ? new Date(ev.start_date).toISOString() : '';
            var endDateIso = ev.end_date ? new Date(ev.end_date).toISOString() : '';
            if (sectionId && startDateIso) {
                Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OnDragCreateDayPlanning", [sectionId, startDateIso, endDateIso]);
            }
            return false; // cancel the lightbox only - the draft bar stays on the timeline
        }

        resourceBlockVisible = false;
        bcPlanningVisible = true;
        return true;
    });

    scheduler.attachEvent("onAfterLightbox", function(){
        var id = scheduler.getState().lightbox_id;
        var ev = id ? scheduler.getEvent(id) : null;
        if (ev) delete ev._isNewForLightbox;
        resourceBlockVisible = false;
        bcPlanningVisible = false;
        var res = document.querySelector(".dhx_cal_light .resource-picker");
        if (res) res.style.display = "none";
        var bc = document.querySelector(".dhx_cal_light .bc-planning");
        if (bc) bc.style.display = "none";
    });

    // Attach resize event
    scheduler.attachEvent("onEventChanged", function(id, ev){
        if (ev) delete ev._isNewForLightbox; // new event is no longer "new"

        // Validate same-day event
        var s = ev && ev.start_date ? new Date(ev.start_date) : null;
        var e = ev && ev.end_date ? new Date(ev.end_date) : null;
        if (s && e) {
            var sameDay = s.getFullYear() === e.getFullYear() &&
                        s.getMonth() === e.getMonth() &&
                        s.getDate() === e.getDate();
            if (!sameDay) {
                alert("Start date and end date must be on the same day.");
                // Remove the just-created event to effectively cancel the add
                if (typeof scheduler !== "undefined") {
                    scheduler.deleteEvent(id, true);
                }
                return false;
            }
        }

        console.log("Event changed:", id, ev);

        // Capture event data after resize/drag
        var eventData = {
            id: id,
            text: ev.text,
            start_date: ev.start_date,
            end_date: ev.end_date,
            section_id: ev.section_id
        };

        // Also reset after closing the lightbox (Cancel or Save)
        scheduler.attachEvent("onAfterLightbox", function(){
            var id = scheduler.getState().lightbox_id;
            var ev = id ? scheduler.getEvent(id) : null;
            if (ev) delete ev._isNewForLightbox;
            resourceBlockVisible = false;
            var n = document.querySelector(".dhx_cal_light .resource-picker");
            if (n) n.style.display = "none";
        });
        
        // Send to BC
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OnEventChanged", [id, JSON.stringify(eventData)]);
    });

    scheduler.attachEvent("onEventAdded", function(id,ev){
        if (ev) delete ev._isNewForLightbox;   // <— important

        // Validate same-day event
        var s = ev && ev.start_date ? new Date(ev.start_date) : null;
        var e = ev && ev.end_date ? new Date(ev.end_date) : null;
        if (s && e) {
            var sameDay = s.getFullYear() === e.getFullYear() &&
                        s.getMonth() === e.getMonth() &&
                        s.getDate() === e.getDate();
            if (!sameDay) {
                alert("Start date and end date must be on the same day.");
                // Remove the just-created event to effectively cancel the add
                if (typeof scheduler !== "undefined") {
                    scheduler.deleteEvent(id, true);
                }
                return false;
            }
        }

        console.log("New Event:", ev);
        
        // Capture event data after resize/drag
        var eventData = {
            id: id,
            text: ev.text,
            start_date: ev.start_date,
            end_date: ev.end_date,
            section_id: ev.section_id,
            resource_id: ev.resource_id || '',
            resource_name: ev.resource_name || ''
        };
        
        // Send to BC
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("onEventAdded", [id,JSON.stringify(eventData)]);
        return true;
    });
    // ***** end of events triger block

    // Tell AL we are safe to call now
    Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("ControlReady", []);

  } catch (e) {
    console.warn("BOOT warning:", e);
  }
}

// Called from AL (setup-driven) to override the Day Planning bar colors defined
// as CSS custom properties above. colorsJson keys: envelope, envelopeBorder,
// assigned, requested — any key can be omitted to keep that color's default.
function SetBarColors(colorsJson) {
    try {
        var colors = ParseJSonTxt(colorsJson) || {};
        var root = document.getElementById("scheduler_here");
        if (!root) return;
        if (colors.envelope) root.style.setProperty("--dp-color-envelope", colors.envelope);
        if (colors.envelopeBorder) root.style.setProperty("--dp-color-envelope-border", colors.envelopeBorder);
        if (colors.assigned) root.style.setProperty("--dp-color-assigned", colors.assigned);
        if (colors.requested) root.style.setProperty("--dp-color-requested", colors.requested);
        // 3-part bar split (Assigned/Requested both valid and different) — from Task
        // Scheduler Setup's "Assigned High (%)"/"Requested High (%)". Left at their CSS
        // defaults (80%/20%) whenever setup doesn't override them (0/blank).
        if (colors.assignedHeight) root.style.setProperty("--dp-height-assigned", colors.assignedHeight + "%");
        if (colors.requestedHeight) root.style.setProperty("--dp-height-requested", colors.requestedHeight + "%");
        // Text/border colour is per-skill now (see SetSkillFontBorderColors below) - this
        // scheduler has no Capacity bar of its own, so there is no longer any bar here that
        // should read "Daily Optimizer Setup"."Bar Font Color"/GetBarFontColor.
        // Hover/tooltip popup colours (dhtmlXTooltip + #tsk-filter-tooltip-popup) - set on
        // document.documentElement rather than "root" (#scheduler_here) since both popups are
        // appended at document.body level, outside #scheduler_here's own DOM subtree.
        if (colors.tooltipBg) document.documentElement.style.setProperty("--tooltip-bg-color", colors.tooltipBg);
        if (colors.tooltipFont) document.documentElement.style.setProperty("--tooltip-font-color", colors.tooltipFont);
    } catch (e) {
        console.warn("SetBarColors: invalid colorsJson", colorsJson, e);
    }
}

function safeCssToken(txt) {
    return String(txt == null ? "" : txt).replace(/[^a-zA-Z0-9_-]/g, "_");
}

// AL-callable: SetSkillFontBorderColors - applies per-skill bar text/border colour (codeunit
// 50609 "Visual Default Settings"' GetSkillFontColor/GetSkillBorderColor, via codeunit 50604
// "DHX Data Handler"'s BuildSkillFontBorderColorsJson) by injecting one CSS rule pair per skill,
// keyed to the "pts-skill-<token>" class event_class adds to every Day Planning bar above.
// skillsJson shape: [{code, fontColor, borderColor}, ...].
function SetSkillFontBorderColors(skillsJson) {
    try {
        var skills = ParseJSonTxt(skillsJson) || [];
        var css = skills.map(function (s) {
            var token = safeCssToken(s.code);
            // Full "border" shorthand, not just "border-color": these classes have no
            // border-width/border-style anywhere in dhtmlxscheduler.css's own defaults, so a bare
            // border-color rule renders no visible border at all (default border-style is "none").
            return ".pts-skill-" + token + " .dp-bar-label{color:" + (s.fontColor || "#000000") + "!important;}\n" +
                ".dhx_cal_event.event-DayPlanning.pts-skill-" + token + "," +
                ".dhx_cal_event_line.event-DayPlanning.pts-skill-" + token + "," +
                ".dhx_event_line.event-DayPlanning.pts-skill-" + token +
                "{border:1px solid " + (s.borderColor || "#14294D") + "!important;}";
        }).join("\n");
        var styleEl = document.getElementById("pts-skill-colors");
        if (!styleEl) {
            styleEl = document.createElement("style");
            styleEl.id = "pts-skill-colors";
            document.head.appendChild(styleEl);
        }
        styleEl.textContent = css;
    } catch (e) {
        console.warn("SetSkillFontBorderColors: invalid skillsJson", skillsJson, e);
    }
}

function Init(dataelements, EarliestPlanningDate) {
    // First JS call of the initial load cycle (ControlReady -> Init -> LoadData) — make sure
    // the overlay is showing even if BOOT's own earliest-show got missed for some reason.
    // Hidden at the end of LoadData(), the true last step of that cycle.
    _showTskLoading();

    // Parse input safely (supports JSON string or object)
    let parsed = ParseJSonTxt(dataelements);
    // Always use an array for y_unit, even if empty
    var elements = (parsed && Array.isArray(parsed.data)) ? parsed.data : [];
    if (!Array.isArray(elements)) elements = [];

    // If no sections, inject a dummy "No Data" section
    if (elements.length === 0) {
        elements = [{
            key: "nodata",
            label: "No Data"
        }];
    }

    // Remove existing timeline view if it exists (prevents duplicate view error)
    if (scheduler.matrix && scheduler.matrix.timeline) {
        scheduler.deleteView && scheduler.deleteView("timeline");
        delete scheduler.matrix.timeline;
    }

    // Defensive: set header to avoid DOM warnings if hiding tabs
    scheduler.config.header = ["date"];

    // Create timeline view (always with a valid y_unit array)
    RecreateTimelineView(elements);

    var anchorDate = applyTimelineStartHour(EarliestPlanningDate);
    scheduler.init('scheduler_here', anchorDate, "timeline");

    // Wire right-click context menu now that scheduler DOM exists
    setupContextMenu();

    // Wire the hover tooltip on the left-panel (task list) rows - same content as the Gantt task list's
    setupSectionTooltip();

    // Wire the Job/Job Task filter toolbar now that scheduler DOM exists
    setupFilterToolbar();

    // Wire the Collapse/Expand All icon now that the tree timeline exists
    setupCollapseAllToggle();

    // Notify BC
    Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OnAfterInit", []);
}

var _tskHolidays = {}; // { "YYYY-MM-DD": "Description" } - Base Calendar non-working days (Mon-Fri)

// AL-callable: weekend/holiday cell colours + holiday list (same source as the Gantt)
function SetDayOffInfo(weekendColorHex, holidayColorHex, holidaysJsonTxt) {
    try {
        var root = document.getElementById("scheduler_here");
        if (root) {
            if (weekendColorHex) root.style.setProperty("--tsk-weekend-color", weekendColorHex);
            if (holidayColorHex) root.style.setProperty("--tsk-holiday-color", holidayColorHex);
        }
        _tskHolidays = {};
        var list = JSON.parse(holidaysJsonTxt || "[]");
        for (var i = 0; i < list.length; i++) if (list[i].date) _tskHolidays[list[i].date] = list[i].description || "Holiday";
        if (typeof scheduler !== "undefined" && scheduler.updateView) scheduler.updateView();
    } catch (e) {
        console.warn("SetDayOffInfo failed", e);
    }
}
window.SetDayOffInfo = SetDayOffInfo;

function tskDayOffClass(date) {
    var d = date.getDay();
    if (d === 0 || d === 6) return "tsk-weekend";
    var key = date.getFullYear() + "-" + ("0" + (date.getMonth() + 1)).slice(-2) + "-" + ("0" + date.getDate()).slice(-2);
    return _tskHolidays[key] ? "tsk-holiday" : "";
}

function LoadData(eventsJson) {
    console.log("LoadData called with:", eventsJson);
    if (!scheduler_here) {
        console.warn("scheduler not initialized. Call Init() first.");
        return;
    }

    try {
        if (typeof scheduler === "undefined") {
            console.error("DHX Scheduler library not loaded. Cannot load data.");
            return;
        }

        scheduler.clearAll();

        // Always parse and validate events array
        let parsedEvents = ParseJSonTxt(eventsJson);
        let events = [];
        if (parsedEvents) {
            if (Array.isArray(parsedEvents.data)) {
                events = parsedEvents.data;
            } else if (Array.isArray(parsedEvents)) {
                events = parsedEvents;
            }
        }
        if (!Array.isArray(events)) events = [];
        if (events.length > 0) {
            scheduler.parse(events); // load events into scheduler
        }

    } catch (err) {
        console.error("Unexpected error in LoadData:", err);
    } finally {
        // True last step of the initial load cycle (ControlReady -> Init -> LoadData) —
        // always hide, even if parsing threw, so the overlay never gets stuck.
        _hideTskLoading();
    }
}

// Defensive JSON parser
function ParseJSonTxt(jsonText) {
    let parsed;
    const toJsonString = (s) => {
        return s
            .replace(/'/g, '"')
            .replace(/([{,]\s*)([a-zA-Z_]\w*)(\s*:)/g, '$1"$2"$3');
    };
    try {
        if (typeof jsonText === "string") {
            try {
                parsed = JSON.parse(jsonText);
            } catch {
                const normalized = toJsonString(jsonText);
                parsed = JSON.parse(normalized);
            }
        } else if (typeof jsonText === "object" && jsonText !== null) {
            parsed = jsonText;
        }
    } catch (e) {
        console.log("Invalid JSON for dataelements:", e, jsonText);
        return false;
    }
    return parsed;
}

function UpdateEventId(EventIdsJsonTxt) {
    console.log("UpdateEventId called with:", EventIdsJsonTxt);
    /*
    EventIdsJsonTxt = 
    {
        "OldEventId": "OldEventId",
        "NewEventId": "NewEventId",
    }
    */
   // Be tolerant to trailing commas in the incoming JSON
    if (typeof EventIdsJsonTxt === "string") {
        EventIdsJsonTxt = EventIdsJsonTxt.replace(/,\s*([}\]])/g, "$1");
    }

    const payload = ParseJSonTxt(EventIdsJsonTxt);
    if (!payload) {
        alert("UpdateEventId: invalid JSON");
        return;
    }

    const oldId = payload.OldEventId;
    const newId = payload.NewEventId;

    if (oldId == null || newId == null) {
        alert("UpdateEventId: OldEventId/NewEventId are required");
        return;
    }
    if (String(oldId) === String(newId)) {
        alert("UpdateEventId: ids are identical; nothing to change");
        return;
    }
    if (typeof scheduler === "undefined") {
        alert("UpdateEventId: scheduler not initialized");
        return;
    }

    const ev = scheduler.getEvent(oldId);
    if (!ev) {
        alert("UpdateEventId: event not found for OldEventId: " + oldId);
        return;
    }
    if (scheduler.getEvent(newId)) {
        alert("UpdateEventId: an event with NewEventId already exists: " + newId);
        return;
    }

    // Official way to remap an event id
    scheduler.changeEventId(oldId, newId);
    scheduler.updateEvent(newId);
    
    // Notify BC (optional)
    Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OnAfterEventIdUpdated", [oldId, newId]);
}

// Allow AL to update fields of the currently opened lightbox event
// Example input:
//   {
//     "text": "New description",
//     "section_id": "1010",
//     "start_date": "2025-11-07T19:25:00Z",
//     "end_date": "2025-11-08T11:55:00Z"
//   }
function SetLightboxEventValues(valuesJsonTxt, ResourceId, ResourceName) {
    console.log("SetLightboxEventValues called with:", valuesJsonTxt, ResourceId, ResourceName);

    // valuesJsonTxt is optional; only use it if it’s an object
    var values = ParseJSonTxt(valuesJsonTxt);

    if (typeof scheduler === "undefined") return;

    var lbId = scheduler.getState().lightbox_id;
    if (!lbId) return;

    var ev = scheduler.getEvent(lbId);
    if (!ev) return;

    // Apply optional fields from JSON
    if (values && typeof values === "object") {
        if ("text" in values) ev.text = values.text;
        if ("section_id" in values) ev.section_id = values.section_id;
        if (values.start_date) ev.start_date = new Date(values.start_date);
        if (values.end_date) ev.end_date = new Date(values.end_date);
    }

    // Always use the arguments to set resource fields
    if (ResourceId != null) ev.resource_id = ResourceId;
    if (ResourceName != null) {
        ev.resource_name = ResourceName;
        // keep event description in sync with resource name
        ev.text = ResourceName;
    }

    // Update inputs in the open lightbox UI from the arguments
    var box = document.querySelector(".dhx_cal_light");
    if (box) {
        var idInput = box.querySelector('#resource_id_input');
        var nameInput = box.querySelector('#resource_name_input');
        if (idInput && ResourceId != null) idInput.value = ResourceId;
        if (nameInput && ResourceName != null) nameInput.value = ResourceName;
    }

    // Also update the built-in "description" section so Save uses new text
    try {
        var descSection = scheduler.formSection && scheduler.formSection("description");
        if (descSection && typeof descSection.setValue === "function") {
            descSection.setValue(ev.text || "");
        }
    } catch (e) {
        // ignore if lightbox not open or API unavailable
    }

    scheduler.updateEvent(lbId);
}

function RefreshTimeline(resourcesJson, eventsJson, dateAnchor) {
    console.log("resourcesJson:", resourcesJson);
    console.log("eventsJson:", eventsJson);

    // Self-contained full reload cycle (sections + events + view in one shot) — show at the
    // start, hide in the finally below so it never gets stuck even if something throws.
    _showTskLoading();

    try {
        //debugger;
        // 1) Parse and update sections (y_unit)
        var resources = ParseJSonTxt(resourcesJson);
        var sections = (resources && Array.isArray(resources.data)) ? resources.data : [];
        if (!Array.isArray(sections)) sections = [];

        // If no sections, inject a dummy "No Data" section
        let onlyNoData = false;
        if (sections.length === 0) {
            sections = [{ key: "nodata", label: "No Data" }];
            onlyNoData = true;
        }

        RecreateTimelineView(sections);

        // 2) Reload events
        scheduler.clearAll();
        let parsedEvents = ParseJSonTxt(eventsJson);
        let events = [];
        if (!onlyNoData && parsedEvents) {
            if (Array.isArray(parsedEvents.data)) {
                events = parsedEvents.data;
            } else if (Array.isArray(parsedEvents)) {
                events = parsedEvents;
            }
        }
        if (!Array.isArray(events)) events = [];

        scheduler.parse(events);

        // 3) Move view to the week containing dateAnchor (if provided)
        let anchor = null;
        if (dateAnchor) {
            if (dateAnchor instanceof Date) {
                anchor = dateAnchor;
            } else if (typeof dateAnchor === "number") {
                anchor = new Date(dateAnchor); // epoch ms
            } else if (typeof dateAnchor === "string") {
                let d = new Date(dateAnchor);  // ISO or BC string
                if (!isNaN(d)) anchor = d;
            }
        }
        let viewDate = anchor ? scheduler.date.week_start(anchor) : scheduler.getState().date;
        viewDate = applyTimelineStartHour(viewDate);
        scheduler.setCurrentView(viewDate, "timeline");
        //scheduler.updateView("timeline"); // <-- force full refresh

    } catch (e) {
        console.error("RefreshTimeline failed:", e);
    } finally {
        _hideTskLoading();
    }
}

// Called from AL (setup-driven) to override the hour interval shown on the timeline
// scale (default 3h, i.e. "00 03 06 09 12 15 18 21..."). Always keeps ~7 days visible,
// regardless of step, by recomputing the column count from total hours / step. Must be
// called (if at all) BEFORE Init(), since RecreateTimelineView() reads this at build time.
function SetTimelineHourStep(hourStep) {
    var step = parseInt(hourStep, 10);
    timelineHourStep = (step > 0) ? step : 3;
}

// Called from AL (setup-driven) to restrict the timeline to a daily window, e.g.
// 07:00-19:00, instead of the full 24h day. Works together with scheduler.ignore_timeline
// (above) which does the actual compacting. Must be called (if at all) BEFORE Init(),
// same ordering requirement as SetTimelineHourStep. Invalid/out-of-range input is
// ignored and the full-day default (0-24) is kept.
function SetTimelineHourRange(startHour, endHour) {
    var s = parseInt(startHour, 10);
    var e = parseInt(endHour, 10);
    if (isNaN(s) || isNaN(e) || s < 0 || e > 24 || s >= e) return;
    timelineStartHour = s;
    timelineEndHour = e;
}

// Returns a copy of dateObj with the time set to timelineStartHour:00:00. Keeping the
// scale's anchor aligned to timelineStartHour (rather than midnight) is what makes the
// visible window start exactly there every day, provided timelineHourStep evenly divides
// 24 (e.g. 1,2,3,4,6,8,12) — with a non-divisor step the daily start still drifts, since
// that's an inherent property of fixed-interval hour stepping, not something this can fix.
function applyTimelineStartHour(dateObj) {
    var d = new Date(dateObj);
    d.setHours(timelineStartHour, 0, 0, 0);
    return d;
}

// Orders stacked Day Plannings inside a Task row by "Sequence No." (sequence 1 = first row, 2 = next, ...),
// and keeps each sequence on the SAME row across all days of the period. The stock timeline packs events
// greedily by start time, so rows looked random. Events sharing a sequence (e.g. several resources on one
// day) get sub-lanes inside that sequence's block of rows. Applied once, wraps the library's position calc.
function InstallSequenceRowOrdering() {
    if (scheduler._seqRowOrderInstalled) return;
    scheduler._seqRowOrderInstalled = true;
    var orig = scheduler._timeline_calculate_event_positions;
    scheduler._timeline_calculate_event_positions = function (evs) {
        orig.apply(this, arguments);
        if (!evs || !evs.length || this.render == "cell") return;
        var seqOf = function (ev) { var n = Number(ev.sequenceNo); return ev.sequenceNo == null || isNaN(n) ? 1e9 : n; };
        // Order: Skill (alphabetical) first, then Sequence No. inside each skill. Each (skill, sequence) pair
        // is one block of rows, so it keeps the same rows across all days of the period.
        var bySkill = {}, skills = [];
        evs.forEach(function (ev) {
            var sk = String(ev.skill || "");
            if (!bySkill[sk]) { bySkill[sk] = {}; skills.push(sk); }
            var q = seqOf(ev);
            (bySkill[sk][q] = bySkill[sk][q] || []).push(ev);
        });
        skills.sort(function (x, y) { return x.localeCompare(y); });
        var offset = 0, tallest = null;
        skills.forEach(function (sk) {
            Object.keys(bySkill[sk]).map(Number).sort(function (x, y) { return x - y; }).forEach(function (q) {
                var lanes = [];
                bySkill[sk][q].sort(function (x, y) { return x.start_date - y.start_date; }).forEach(function (ev) {
                    var lane = lanes.findIndex(function (end) { return end <= ev.start_date.valueOf(); });
                    if (lane < 0) lane = lanes.length;
                    lanes[lane] = ev.end_date.valueOf();
                    ev._sorder = offset + lane;
                    ev._inner = ev._sorder > 0;
                    if (!tallest || ev._sorder > tallest._sorder) tallest = ev;
                });
                offset += lanes.length;
            });
        });
        evs.forEach(function (ev) { ev._count = offset; });
        evs.forEach(function (ev) { ev._count = offset; });
        if (tallest) scheduler.render_timeline_event.call(this, tallest, false); // refresh row height
    };
}

function RecreateTimelineView(sections) {
    InstallSequenceRowOrdering();
    // Remove existing timeline view if it exists
    if (scheduler.matrix && scheduler.matrix.timeline) {
        if (typeof scheduler.deleteView === "function") {
            scheduler.deleteView("timeline");
        }
        delete scheduler.matrix.timeline;
    }

    // 7 days visible at once, within the configured daily window (full day by default).
    var windowHours = Math.max(1, timelineEndHour - timelineStartHour);
    var columnsPerDay = Math.ceil(windowHours / timelineHourStep);
    var visibleColumns = Math.max(1, columnsPerDay * 7);

    // Recreate timeline view with new sections
    // Weekend / holiday shading (createTimelineView resets these templates, so set them around it)
    var _setDayOffTemplates = function() {
        scheduler.templates.timeline_cell_class = function(evs, date) { return tskDayOffClass(date); };
        scheduler.templates.timeline_scale_class = function(date) { return tskDayOffClass(date); };
        scheduler.templates.timeline_second_scale_class = function(date) { return tskDayOffClass(date); };
    };
    scheduler.createTimelineView({
        name: "timeline",
        x_unit: "hour",
        x_date: "%H",
        x_step: timelineHourStep,
        x_size: visibleColumns,
        x_length: visibleColumns,
        dy: 20,
        event_dy: 20,
        folder_dy: 20,  // Height for parent/folder rows
        section_autoheight: false,
        resize_events: true,
        y_unit: sections,
        y_property: "section_id",
        render: "tree",
        scale_height: 40,
        second_scale: {
            x_unit: "day",
            x_date: "%D %d %M"
        }
    });
    _setDayOffTemplates();

    // Extra indent for the Skill - Sequence No. child rows (section key Job|Task|Skill|Seq)
    scheduler.templates.timeline_scale_label = function (key, label, section) {
        if (String(key).split("|").length >= 4)
            return '<span style="display:inline-block;padding-left:16px;">' + label + '</span>';
        return label;
    };
}

// ═══════════════════════════════════════════════════════════════
// Right-click context menu for Events and Sections
// ═══════════════════════════════════════════════════════════════
function setupContextMenu() {
    // ── Build the menu DOM once ──────────────────────────────────
    var root = document.getElementById('scheduler_here');
    if (!root || root._ctxWired) return;
    root._ctxWired = true;

    var menu = document.createElement('div');
    menu.id = 'dhx-ctx-menu';
    menu.className = 'hidden';
    menu.innerHTML =
        '<div class="dhx-ctx-item" data-action="AddDayPlanning">' +
            '<span class="dhx-ctx-icon">&#10133;</span>Add Day Planning</div>' +
        // Section (task list) menu - same items/order as the Gantt task list's right-click menu
        // (src/dhx/ganttdemo2/wrapper.js _showContextMenu). data-for="section" = left-panel rows only.
        '<div class="dhx-ctx-separator" data-for="section"></div>' +
        '<div class="dhx-ctx-item" data-for="section" data-action="ShowSummary">' +
            '<span class="dhx-ctx-icon">&#x1F4C4;</span>Summary</div>' +
        '<div class="dhx-ctx-item" data-for="section" data-action="ShowJobResources">' +
            '<span class="dhx-ctx-icon">&#x1F465;</span>Show Job Resources</div>' +
        '<div class="dhx-ctx-separator" data-for="section"></div>' +
        '<div class="dhx-ctx-item" data-for="section" data-action="OpenTask">' +
            '<span class="dhx-ctx-icon">&#x1F4CB;</span>Show Task</div>' +
        '<div class="dhx-ctx-item" data-for="section" data-action="ShowDayPlanning">' +
            '<span class="dhx-ctx-icon">&#x1F4C5;</span>Day Planning</div>' +
        '<div class="dhx-ctx-item" data-for="section" data-action="OpenDayPlanningVisual">' +
            '<span class="dhx-ctx-icon">&#x1F4C5;</span>Task Scheduler</div>' +
        '<div class="dhx-ctx-item" data-for="section" data-action="OpenSequences">' +
            '<span class="dhx-ctx-icon"><img src="'+Microsoft.Dynamics.NAV.GetImageResource('images/Sequence.png')+'" style="width:16px;height:16px;vertical-align:middle;pointer-events:none;"></span>Sequences</div>' +
        '<div class="dhx-ctx-separator" data-for="section"></div>' +
        '<div class="dhx-ctx-item" data-for="section" data-action="AddFilter">' +
            '<span class="dhx-ctx-icon"><img src="'+Microsoft.Dynamics.NAV.GetImageResource('images/filter_image.png')+'" style="width:20px;height:20px;vertical-align:middle;"></span>Add Filter</div>' +
        '<div class="dhx-ctx-separator" data-for="section"></div>' +
        '<div class="dhx-ctx-item" data-for="event" data-action="OpenDayPlanningCard">' +
            '<span class="dhx-ctx-icon"><img src="'+Microsoft.Dynamics.NAV.GetImageResource('images/View.png')+'" style="width:16px;height:16px;vertical-align:middle;pointer-events:none;"></span>View</div>' +
        '<div class="dhx-ctx-item" data-for="event" data-action="OpenDayPlanning">' +
            '<span class="dhx-ctx-icon">&#128197;</span>Day Plannings</div>' +
        '<div class="dhx-ctx-item" data-for="event" data-action="OpenCapacity">' +
            '<span class="dhx-ctx-icon">&#128202;</span>Capacity</div>' +
        '<div class="dhx-ctx-separator" data-for="event"></div>' +
        '<div class="dhx-ctx-item" data-for="event" data-action="OpenTask">' +
            '<span class="dhx-ctx-icon">&#128196;</span>Job Task Card</div>' +
        '<div class="dhx-ctx-item" data-for="event" data-action="ShowJobResources">' +
            '<span class="dhx-ctx-icon">&#128100;</span>Job Task Resources</div>' +
        '<div class="dhx-ctx-item" data-for="event" data-action="OpenDayPlanningVisual">' +
            '<span class="dhx-ctx-icon">&#128248;</span>Job Task Scheduler</div>' +
        '<div class="dhx-ctx-separator" data-for="event"></div>' +
        '<div class="dhx-ctx-item" data-for="event" data-action="OpenResSchedulerTimeline">' +
            '<span class="dhx-ctx-icon">&#128101;</span>Resource Scheduler</div>' +
        '<div class="dhx-ctx-separator" data-for="event"></div>' +
        '<div class="dhx-ctx-item" data-for="event" data-action="OpenResourceSchedulerAssigned">' +
            '<span class="dhx-ctx-icon">&#128101;</span>Resource Scheduler (assigned)</div>' +        
        '<div class="dhx-ctx-item" data-for="event" data-action="OpenResourceSchedulerRequested">' +
            '<span class="dhx-ctx-icon">&#128101;</span>Resource Scheduler (Requested)</div>' +
        '<div class="dhx-ctx-item" data-for="event" data-action="OpenAssignedResourceCard">' +
            '<span class="dhx-ctx-icon">&#128100;</span>Resource Card (assigned)</div>' +
        '<div class="dhx-ctx-item" data-for="event" data-action="OpenRequestedResourceCard">' +
            '<span class="dhx-ctx-icon">&#128100;</span>Resource Card (Requested)</div>' +
        '<div class="dhx-ctx-separator" data-for="event"></div>' +
        '<div class="dhx-ctx-item" data-for="event" data-action="OpenSequences">' +
            '<span class="dhx-ctx-icon"><img src="'+Microsoft.Dynamics.NAV.GetImageResource('images/Sequence.png')+'" style="width:16px;height:16px;vertical-align:middle;pointer-events:none;"></span>Sequences</div>' +
        '<div class="dhx-ctx-separator" data-for="event"></div>' +
        '<div class="dhx-ctx-item ctx-cancel" data-action="Cancel">' +
            '<span class="dhx-ctx-icon">&#10005;</span>Cancel</div>';
    document.body.appendChild(menu);

    var _ctxTarget = null; // { type: 'event'|'section', id: string, eventData: object|null }

    function showMenu(x, y, target) {
        _ctxTarget = target;
        // Items/separators are tagged data-for="event"|"section"; untagged (Cancel) always shows.
        // Add Day Planning: left-panel rows only (incl. the "No Data" placeholder row).
        // The Gantt-style task menu needs a real Job/Task, so it is hidden on the placeholder.
        var isNoData = target.type === 'section' && (!target.id || target.id === 'nodata');
        menu.querySelector('[data-action="AddDayPlanning"]').style.display =
            (target.type === 'section') ? '' : 'none';
        Array.prototype.forEach.call(menu.querySelectorAll('[data-for]'), function (el) {
            var f = el.getAttribute('data-for');
            el.style.display = (f === target.type && !isNoData) ? '' : 'none';
        });

        menu.className = '';
        // Keep inside viewport
        // Measure the real (visible) size, cap height to the viewport (scrolls if needed), then clamp.
        menu.style.maxHeight = (window.innerHeight - 8) + 'px';
        menu.style.overflowY = 'auto';
        var menuW = menu.offsetWidth, menuH = menu.offsetHeight;
        var left = Math.max(4, Math.min(x, window.innerWidth  - menuW - 4));
        var top  = Math.max(4, Math.min(y, window.innerHeight - menuH - 4));
        menu.style.left = left + 'px';
        menu.style.top  = top  + 'px';
        document.body.classList.add('dhx-ctx-open');
        hideSchedulerTooltip();
    }

    function hideSchedulerTooltip() {
        try { if (scheduler.dhtmlXTooltip) scheduler.dhtmlXTooltip.hide(); } catch (e) {}
    }
    menu.addEventListener('mouseenter', hideSchedulerTooltip);
    menu.addEventListener('mousemove',  hideSchedulerTooltip);

    function hideMenu() {
        menu.className = 'hidden';
        document.body.classList.remove('dhx-ctx-open');
        _ctxTarget = null;
    }

    // ── Menu item click ─────────────────────────────────────────
    menu.addEventListener('click', function(e) {
        var item = e.target.closest('.dhx-ctx-item');
        if (!item) return;
        var action = item.getAttribute('data-action');
        if (action && action !== 'Cancel' && _ctxTarget) {
            var payload = JSON.stringify({
                action:    action,
                type:      _ctxTarget.type,
                id:        _ctxTarget.id,
                eventData: _ctxTarget.eventData || null
            });
            if (_ctxTarget.type === 'event') {
                Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('OnEventContextMenu',
                    [_ctxTarget.id, action, payload]);
            } else {
                Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('OnSectionContextMenu',
                    [_ctxTarget.id, action, payload]);
            }
        }
        hideMenu();
        e.stopPropagation();
    });

    // ── Dismiss on outside click or scroll ──────────────────────
    document.addEventListener('click',     function(e) { if (!menu.contains(e.target)) hideMenu(); });
    document.addEventListener('scroll',    hideMenu, true);
    // Same mechanism as barchart_weekly/daily: close as soon as the cursor moves outside the menu (2px slack)
    document.addEventListener('mousemove', function(e) {
        if (menu.className === 'hidden') return;
        var r = menu.getBoundingClientRect();
        if (e.clientX < r.left - 2 || e.clientX > r.right + 2 || e.clientY < r.top - 2 || e.clientY > r.bottom + 2) hideMenu();
    });
    document.addEventListener('keydown',   function(e) { if (e.key === 'Escape') hideMenu(); });

    // ── Wire contextmenu on the scheduler container ─────────────
    root.addEventListener('contextmenu', function(e) {
            e.preventDefault();
            e.stopPropagation();

            // ── Check: clicked on an event? ──────────────────────
            var eventEl = e.target.closest('[event_id]') ||
                          e.target.closest('.dhx_cal_event_line') ||
                          e.target.closest('.dhx_cal_event');
            if (eventEl) {
                var evId = eventEl.getAttribute('event_id') || eventEl.getAttribute('data-event-id') || '';
                var ev   = (evId && scheduler.getEvent) ? scheduler.getEvent(evId) : null;
                var evData = ev ? {
                    id:         ev.id,
                    text:       ev.text,
                    section_id: ev.section_id,
                    start_date: ev.start_date ? ev.start_date.toISOString() : '',
                    end_date:   ev.end_date   ? ev.end_date.toISOString()   : ''
                } : null;
                showMenu(e.clientX, e.clientY, { type: 'event', id: evId || '', eventData: evData });
                return;
            }

            // ── Check: clicked on a section label row? ───────────
            var sectionRow = e.target.closest('.dhx_timeline_label_row') ||
                             e.target.closest('[data-row-id]');
            if (sectionRow) {
                var sectionId = sectionRow.getAttribute('data-row-id') || '';
                showMenu(e.clientX, e.clientY, { type: 'section', id: sectionId, eventData: null });
                return;
            }

            // Clicked elsewhere — dismiss any open menu
            hideMenu();
        });
}

// ═══════════════════════════════════════════════════════════════
// Hover tooltip on left-panel (task list) rows - same "Job and Task" + Period content as the
// Gantt task list (src/dhx/ganttdemo2/wrapper.js gantt.templates.tooltip_text). Data is fetched
// lazily from AL on first hover of a row (OnSectionTooltipRequest -> SetSectionTooltip) and cached
// briefly. Reuses the .dhtmlXTooltip.tooltip shell, so it also hides while the right-click menu is open.
// ═══════════════════════════════════════════════════════════════
var _secTip = { cache: {}, current: '', timer: null, el: null };
var SEC_TIP_TTL_MS = 30000;

function _secTipRow(target) {
    if (!target || !target.closest) return '';
    // Only the left label column: the label cell, or the label row element itself
    var inLabel = target.closest('.dhx_matrix_scell') || target.closest('.dhx_timeline_label_row');
    if (!inLabel) return '';
    // Same attribute the section double-click / context menu read; search up and down from the hit
    var row = target.closest('[data-row-id]') || inLabel.querySelector('[data-row-id]');
    var id = row ? (row.getAttribute('data-row-id') || '') : '';
    return (id && id !== 'nodata') ? id : '';
}

function _secTipHide() {
    clearTimeout(_secTip.timer);
    _secTip.current = '';
    if (_secTip.el) _secTip.el.style.display = 'none';
}

function _secTipPosition(e) {
    var el = _secTip.el;
    if (!el || el.style.display === 'none') return;
    var left = e.clientX + 14, top = e.clientY + 14;
    if (left + el.offsetWidth > window.innerWidth) left = e.clientX - el.offsetWidth - 14;
    if (top + el.offsetHeight > window.innerHeight) top = e.clientY - el.offsetHeight - 14;
    el.style.left = Math.max(4, left) + 'px';
    el.style.top = Math.max(4, top) + 'px';
}

function _secTipHtml(d) {
    var dash = function (v) {
        return String(v || '-').replace(/[&<>"']/g, function (c) {
            return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c];
        });
    };
    var html =
        '<div class="standard-tooltip-context">' +
            '<div class="standard-tooltip-context-title">Job and Task</div>' +
            '<table class="standard-tooltip-table standard-tooltip-context-table"><tbody>' +
                '<tr><td>' + dash(d.jobNo) + '</td><td>' + dash(d.jobDesc) + '</td></tr>' +
                (d.taskNo ? '<tr><td>' + dash(d.taskNo) + '</td><td>' + dash(d.taskDesc) + '</td></tr>' : '') +
            '</tbody></table>' +
        '</div>';
    if (!d.taskNo) return html;

    var num = function (v) { return (v === undefined || v === null) ? '-' : String(Math.round(v * 100) / 100); };
    var kv = function (label, value) { return '<tr><th>' + label + '</th><td>' + dash(value) + '</td></tr>'; };

    // "Sequence" block: counts for a Job Task row, Skill/Sequence No./counts for a Sequence row
    var rows = d.kind === 'sequence'
        ? kv('Skill', d.skill) + kv('Sequence No.', d.seqNo) + kv('Number of Day Planning', num(d.nDayPlanning)) + kv('Number of Resource', num(d.nResource))
        : kv('Number of Day Planning', num(d.nDayPlanning)) + kv('Number of Sequence', num(d.nSequence)) +
          kv('Number of Skill', num(d.nSkill)) + kv('Number of Resource', num(d.nResource));
    html +=
        '<div class="standard-tooltip-context"><div class="standard-tooltip-context-title">Sequence</div>' +
        '<table class="standard-tooltip-table standard-tooltip-context-table"><tbody>' + rows + '</tbody></table></div>';

    // A Sequence row is always a single skill (already shown in the Sequence block) - no per-skill rows
    var skillRows = (d.kind === 'sequence' ? [] : (d.skills || [])).map(function (s) {
        return '<tr><th>' + dash(s.name) + '</th><td>' + num(s.requested) + '</td><td>' + num(s.assigned) + '</td></tr>';
    }).join('');

    // Period + Requested/Assigned share ONE table so Start/Requested and End/Assigned line up in the same columns
    html +=
        '<table class="standard-tooltip-table standard-tooltip-context-table" style="table-layout:fixed;">' +
            '<colgroup><col style="width:40%"><col style="width:30%"><col style="width:30%"></colgroup>' +
            '<thead><tr><th></th><th>Start</th><th>End</th></tr></thead>' +
            '<tbody><tr><th>Period</th><td>' + dash(d.start) + '</td><td>' + dash(d.end) + '</td></tr></tbody>' +
            '<thead><tr><th></th><th>Requested</th><th>Assigned</th></tr></thead>' +
            '<tbody><tr><th>Hours</th><td>' + num(d.hoursRequested) + '</td><td>' + num(d.hoursAssigned) + '</td></tr>' +
            skillRows + '</tbody>' +
        '</table>';
    return html;
}

function _secTipShow(id, e) {
    var entry = _secTip.cache[id];
    if (!entry || !entry.data) return;
    _secTip.el.innerHTML = _secTipHtml(entry.data);
    _secTip.el.style.display = 'block';
    _secTipPosition(e || _secTip.lastMove || { clientX: 0, clientY: 0 });
}

// Called by AL (SetSectionTooltip) with the row's tooltip data.
function SetSectionTooltip(sectionId, tooltipJson) {
    var data = null;
    try { data = tooltipJson ? JSON.parse(tooltipJson) : null; } catch (e) { }
    _secTip.cache[sectionId] = { data: data, at: Date.now() };
    if (_secTip.current === sectionId) _secTipShow(sectionId);
}
window.SetSectionTooltip = SetSectionTooltip;

function setupSectionTooltip() {
    var root = document.getElementById('scheduler_here');
    if (!root || root._secTipWired) return;
    root._secTipWired = true;

    var el = document.createElement('div');
    el.className = 'dhtmlXTooltip tooltip';
    el.style.cssText = 'display:none;position:fixed;z-index:99998;pointer-events:none;';
    document.body.appendChild(el);
    _secTip.el = el;

    root.addEventListener('mousemove', function (e) {
        _secTip.lastMove = e;
        var id = _secTipRow(e.target);
        if (!id) { _secTipHide(); return; }
        if (id === _secTip.current) { _secTipPosition(e); return; }

        _secTipHide();
        _secTip.current = id;
        _secTip.timer = setTimeout(function () {
            var entry = _secTip.cache[id];
            if (entry && Date.now() - entry.at < SEC_TIP_TTL_MS) _secTipShow(id);
            else Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('OnSectionTooltipRequest', [id]);
        }, 250);
    }, true);
    root.addEventListener('mouseleave', _secTipHide);
    root.addEventListener('contextmenu', _secTipHide, true);
    root.addEventListener('wheel', _secTipHide, { passive: true });
}

// ═══════════════════════════════════════════════════════════════
// Job/Job Task filter toolbar (top-left of the timeline grid)
// ═══════════════════════════════════════════════════════════════
// Default: only the (▽) filter button is shown -> click opens the BC filter popup
// (Job No. / Job Task No.). Once AL applies a filter (dialog closed with OK, not
// Cancel), a (✕) reset button appears next to it and hovering the filter button
// shows what's applied. Clicking (✕) clears the filter back to the default state.
function setupFilterToolbar() {
    var root = document.getElementById('scheduler_here');
    if (!root || root._filterToolbarWired) return;
    root._filterToolbarWired = true;

    var toolbar = document.createElement('div');
    toolbar.id = 'tsk-filter-toolbar';
    root.appendChild(toolbar);

    _updateTaskFilterToolbar();
}

// ═══════════════════════════════════════════════════════════════
// Collapse/Expand All (folder rows of the tree timeline)
// ═══════════════════════════════════════════════════════════════
function setupCollapseAllToggle() {
    var root = document.getElementById('scheduler_here');
    if (!root || root._collapseAllWired) return;
    root._collapseAllWired = true;

    var btn = document.createElement('button');
    btn.id = 'tsk-collapseall-icon';
    btn.type = 'button';
    _renderCollapseAllIcon(btn);
    btn.addEventListener('click', function (e) {
        e.stopPropagation();
        ToggleCollapseExpandAllSections();
    });

    root.appendChild(btn);
}

function _renderCollapseAllIcon(btn) {
    var collapsed = _allSectionsCollapsed;
    btn.title = collapsed ? 'Expand All' : 'Collapse All';
    btn.innerHTML = collapsed
        ? '<svg viewBox="0 0 24 24" width="13" height="13" fill="none" stroke="#fff" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"><path d="M15 3h6v6M9 21H3v-6M21 3l-7 7M3 21l7-7"/></svg>'
        : '<svg viewBox="0 0 24 24" width="13" height="13" fill="none" stroke="#fff" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"><path d="M4 14h6v6M20 10h-6V4M14 10l7-7M10 14l-7 7"/></svg>';
}

// Sets open/closed on every folder node of the tree timeline (recursively,
// via the y_unit_original tree the treetimeline plugin keeps internally) and
// forces a redraw. Same idea as gantt.eachTask(...)+gantt.render() in
// src/dhx/ganttdemo2/wrapper.js's ToggleCollapseExpandAll, adapted to the
// dhtmlx Scheduler's tree API (_getArrayToDisplay flattens y_unit_original
// into the visible y_unit; onOptionsLoad is what the library itself fires
// after a folder toggle to trigger the matching re-render).
function ToggleCollapseExpandAllSections() {
    if (typeof scheduler === "undefined" || !scheduler.matrix || !scheduler.matrix.timeline ||
        !scheduler.matrix.timeline.y_unit_original) {
        return;
    }

    _allSectionsCollapsed = !_allSectionsCollapsed;
    var open = !_allSectionsCollapsed;

    (function setOpen(nodes) {
        for (var i = 0; i < nodes.length; i++) {
            if (nodes[i].children) {
                nodes[i].open = open;
                setOpen(nodes[i].children);
            }
        }
    })(scheduler.matrix.timeline.y_unit_original);

    scheduler.matrix.timeline.y_unit = scheduler._getArrayToDisplay(scheduler.matrix.timeline.y_unit_original);
    scheduler.callEvent("onOptionsLoad", []);

    var btn = document.getElementById('tsk-collapseall-icon');
    if (btn) _renderCollapseAllIcon(btn);
}

// Part B pagination: appends a background-loaded remainder (Jobs that didn't fit on the first
// synchronous ~50-row page) into the already-rendered timeline IN PLACE - modeled directly on
// ToggleCollapseExpandAllSections above (same y_unit_original mutation + _getArrayToDisplay +
// onOptionsLoad("onOptionsLoad") sequence, proven to redraw the tree without a full deleteView/
// scheduler.init reset). sectionsJson is the same {"data":[{key,label,open,children},...]} shape
// Init/RefreshTimeline already use (one entry per Job); eventsJson is the same plain JSON array of
// event objects LoadData/RefreshTimeline already use. Deliberately does NOT go through
// RecreateTimelineView/Init/RefreshTimeline - those are full-reset paths this pagination feature
// exists to avoid. scheduler.parse() is additive by design, so no clearAll() is needed for the
// event half either.
function AppendSections(sectionsJson, eventsJson) {
    try {
        if (typeof scheduler === "undefined" || !scheduler.matrix || !scheduler.matrix.timeline ||
            !scheduler.matrix.timeline.y_unit_original) {
            return;
        }

        var parsedSections = ParseJSonTxt(sectionsJson);
        var newJobNodes = (parsedSections && Array.isArray(parsedSections.data)) ? parsedSections.data : [];
        if (!Array.isArray(newJobNodes)) newJobNodes = [];

        if (newJobNodes.length > 0) {
            // Drop the "No Data" placeholder node (injected by Init/RefreshTimeline whenever the
            // first page came back with zero sections) before appending the real Jobs.
            var existing = scheduler.matrix.timeline.y_unit_original.filter(function (n) {
                return n.key !== "nodata";
            });
            scheduler.matrix.timeline.y_unit_original = existing.concat(newJobNodes);
            scheduler.matrix.timeline.y_unit = scheduler._getArrayToDisplay(scheduler.matrix.timeline.y_unit_original);
            scheduler.callEvent("onOptionsLoad", []);
        }

        var parsedEvents = ParseJSonTxt(eventsJson);
        var newEvents = [];
        if (parsedEvents) {
            if (Array.isArray(parsedEvents.data)) {
                newEvents = parsedEvents.data;
            } else if (Array.isArray(parsedEvents)) {
                newEvents = parsedEvents;
            }
        }
        if (!Array.isArray(newEvents)) newEvents = [];
        if (newEvents.length > 0) {
            scheduler.parse(newEvents);
        }
    } catch (e) {
        console.error("AppendSections failed:", e);
    }
}
window.AppendSections = AppendSections;

function _positionTskFilterTooltip(e) {
    var popup = document.getElementById('tsk-filter-tooltip-popup');
    if (!popup) return;
    var left = e.clientX + 12;
    var top = e.clientY + 12;
    // Keep inside viewport
    var popupW = popup.offsetWidth || 200;
    var popupH = popup.offsetHeight || 60;
    if (left + popupW > window.innerWidth) left = e.clientX - popupW - 12;
    if (top + popupH > window.innerHeight) top = e.clientY - popupH - 12;
    popup.style.left = left + 'px';
    popup.style.top = top + 'px';
}

function _updateTaskFilterToolbar() {
    var toolbar = document.getElementById('tsk-filter-toolbar');
    if (!toolbar) return;
    toolbar.innerHTML = '';

    // Ensure fixed tooltip popup exists in body (never clipped by overflow:hidden)
    var popup = document.getElementById('tsk-filter-tooltip-popup');
    if (!popup) {
        popup = document.createElement('div');
        popup.id = 'tsk-filter-tooltip-popup';
        document.body.appendChild(popup);
    }

    var fi = _taskFilterInfo;

    // Build tooltip content without innerHTML string-building (user-controlled values)
    popup.innerHTML = '';
    var titleEl = document.createElement('b');
    titleEl.textContent = fi ? 'Filter applied:' : 'Click to filter by Job / Job Task / Skill';
    popup.appendChild(titleEl);
    if (fi) {
        if (fi.job) {
            popup.appendChild(document.createElement('br'));
            popup.appendChild(document.createTextNode('Job = ' + fi.job));
        }
        if (fi.task) {
            popup.appendChild(document.createElement('br'));
            popup.appendChild(document.createTextNode('Task = ' + fi.task));
        }
        if (fi.skill) {
            popup.appendChild(document.createElement('br'));
            popup.appendChild(document.createTextNode('Skill = ' + fi.skill));
        }
        if (fi.periodFrom || fi.periodTo) {
            popup.appendChild(document.createElement('br'));
            popup.appendChild(document.createTextNode('Period: ' + (fi.periodFrom || '') + ' to ' + (fi.periodTo || '')));
        }
    }

    // (funnel) Filter button — always visible; opens the BC filter popup.
    // Inline SVG (self-contained, no network fetch — a BC control add-in can't rely on
    // internet access at runtime) instead of an external icon asset.
    var filterBtn = document.createElement('button');
    filterBtn.className = 'tsk-filter-icon';
    filterBtn.innerHTML =
        '<img src="' + Microsoft.Dynamics.NAV.GetImageResource('images/filter_image.png') + '" style="width:20px;height:20px;vertical-align:middle;pointer-events:none;">';
    filterBtn.style.cssText = 'background:transparent;border:none;border-radius:0;padding:0;line-height:0;cursor:pointer;vertical-align:middle;display:inline-block;opacity:' + (fi ? '1' : '0.6') + ';';

    filterBtn.addEventListener('mouseenter', function (e) {
        popup.style.display = 'block';
        _positionTskFilterTooltip(e);
    });
    filterBtn.addEventListener('mousemove', function (e) {
        _positionTskFilterTooltip(e);
    });
    filterBtn.addEventListener('mouseleave', function () {
        popup.style.display = 'none';
    });
    filterBtn.addEventListener('click', function (e) {
        e.stopPropagation();
        popup.style.display = 'none';
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('OnFilterIconClick', []);
    });

    toolbar.appendChild(filterBtn);

    // (✕) Reset button — only shown once a filter is applied
    if (fi) {
        var resetBtn = document.createElement('button');
        resetBtn.className = 'tsk-filter-reset';
        resetBtn.title = 'Click to Reset Filter';
        resetBtn.innerHTML = '<img src="' + Microsoft.Dynamics.NAV.GetImageResource('images/Remove_Filter_image.png') + '" style="width:20px;height:20px;vertical-align:middle;pointer-events:none;">';
        resetBtn.style.cssText = 'background:transparent;border:none;border-radius:0;padding:0;line-height:0;cursor:pointer;vertical-align:middle;display:inline-block;';

        resetBtn.addEventListener('click', function (e) {
            e.stopPropagation();
            popup.style.display = 'none';
            Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('OnClearTaskFilter', []);
        });

        toolbar.appendChild(resetBtn);
    }
}

// Called by AL after a filter is applied (dialog closed with OK) or after any
// schedule refresh, to keep the toolbar/tooltip in sync. jobNo/taskNo/skill all blank
// means "not filtered" — same convention as SetResourcePanelFilterInfo in
// src/dhx/ganttdemo2/wrapper.js.
function SetTaskFilterInfo(jobNo, taskNo, periodFrom, periodTo, skill) {
    if (!jobNo && !taskNo && !skill) {
        _taskFilterInfo = null;
    } else {
        _taskFilterInfo = {
            job: jobNo || '',
            task: taskNo || '',
            periodFrom: periodFrom || '',
            periodTo: periodTo || '',
            skill: skill || ''
        };
    }
    _updateTaskFilterToolbar();
}

// Called by AL to explicitly clear the filter display (parity with ClearResourceFilter
// in the Gantt wrapper) — not required by the click-to-reset flow above (which goes
// through OnClearTaskFilter -> AL -> SetTaskFilterInfo with blanks) but kept for AL
// call sites that want to reset the icon without a round trip through RefreshSchedule.
function ClearTaskFilterInfo() {
    _taskFilterInfo = null;
    _updateTaskFilterToolbar();
}

function get_events_not_match_with_section() {
    var invalidEvents = [];
    var sectionsMap = {};
    if (scheduler.matrix && scheduler.matrix.timeline && Array.isArray(scheduler.matrix.timeline.y_unit)) {
        scheduler.matrix.timeline.y_unit.forEach(function(section) {
            sectionsMap[section.key] = true;
        });
    }
    if (scheduler.getEvents) {
        var allEvents = scheduler.getEvents();
        allEvents.forEach(function(event) {
            if (!sectionsMap[event.section_id]) {
                invalidEvents.push(event);
            }
        });
    }
    Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('OnEventsNotMatch', [JSON.stringify(invalidEvents)]);
}

function getAllEvents() {
    var allEvents = [];
    if (scheduler.getEvents) {
        allEvents = scheduler.getEvents();
    }
    Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('OnGetAllEvents', [JSON.stringify(allEvents)]);
}

function getAllSections() {
    var allSections = [];
    if (scheduler.matrix && scheduler.matrix.timeline && Array.isArray(scheduler.matrix.timeline.y_unit)) {
        allSections = scheduler.matrix.timeline.y_unit;
    }
    Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('OnGetAllSections', [JSON.stringify(allSections)]);
}

