// ============================================================
// State
// ============================================================
var scheduler_here;          // DOM element reference (readiness flag)
var allResources  = [];      // [ { id, name, group } ]
var allEvents     = [];      // [ { id, resource_id, classname, start_date, end_date, text, type } ]
var allCapacity   = [];      // [ { resource_id, start_date, end_date } ]
var checkedResources = {};   // { resourceId: true|false }
var showDayPlanning      = true;    // controlled by BC toggle
var showCapacity     = true;    // controlled by BC toggle
var _initInProgress  = true;    // suppresses onViewChange during Init()
var _allGroupsCollapsed = false; // toggled by the collapse/expand-all icon in the resource panel header

// Resource filter toolbar state (top-left of the scheduler grid). null -> unfiltered;
// the filter button is still shown so the user can open the filter dialog, it just has
// no reset (✕) button and no filter details to show on hover. Mirrors the pattern used
// in src/dhx/projectschedule/wrapper.js (Job/Job Task filter), adapted to a single
// Resource No. This is distinct from the left-hand resource checkbox panel (BuildResourcePanel),
// which only toggles visibility of already-loaded resources client-side — this filter
// re-queries BC for a specific resource via SetResourceFilter.
var _resFilterInfo = null; // { resNo, resName, periodFrom, periodTo, skillFilter }

// ============================================================
// BOOT – called by startupScript.js
// ============================================================
window.BOOT = function() {
    try {
        // ---- Inject context-menu CSS ----
        (function() {
            var s = document.createElement('style');
            s.textContent =
                '#dhx-ctx-menu{position:fixed;z-index:99999;background:#fff;border:1px solid #c8c8c8;' +
                'border-radius:4px;box-shadow:0 4px 12px rgba(0,0,0,.18);padding:4px 0;min-width:190px;' +
                'font-family:"Segoe UI",sans-serif;font-size:13px;user-select:none;}' +
                '#dhx-ctx-menu.hidden{display:none;}' +
                '.dhx-ctx-item{display:flex;align-items:center;gap:8px;padding:7px 14px;cursor:pointer;color:#333;white-space:nowrap;}' +
                '.dhx-ctx-item:hover{background:#f0f4ff;color:#1a56db;}' +
                '.dhx-ctx-item.ctx-cancel{color:#c00;}' +
                '.dhx-ctx-item.ctx-cancel:hover{background:#fff0f0;}' +
                '.dhx-ctx-separator{height:1px;background:#e0e0e0;margin:4px 0;}' +
                '.dhx-ctx-icon{width:16px;height:16px;display:inline-flex;align-items:center;justify-content:center;flex-shrink:0;}' +
                /* Filter toolbar lives in the resource panel's "Resources" header (not
                   overlaid on #scheduler_here, which already has a visible nav line of its
                   own — prev/next/today/tabs — occupying the top-left corner there). */
                '.rp-header{display:flex;align-items:center;justify-content:space-between;gap:6px;}' +
                '#res-filter-toolbar{display:flex;align-items:center;gap:4px;}' +
                /* Background/font colour sourced from codeunit 50609's GetTooltipBackgroundColor/
                   GetTooltipFontColor, same channel/vars as .dhtmlXTooltip.tooltip in style.css. */
                '#res-filter-tooltip-popup{display:none;position:fixed;background:var(--tooltip-bg-color, #ffffff);color:var(--tooltip-font-color, #23272A);border:1px solid #4a6fa5;' +
                'border-radius:5px;padding:8px 12px;font-size:12px;font-weight:normal;white-space:nowrap;z-index:999999;' +
                'box-shadow:0 3px 10px rgba(0,0,0,.25);min-width:180px;pointer-events:none;}';
            document.head.appendChild(s);
        })();

        // ---- Outer layout: flex row ----
        var addin = document.getElementById("controlAddIn");
        addin.style.cssText = "width:100%;height:100%;margin:0;padding:0;display:flex;flex-direction:row;overflow:hidden;";

        // Left: resource selection panel
        var leftPanel = document.createElement("div");
        leftPanel.id = "resource-panel";
        addin.appendChild(leftPanel);

        // Centre: scheduler panel
        var rightPanel = document.createElement("div");
        rightPanel.id = "scheduler-panel";
        addin.appendChild(rightPanel);

        // ---- Scheduler container (DHTMLX requires these inner divs) ----
        var sched = document.createElement("div");
        sched.id = "scheduler_here";
        sched.className = "dhx_cal_container";
        sched.style.cssText = "width:100%;height:100%;";
        sched.innerHTML =
            '<div class="dhx_cal_navline">' +
                '<div class="dhx_cal_prev_button"></div>' +
                '<div class="dhx_cal_next_button"></div>' +
                '<div class="dhx_cal_today_button"></div>' +
                '<div class="dhx_cal_date"></div>' +
                '<div class="dhx_cal_tab" data-tab="day"></div>' +
                '<div class="dhx_cal_tab" data-tab="week"></div>' +
                '<div class="dhx_cal_tab" data-tab="month"></div>' +
            '</div>' +
            '<div class="dhx_cal_header"></div>' +
            '<div class="dhx_cal_data"></div>';
        rightPanel.appendChild(sched);
        scheduler_here = sched;

        // ---- Check library ----
        if (typeof scheduler === "undefined") {
            console.error("DHX scheduler library (dhtmlxscheduler.js) not found. Please include it in ControlAddIn Scripts.");
            return;
        }

        // ---- Plugins ----
        scheduler.plugins({ tooltip: true, limit: true });

        scheduler.config.cascade_event_display = true;
        scheduler.config.start_on_monday       = true;
        scheduler.config.dblclick_create       = false; // no new event on empty-area dblclick
        scheduler.config.details_on_dblclick   = false; // prevent lightbox on dblclick
        scheduler.config.icons_select          = [];   // remove details/edit/delete icons on event click

        // Single click → suppress expansion / lightbox / selection highlight
        scheduler.attachEvent("onClick", function(id, e) {
            return false;
        });

        // Double-click on an event → fire BC trigger
        // Synthetic capacity-only events (id starts with "cap_") are skipped.
        scheduler.attachEvent("onDblClick", function(id, e) {
            if (String(id).indexOf("cap_") === 0) return false;
            var ev = scheduler.getEvent(id);
            if (!ev) return false;
            var resourceId = (ev.resource_id) ? String(ev.resource_id) : "";
            Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OnEventDoubleClick", [String(id), resourceId]);
            return false; // prevent lightbox from opening
        });

        scheduler.templates.event_class = function(start, end, ev) {
            var cls = ev.classname || "";
            // Day Planning bars: per-skill colours (ev.color/textColor/borderColor, resolved in AL from
            // the Skill Code setup) are applied via the "rs-skill-<token>" rule block that
            // ApplyEventSkillColors injects - same technique as resourceschedule_with_capacity.
            if (ev.assigned && ev.color) cls += " rs-assigned";
            else if (ev.skill && ev.color) cls += " rs-skill-" + safeCssToken(ev.skill);
            return cls;
        };

        // Standard single-Day-Planning-line hover tooltip (2026-09-11, standard-tooltip
        // unification - see this add-in's project memory) - structure/CSS class names ported from
        // the reference implementation, src/dhx/request_assignment/wrapper.js's
        // requestTooltipHtml/assignmentTooltipHtml. Only DayPlanning-type events (ev.id NOT
        // starting with "cap_") get the full standard structure - the synthetic "cap_"
        // availability/capacity events are a resource-level capacity-slot concept (out of this
        // feature's scope, see the task's own exclusion list) and keep a short, separate
        // Capacity/Start/End table.
/// <summary>Single-line tooltip number cell: em-dash when the value is missing, otherwise rounded to 2 decimals + unit.</summary>
        function ttNum(v, unit) {
            if (v === undefined || v === null || v === "") return "\u2014";
            return (Math.round(Number(v) * 100) / 100) + unit;
        }
        
        scheduler.templates.tooltip_text = function(start, end, ev) {
            var resId   = String(ev.resource_id || "");
            var resName = resId;
            for (var ri = 0; ri < allResources.length; ri++) {
                if (String(allResources[ri].id) === resId) { resName = allResources[ri].name; break; }
            }

            var evDate  = (start instanceof Date) ? start : ToDate(start);
            var isAvailable = String(ev.id).indexOf("cap_") === 0;

            function fmt(dt) {
                var d = (dt instanceof Date) ? dt : ToDate(dt);
                if (!d) return "—";
                return ("0" + d.getHours()).slice(-2) + ":" + ("0" + d.getMinutes()).slice(-2);
            }

            if (isAvailable) {
                var cap = null;
                if (evDate) {
                    for (var ci = 0; ci < allCapacity.length; ci++) {
                        var c = allCapacity[ci];
                        if (String(c.resource_id) !== resId) continue;
                        var cs = ToDate(c.start_date);
                        if (cs && cs.toDateString() === evDate.toDateString()) { cap = c; break; }
                    }
                }
                var months = ["January","February","March","April","May","June",
                              "July","August","September","October","November","December"];
                var dateStr = evDate ? (evDate.getDate() + " " + months[evDate.getMonth()] + " " + evDate.getFullYear()) : "";
                var html = '<div class="dhx-tt">';
                html += '<div class="dhx-tt-res">' + escapeHtml(resName) + '</div>';
                html += '<div class="dhx-tt-date">' + escapeHtml(dateStr) + '</div>';
                html += '<div class="dhx-tt-table">';
                html += '<div class="dhx-tt-th"></div><div class="dhx-tt-th">Capacity</div>';
                html += '<div class="dhx-tt-label">Start</div><div class="dhx-tt-val">' + (cap ? fmt(cap.start_date) : '—') + '</div>';
                html += '<div class="dhx-tt-label">End</div><div class="dhx-tt-val">' + (cap ? fmt(cap.end_date) : '—') + '</div>';
                html += '</div></div>';
                return html;
            }

            function minutesOfDay(dt) {
                var d = (dt instanceof Date) ? dt : ToDate(dt);
                return d ? (d.getHours() * 60 + d.getMinutes()) : null;
            }

            var reqTime = (ev.req_start ? fmt(ev.req_start) : '—') + '–' + (ev.req_end ? fmt(ev.req_end) : '—');
            var assignedTime = fmt(ev.start_date) + '–' + fmt(ev.end_date);
            var timeDiffers = (ev.req_start && ev.req_end) &&
                (minutesOfDay(ev.req_start) !== minutesOfDay(ev.start_date) ||
                    minutesOfDay(ev.req_end) !== minutesOfDay(ev.end_date));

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
                    '<div class="standard-tooltip-detail">' + escapeHtml(evDate ? evDate.toLocaleDateString(undefined, { weekday: "long" }) : "—") + ' (wk ' + isoWeekNumber(evDate) + ')</div>' +
                    '<div class="standard-tooltip-detail">' + escapeHtml(evDate ? evDate.toLocaleDateString(undefined, { month: "short", day: "2-digit", year: "numeric" }) : "—") + '</div>' +
                    '<div class="standard-tooltip-detail">Status: ' + escapeHtml(ev.plan_status || "—") + '</div>' +
                '</div>' +
                '<table class="standard-tooltip-table"><thead><tr><th></th><th>Request</th><th>Assigned</th></tr></thead><tbody>' +
                    '<tr><th>Time</th><td>' + escapeHtml(reqTime) + '</td><td class="' + (timeDiffers ? "standard-tooltip-different" : "") + '">' + escapeHtml(assignedTime) + '</td></tr>' +
                    '<tr><th>Hours</th><td>' + escapeHtml(ttNum(ev.requested_hours, " h")) + '</td><td>' + escapeHtml(ttNum(ev.assigned_hours, " h")) + '</td></tr>' +
                    '<tr><th>Idle</th><td>' + escapeHtml(ttNum(ev.non_working_minutes_requested, " min")) + '</td><td>' + escapeHtml(ttNum(ev.non_working_minutes_assigned, " min")) + '</td></tr>' +
                    '<tr><th>Resource</th><td>' + escapeHtml(ev.requestedResource || "—") + '</td><td>' + escapeHtml(ev.assignedResource || "—") + '</td></tr>' +
                '</tbody></table>'
            );
        };

        // Progress overlay: dark background = capacity, white segments = each task,
        // red-orange segment = overtime portion beyond capacity end
        scheduler.templates.event_text = function(start, end, ev) {
            if (ev._segments && ev._segments.length > 0) {
                var html = '<div class="ev-progress-wrap">';
                ev._segments.forEach(function(seg) {
                    if (parseFloat(seg.fillPct) > 0) {
                        html += '<div class="ev-task-fill" style="top:' + seg.offsetPct + '%;height:' + seg.fillPct + '%"></div>';
                    }
                });
                if (ev._overflow_pct && parseFloat(ev._overflow_pct) > 0) {
                    html += '<div class="ev-overtime-fill" style="top:' + ev._cap_end_pct + '%;height:' + ev._overflow_pct + '%"></div>';
                }
                html += '<span class="ev-label">' + (ev._task_text || '') + '</span>';
                html += '</div>';
                return html;
            }
            return ev.text || '';
        };

        // ---- Load dummy data ----
        allResources = [];
        allEvents    = [];
        allCapacity  = [];
        allResources.forEach(function(r) { checkedResources[r.id] = true; });

        // ---- Build resource selection panel ----
        BuildResourcePanel(leftPanel);

        // ---- Fire OnDateRangeChanged when user navigates (Today/Prev/Next/Day/Week/Month) ----
        scheduler.attachEvent("onViewChange", function(new_mode, new_date) {
            if (_initInProgress) return;
            var state    = scheduler.getState();
            var startStr = FmtDateStr(state.min_date);
            var endDate  = new Date(state.max_date.getTime() - 86400000); // max_date is exclusive
            var endStr   = FmtDateStr(endDate);
            Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OnDateRangeChanged", [startStr, endStr]);
        });

        // ---- Init scheduler – week view, week of 2026-03-09 ----
        scheduler.init("scheduler_here", new Date(2026, 2, 9), "week");

        // ---- Wire right-click context menu ----
        setupContextMenu();

        // ---- Show all events ----
        RefreshSchedulerEvents();

        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("ControlReady", []);

    } catch (e) {
        console.warn("BOOT warning:", e);
    }
};

// ============================================================
// Build the left resource-selection panel
// ============================================================
function BuildResourcePanel(container) {
    container.innerHTML = "";

    // Header
    var hdr = document.createElement("div");
    hdr.className = "rp-header";

    var hdrLeft = document.createElement("span");
    hdrLeft.className = "rp-header-left";

    var collapseIcon = document.createElement("span");
    collapseIcon.className = "rp-collapseall-icon" + (_allGroupsCollapsed ? " is-collapsed" : "");
    collapseIcon.title = _allGroupsCollapsed ? "Expand All" : "Collapse All";
    collapseIcon.innerHTML =
        '<svg class="rca-svg rca-collapse" viewBox="0 0 24 24" width="15" height="15" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="M4 14h6v6M20 10h-6V4M14 10l7-7M10 14l-7 7"/></svg>' +
        '<svg class="rca-svg rca-expand" viewBox="0 0 24 24" width="15" height="15" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="M15 3h6v6M9 21H3v-6M21 3l-7 7M3 21l7-7"/></svg>';
    collapseIcon.addEventListener("click", function() {
        ToggleCollapseExpandAllResources();
    });
    hdrLeft.appendChild(collapseIcon);

    var hdrLabel = document.createElement("span");
    hdrLabel.textContent = "Resources";
    hdrLeft.appendChild(hdrLabel);

    hdr.appendChild(hdrLeft);
    var filterToolbar = document.createElement("div");
    filterToolbar.id = "res-filter-toolbar";
    hdr.appendChild(filterToolbar);
    container.appendChild(hdr);

    // Rebuilt every time (container.innerHTML is wiped above), so re-render the
    // filter button(s) into the fresh host each call.
    _updateResFilterToolbar();

    // Group resources by group field
    var groups = {};
    var groupOrder = [];
    allResources.forEach(function(r) {
        var g = r.group || "—";
        if (!groups[g]) { groups[g] = []; groupOrder.push(g); }
        groups[g].push(r);
    });

    groupOrder.forEach(function(groupName) {
        var members = groups[groupName];

        // Group row
        var gRow = document.createElement("div");
        gRow.className = "rp-group";

        var gCb = document.createElement("input");
        gCb.type = "checkbox";
        gCb.className = "rp-group-cb";
        gCb.checked = members.every(function(r) { return checkedResources[r.id]; });

        gCb.addEventListener("change", function() {
            members.forEach(function(r) { checkedResources[r.id] = gCb.checked; });
            // sync child checkboxes
            gRow.parentElement.querySelectorAll(".rp-resource-cb[data-group='" + groupName + "']").forEach(function(cb) {
                cb.checked = gCb.checked;
            });
            RefreshSchedulerEvents();
        });

        gRow.appendChild(gCb);
        var gLabel = document.createElement("span");
        gLabel.className = "rp-group-label";
        gLabel.textContent = groupName;
        gRow.appendChild(gLabel);
        container.appendChild(gRow);

        // Resource rows
        members.forEach(function(res) {
            var rRow = document.createElement("div");
            rRow.className = "rp-resource" + (_allGroupsCollapsed ? " rp-resource-hidden" : "");

            var rCb = document.createElement("input");
            rCb.type = "checkbox";
            rCb.className = "rp-resource-cb";
            rCb.checked = !!checkedResources[res.id];
            rCb.dataset.resourceId = res.id;
            rCb.dataset.group = groupName;

            rCb.addEventListener("change", function() {
                checkedResources[res.id] = rCb.checked;
                // update group checkbox state
                var allChecked = members.every(function(r) { return checkedResources[r.id]; });
                var anyChecked = members.some(function(r)  { return checkedResources[r.id]; });
                gCb.checked       = allChecked;
                gCb.indeterminate = !allChecked && anyChecked;
                RefreshSchedulerEvents();
            });

            rRow.appendChild(rCb);
            var rLabel = document.createElement("span");
            rLabel.className = "rp-resource-label";
            rLabel.textContent = res.name;
            // Double-click on resource name → open Resource Card in BC
            (function(resourceId) {
                rLabel.addEventListener("dblclick", function(e) {
                    e.stopPropagation();
                    Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OnResourceDoubleClick", [String(resourceId)]);
                });
            })(res.id);
            rRow.appendChild(rLabel);
            container.appendChild(rRow);
        });
    });
}

// ============================================================
// Collapse / expand all resource groups in the left panel
// ============================================================
function ToggleCollapseExpandAllResources() {
    _allGroupsCollapsed = !_allGroupsCollapsed;
    var panel = document.getElementById("resource-panel");
    if (panel) BuildResourcePanel(panel);
}

// ============================================================
// Re-parse events for checked resources.
// Groups all day-tasks by resource+date so each resource produces
// AT MOST ONE scheduler event per day (prevents intra-resource
// cascade). Multiple tasks on the same day become separate fill
// segments inside the single capacity block.
// ============================================================
function RefreshSchedulerEvents() {
    if (typeof scheduler === "undefined") return;
    ApplyCapacityColor();
    scheduler.clearAll();

    var filtered = showDayPlanning ? allEvents.filter(function(ev) {
        return !!checkedResources[ev.resource_id];
    }) : [];

    // --- Step 1: each task becomes its own separate scheduler event ---
    var merged = [];
    filtered.forEach(function(ev) {
        merged.push(Object.assign({}, ev, {
            start_date: ToDate(ev.start_date) || ev.start_date,
            end_date:   ToDate(ev.end_date)   || ev.end_date
        }));
    });

    // --- Step 2: Capacity blocks — always shown for checked resources when showCapacity is ON ---
    if (showCapacity) {
        allCapacity.forEach(function(c, i) {
            if (!checkedResources[c.resource_id]) return;
            merged.push({
                id:          "cap_" + i,
                resource_id: c.resource_id,
                classname:   (c.classname ? c.classname + " " : "") + "cap-available",
                start_date:  c.start_date,
                end_date:    c.end_date,
                text:        "Available",
                type:        "capacity"
            });
        });
    }

    if (merged.length > 0) scheduler.parse(merged);

    // Adjust the visible hour range based on earliest event start.
    // Defer by one tick so scheduler finishes parsing before we update config.
    setTimeout(AdjustFirstHour, 0);
}

// ============================================================
// Shrink the Y-axis so it starts at the earliest event hour
// (across both day-tasks and capacities currently in allEvents
// and allCapacity for checked resources).
// Falls back to first_hour = 0 when there are no visible events.
// Month view is skipped – it has no scrollable hour axis.
// ============================================================
function AdjustFirstHour() {
    if (!scheduler_here) return;
    var state = scheduler.getState ? scheduler.getState() : {};
    if (state.mode === 'month') return;

    var minHour = null;

    // Scan DayPlanning events for checked resources
    allEvents.forEach(function(ev) {
        if (!checkedResources[ev.resource_id]) return;
        var d = ToDate(ev.start_date);
        if (!d) return;
        var h = d.getHours();
        if (minHour === null || h < minHour) minHour = h;
    });

    // Scan capacity entries for checked resources
    allCapacity.forEach(function(c) {
        if (!checkedResources[c.resource_id]) return;
        var d = ToDate(c.start_date);
        if (!d) return;
        var h = d.getHours();
        if (minHour === null || h < minHour) minHour = h;
    });

    var newFirst = (minHour !== null) ? minHour : 0;

    // Only re-render when the value actually changes to avoid loops
    if (scheduler.config.first_hour !== newFirst) {
        scheduler.config.first_hour = newFirst;
        scheduler.updateView();
    }
}

// ============================================================
// AL-callable: Init(elementsJson, startDate)
//   elementsJson – JSON string: { data: [ { id, name, group }, … ] }
//                  pass empty string "" to keep dummy resources
//   startDate    – BC Date (passed as epoch ms or ISO string)
// ============================================================
function Init(elementsJson, startDate) {
    _initInProgress = true;
    try {
        var parsed = ParseJsonTxt(elementsJson);
        if (parsed && Array.isArray(parsed.data) && parsed.data.length > 0) {
            allResources = parsed.data;
            checkedResources = {};
            allResources.forEach(function(r) { checkedResources[r.id] = true; });
            var panel = document.getElementById("resource-panel");
            if (panel) BuildResourcePanel(panel);
        }

        var anchor = ToDate(startDate) || new Date();
        if (typeof scheduler !== "undefined") {
            scheduler.setCurrentView(anchor, "week");
        }
        RefreshSchedulerEvents();

        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OnAfterInit", []);
    } catch (e) {
        console.error("Init error:", e);
    }
    _initInProgress = false;
}

// ============================================================
// AL-callable: LoadCapacity(capacityJson)
//   capacityJson – JSON string: { data: [ { resource_id, start_date, end_date }, … ] }
//   Call after LoadData so events are re-merged immediately.
// ============================================================
function LoadCapacity(capacityJson) {
    if (!scheduler_here) {
        console.warn("LoadCapacity: scheduler not ready. Call Init first.");
        return;
    }
    try {
        var parsed = ParseJsonTxt(capacityJson);
        if (parsed) {
            if (Array.isArray(parsed.data)) {
                allCapacity = parsed.data;
            } else if (Array.isArray(parsed)) {
                allCapacity = parsed;
            }
        }
        RefreshSchedulerEvents();
    } catch (e) {
        console.error("LoadCapacity error:", e);
    }
}

// ============================================================
// AL-callable: LoadData(eventsJson)
//   eventsJson – JSON string: { data: [ { id, resource_id, classname, color, textColor, borderColor,
//                                         start_date, end_date, text }, … ] }
// ============================================================
var _resDayOffMarkers = [];

// AL-callable: weekend/holiday day-column shading (colours + Base Calendar non-working days, same source as the Gantt)
function SetDayOffInfo(weekendColorHex, holidayColorHex, holidaysJsonTxt) {
    try {
        var root = document.getElementById("scheduler_here");
        if (root) {
            if (weekendColorHex) root.style.setProperty("--res-weekend-color", weekendColorHex);
            if (holidayColorHex) root.style.setProperty("--res-holiday-color", holidayColorHex);
        }
        if (typeof scheduler === "undefined" || !scheduler.addMarkedTimespan) return;
        _resDayOffMarkers.forEach(function (id) { scheduler.deleteMarkedTimespan(id); });
        _resDayOffMarkers = [];
        _resDayOffMarkers.push(scheduler.addMarkedTimespan({ days: [0, 6], zones: "fullday", css: "res-weekend-day" }));
        var list = JSON.parse(holidaysJsonTxt || "[]");
        list.forEach(function (h) {
            if (!h || !h.date) return;
            var p = String(h.date).split("-");
            _resDayOffMarkers.push(scheduler.addMarkedTimespan({
                days: new Date(parseInt(p[0], 10), parseInt(p[1], 10) - 1, parseInt(p[2], 10)),
                zones: "fullday", css: "res-holiday-day"
            }));
        });
        scheduler.updateView();
    } catch (e) {
        console.warn("SetDayOffInfo failed", e);
    }
}
window.SetDayOffInfo = SetDayOffInfo;

function LoadData(eventsJson) {
    if (!scheduler_here) {
        console.warn("LoadData: scheduler not ready. Call Init first.");
        return;
    }
    try {
        var parsed = ParseJsonTxt(eventsJson);
        if (parsed) {
            if (Array.isArray(parsed.data)) {
                allEvents = parsed.data;
            } else if (Array.isArray(parsed)) {
                allEvents = parsed;
            }
        }
        ApplyEventSkillColors();
        RefreshSchedulerEvents();
    } catch (e) {
        console.error("LoadData error:", e);
    }
}

// ============================================================
// Helpers
// ============================================================
function ParseJsonTxt(txt) {
    if (!txt) return null;
    if (typeof txt === "object") return txt;
    try { return JSON.parse(txt); } catch (e) { return null; }
}

function ToDate(val) {
    if (!val) return null;
    if (val instanceof Date) return val;
    if (typeof val === "number") return new Date(val);
    var d = new Date(val);
    return isNaN(d) ? null : d;
}

function FmtDateStr(d) {
    return d.getFullYear() + '-' + ('0' + (d.getMonth() + 1)).slice(-2) + '-' + ('0' + d.getDate()).slice(-2);
}

function escapeHtml(text) {
    return String(text == null ? "" : text)
        .replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
}

/// <summary>ISO-8601 week number - ported verbatim from src/dhx/request_assignment/wrapper.js's own isoWeekNumber (the reference implementation, see tooltip_text's own doc comment).</summary>
function isoWeekNumber(dateValue) {
    if (!dateValue) return "";
    var date = dateValue instanceof Date ? new Date(dateValue) : new Date(dateValue);
    if (isNaN(date.getTime())) return "";
    var utcDate = new Date(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()));
    var day = utcDate.getUTCDay() || 7;
    utcDate.setUTCDate(utcDate.getUTCDate() + 4 - day);
    var yearStart = new Date(Date.UTC(utcDate.getUTCFullYear(), 0, 1));
    return Math.ceil((((utcDate - yearStart) / 86400000) + 1) / 7);
}

// ============================================================
// AL-callable: ReloadData(eventsJson, capacityJson)
//   Combined single round-trip: updates both events and capacity,
//   then repaints the scheduler once.
// ============================================================
function ReloadData(eventsJson, capacityJson) {
    if (!scheduler_here) return;
    try {
        var parsedEv = ParseJsonTxt(eventsJson);
        if (parsedEv) {
            allEvents = Array.isArray(parsedEv.data) ? parsedEv.data
                      : Array.isArray(parsedEv)      ? parsedEv
                      : allEvents;
        }
        ApplyEventSkillColors();
        var parsedCap = ParseJsonTxt(capacityJson);
        if (parsedCap) {
            allCapacity = Array.isArray(parsedCap.data) ? parsedCap.data
                        : Array.isArray(parsedCap)      ? parsedCap
                        : allCapacity;
        }
        RefreshSchedulerEvents();
    } catch (e) {
        console.error("ReloadData error:", e);
    }
}

// ============================================================
// AL-callable: SetShowDayPlanning / SetShowCapacity
// ============================================================
function SetShowDayPlanning(pShow) {
    showDayPlanning = !!pShow;
    RefreshSchedulerEvents();
}

function SetShowCapacity(pShow) {
    showCapacity = !!pShow;
    RefreshSchedulerEvents();
}

function safeCssToken(txt) {
    return String(txt == null ? "" : txt).replace(/[^a-zA-Z0-9_-]/g, "_");
}

// Free-capacity block colour: "Daily Optimizer Setup"."Free Capacity Color" (AL: codeunit 50609
// GetCapacitySegmentColors via ResScheduler_BuildCapacityJson), same value for every capacity block.
function ApplyCapacityColor() {
    var color = "";
    for (var i = 0; i < allCapacity.length; i++) {
        if (allCapacity[i] && allCapacity[i].color) { color = allCapacity[i].color; break; }
    }
    var styleEl = document.getElementById("rs-capacity-color");
    if (!styleEl) {
        styleEl = document.createElement("style");
        styleEl.id = "rs-capacity-color";
        document.head.appendChild(styleEl);
    }
    styleEl.textContent = color
        ? ".dhx_cal_event.cap-available{--dhx-scheduler-event-background:" + color + ";background:" + color + ";}"
        : "";
}

// Injects one CSS rule per distinct skill found in allEvents, keyed to the "rs-skill-<token>" class
// event_class adds. Colours come from each event's own color/textColor/borderColor (AL: codeunit 50609
// GetSkillBarColor/GetSkillFontColor/GetSkillBorderColor via ResScheduler_AddEvent).
function ApplyEventSkillColors() {
    var seen = {};
    var css = "";
    allEvents.forEach(function(ev) {
        if (ev.assigned && ev.color && !seen["__assigned"]) {
            // "Daily Optimizer Setup"."Assigned Color" (AL: ResScheduler_AddEvent) - one colour for all.
            seen["__assigned"] = true;
            css += ".dhx_cal_event.rs-assigned{--dhx-scheduler-event-background:" + ev.color +
                ";--dhx-scheduler-event-color:" + (ev.textColor || "#000000") +
                ";background:" + ev.color + ";color:" + (ev.textColor || "#000000") +
                ";border:1px solid " + (ev.borderColor || ev.color) + " !important;z-index:5;}\n" +
                ".dhx_cal_event.rs-assigned .dhx_body{background:" + ev.color + ";color:" + (ev.textColor || "#000000") + ";}\n";
        }
        if (ev.assigned || !ev.skill || !ev.color) return;
        var token = safeCssToken(ev.skill);
        if (seen[token]) return;
        seen[token] = true;
        css += ".dhx_cal_event.rs-skill-" + token + "{--dhx-scheduler-event-background:" + ev.color +
            ";--dhx-scheduler-event-color:" + (ev.textColor || "#000000") +
            ";background:" + ev.color + ";color:" + (ev.textColor || "#000000") +
            ";border:1px solid " + (ev.borderColor || ev.color) + " !important;}\n" +
            ".dhx_cal_event.rs-skill-" + token + " .dhx_body{background:" + ev.color + ";color:" + (ev.textColor || "#000000") + ";}\n";
    });
    var styleEl = document.getElementById("rs-skill-colors");
    if (!styleEl) {
        styleEl = document.createElement("style");
        styleEl.id = "rs-skill-colors";
        document.head.appendChild(styleEl);
    }
    styleEl.textContent = css;
}

// AL-callable: SetBarFontColor - applies "Daily Optimizer Setup"."Bar Font Color" (via codeunit
// 50609's GetBarFontColor) uniformly to every event bar's on-bar label text. Sets --bar-font-color
// on the #scheduler_here container; used by the capacity block (Day Planning bars use their skill's own font colour).
// Does NOT affect tooltip text.
function SetBarFontColor(fontColorHex) {
    var root = document.getElementById('scheduler_here');
    if (!root) return;
    if (fontColorHex) root.style.setProperty('--bar-font-color', fontColorHex);
}

// AL-callable: SetTooltipColors - applies "Daily Optimizer Setup"."Tooltip Background Color"/
// "Tooltip Font Color" (via codeunit 50609's GetTooltipBackgroundColor/GetTooltipFontColor) to
// the hover/tooltip popups this add-in renders: .dhtmlXTooltip.tooltip (style.css) and
// #res-filter-tooltip-popup (this file's own injected <style> block). Set on
// document.documentElement rather than "root" (#scheduler_here) - both popups are appended at
// document.body level, outside #scheduler_here's own DOM subtree.
function SetTooltipColors(backgroundColorHex, fontColorHex) {
    var root = document.documentElement;
    if (backgroundColorHex) root.style.setProperty('--tooltip-bg-color', backgroundColorHex);
    if (fontColorHex) root.style.setProperty('--tooltip-font-color', fontColorHex);
}

// ============================================================
// Right-click context menu – events and resource panel
// ============================================================
function setupContextMenu() {
    // Build menu DOM once
    var menu = document.getElementById('dhx-ctx-menu');
    if (!menu) {
        menu = document.createElement('div');
        menu.id = 'dhx-ctx-menu';
        menu.className = 'hidden';
        document.body.appendChild(menu);
    }
    function ctxImg(name) {
        return '<img src="' + Microsoft.Dynamics.NAV.GetImageResource('images/' + name) + '" style="width:16px;height:16px;vertical-align:middle;pointer-events:none;">';
    }
    // data-for="event": event-bar items (unchanged); data-for="resource": standard resource-list menu
    menu.innerHTML =
        '<div class="dhx-ctx-item" data-for="event" data-dp="1" data-action="OpenDayPlanningCard"><span class="dhx-ctx-icon">' + ctxImg('View.png') + '</span>View</div>' +
        '<div class="dhx-ctx-item" data-for="event" data-dp="1" data-action="OpenDayPlanning"><span class="dhx-ctx-icon">&#128197;</span>Day Plannings</div>' +
        '<div class="dhx-ctx-item" data-for="event" data-action="OpenCapacity"><span class="dhx-ctx-icon">&#128202;</span>Capacity</div>' +
        '<div class="dhx-ctx-separator" data-for="event" data-dp="1"></div>' +
        '<div class="dhx-ctx-item" data-for="event" data-dp="1" data-action="OpenTask"><span class="dhx-ctx-icon">&#128196;</span>Job Task Card</div>' +
        '<div class="dhx-ctx-item" data-for="event" data-dp="1" data-action="ShowJobResources"><span class="dhx-ctx-icon">&#128100;</span>Job Task Resources</div>' +
        '<div class="dhx-ctx-item" data-for="event" data-dp="1" data-action="OpenDayPlanningVisual"><span class="dhx-ctx-icon">&#128248;</span>Job Task Scheduler</div>' +
        '<div class="dhx-ctx-separator" data-for="event" data-dp="1"></div>' +
        '<div class="dhx-ctx-item" data-for="event" data-dp="1" data-action="OpenResSchedulerTimeline"><span class="dhx-ctx-icon">&#128101;</span>Resource Scheduler</div>' +
        '<div class="dhx-ctx-separator" data-for="event" data-dp="1"></div>' +
        '<div class="dhx-ctx-item" data-for="event" data-dp="1" data-action="OpenResourceSchedulerAssigned"><span class="dhx-ctx-icon">&#128101;</span>Resource Scheduler (assigned)</div>' +
        '<div class="dhx-ctx-item" data-for="event" data-dp="1" data-action="OpenResourceSchedulerRequested"><span class="dhx-ctx-icon">&#128101;</span>Resource Scheduler (Requested)</div>' +
        '<div class="dhx-ctx-item" data-for="event" data-dp="1" data-action="OpenAssignedResourceCard"><span class="dhx-ctx-icon">&#128100;</span>Resource Card (assigned)</div>' +
        '<div class="dhx-ctx-item" data-for="event" data-dp="1" data-action="OpenRequestedResourceCard"><span class="dhx-ctx-icon">&#128100;</span>Resource Card (Requested)</div>' +
        '<div class="dhx-ctx-separator" data-for="event" data-dp="1"></div>' +
        '<div class="dhx-ctx-item" data-for="event" data-dp="1" data-action="OpenSequences"><span class="dhx-ctx-icon">' + ctxImg('Sequence.png') + '</span>Sequences</div>' +
        '<div class="dhx-ctx-item" data-for="resource" data-action="OpenResourceCard"><span class="dhx-ctx-icon">' + ctxImg('View.png') + '</span>View</div>' +
        '<div class="dhx-ctx-item" data-for="resource" data-action="OpenResourceSkills"><span class="dhx-ctx-icon">' + ctxImg('Skill.png') + '</span>Skills</div>' +
        '<div class="dhx-ctx-separator" data-for="resource"></div>' +
        '<div class="dhx-ctx-item" data-for="resource" data-action="OpenSequences"><span class="dhx-ctx-icon">' + ctxImg('Sequence.png') + '</span>Sequences</div>' +
        '<div class="dhx-ctx-item" data-for="resource" data-action="OpenAssignmentBoard"><span class="dhx-ctx-icon">' + ctxImg('AssignmentBoard.png') + '</span>Assignment Board</div>' +
        '<div class="dhx-ctx-separator" data-for="resource"></div>' +
        '<div class="dhx-ctx-item" data-for="resource" data-action="ShowCapacity"><span class="dhx-ctx-icon">' + ctxImg('Capacity.png') + '</span>Capacity</div>' +
        '<div class="dhx-ctx-item" data-for="resource" data-action="OpenSetCapacity"><span class="dhx-ctx-icon">' + ctxImg('Set_Capacity.png') + '</span>Set Capacity</div>' +
        '<div class="dhx-ctx-item" data-for="resource" data-action="OpenAbsence"><span class="dhx-ctx-icon">' + ctxImg('Absence.png') + '</span>Absence</div>' +
        '<div class="dhx-ctx-separator" data-for="resource"></div>' +
        '<div class="dhx-ctx-item" data-for="resource" data-action="OpenResourceScheduler"><span class="dhx-ctx-icon">' + ctxImg('ResourceScheduler.png') + '</span>Resource Scheduler</div>' +
        '<div class="dhx-ctx-item" data-for="resource" data-action="OpenResourceCalendar"><span class="dhx-ctx-icon">' + ctxImg('Calendar.png') + '</span>Resource Calendar</div>' +
        '<div class="dhx-ctx-separator" data-for="resource"></div>' +
        '<div class="dhx-ctx-item" data-for="resource" data-action="OpenDayPlannings"><span class="dhx-ctx-icon">' + ctxImg('Day_Planning.png') + '</span>Day Plannings</div>' +
        '<div class="dhx-ctx-separator"></div>' +
        '<div class="dhx-ctx-item ctx-cancel" data-action="Cancel">' +
            '<span class="dhx-ctx-icon">&#10005;</span>Cancel</div>';

    var _ctxTarget = null;

    function showMenu(x, y, target) {
        _ctxTarget = target;
        var items = menu.querySelectorAll('[data-for]');
        for (var k = 0; k < items.length; k++)
            items[k].style.display = (items[k].getAttribute('data-for') === target.type) ? '' : 'none';
        // Day Planning actions are not applicable to a capacity bar
        if (target.type === 'event' && target.eventType === 'capacity')
            Array.prototype.forEach.call(menu.querySelectorAll('[data-dp]'), function (el) { el.style.display = 'none'; });
        menu.className = '';
        var menuW = menu.offsetWidth || 200, menuH = menu.offsetHeight || 170;
        var left = (x + menuW > window.innerWidth)  ? window.innerWidth  - menuW - 4 : x;
        var top  = (y + menuH > window.innerHeight) ? window.innerHeight - menuH - 4 : y;
        menu.style.left = left + 'px';
        menu.style.top  = top  + 'px';
        try { if (scheduler.dhtmlXTooltip) scheduler.dhtmlXTooltip.hide(); } catch (e) {} // right-click closes the hover tooltip
    }

    function hideMenu() {
        menu.className = 'hidden';
        _ctxTarget = null;
    }

    // Wire menu-item clicks only once
    if (!menu._clickWired) {
        menu._clickWired = true;

        menu.addEventListener('click', function(e) {
            var item = e.target.closest('.dhx-ctx-item');
            if (!item) return;
            var action = item.getAttribute('data-action');
            if (action && action !== 'Cancel' && _ctxTarget) {
                var state = scheduler.getState ? scheduler.getState() : {};
                var periodStart, periodEnd;
                if (_ctxTarget.type === 'event') {
                    // Period = the single day the event sits on
                    var evDate = _ctxTarget.eventData && _ctxTarget.eventData.start_date
                        ? ToDate(_ctxTarget.eventData.start_date)
                        : null;
                    var dayStr = evDate ? FmtDateStr(evDate) : '';
                    periodStart = dayStr;
                    periodEnd   = dayStr;
                } else {
                    // Resource right-click → use the scheduler's visible period
                    periodStart = state.min_date ? FmtDateStr(state.min_date) : '';
                    var periodEndDate = state.max_date ? new Date(state.max_date.getTime() - 86400000) : null;
                    periodEnd = periodEndDate ? FmtDateStr(periodEndDate) : '';
                }
                var payload = JSON.stringify({
                    action:      action,
                    type:        _ctxTarget.type,
                    id:          _ctxTarget.id,
                    eventType:   _ctxTarget.eventType || '',
                    eventData:   _ctxTarget.eventData || null,
                    periodStart: periodStart,
                    periodEnd:   periodEnd
                });
                if (_ctxTarget.type === 'event') {
                    Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('OnEventContextMenu',
                        [_ctxTarget.id, action, periodStart, periodEnd, payload]);
                } else if (_ctxTarget.type === 'resource') {
                    Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('OnResourceContextMenu',
                        [_ctxTarget.id, action, periodStart, periodEnd, payload]);
                }
            }
            hideMenu();
            e.stopPropagation();
        });

        document.addEventListener('click',   function(e) { if (!menu.contains(e.target)) hideMenu(); });
        document.addEventListener('scroll',  hideMenu, true);
        // Same mechanism as barchart_weekly/daily: close as soon as the cursor moves outside the menu (2px slack)
        document.addEventListener('mousemove', function(e) {
            if (menu.className === 'hidden') return;
            var r = menu.getBoundingClientRect();
            if (e.clientX < r.left - 2 || e.clientX > r.right + 2 || e.clientY < r.top - 2 || e.clientY > r.bottom + 2) hideMenu();
        });
        document.addEventListener('keydown', function(e) { if (e.key === 'Escape') hideMenu(); });
    }

    // ── Scheduler events right-click ──────────────────────────
    var schedRoot = document.getElementById('scheduler_here');
    if (schedRoot && !schedRoot._ctxWired) {
        schedRoot._ctxWired = true;
        schedRoot.addEventListener('contextmenu', function(e) {
            e.preventDefault();
            e.stopPropagation();
            var eventEl = e.target.closest('[event_id]') ||
                          e.target.closest('.dhx_cal_event_line') ||
                          e.target.closest('.dhx_cal_event');
            if (eventEl) {
                var evId  = eventEl.getAttribute('event_id') || '';
                var ev    = (evId && scheduler && scheduler.getEvent) ? scheduler.getEvent(evId) : null;
                var evType = '';
                if (ev && ev.type) {
                    evType = String(ev.type);
                } else if (String(evId).indexOf('cap_') === 0) {
                    evType = 'capacity';
                } else {
                    evType = 'DayPlanning';
                }
                var evData = ev ? {
                    id:          ev.id,
                    text:        ev.text,
                    resource_id: ev.resource_id,
                    type:        evType,
                    start_date:  ev.start_date instanceof Date ? ev.start_date.toISOString() : (ev.start_date || ''),
                    end_date:    ev.end_date   instanceof Date ? ev.end_date.toISOString()   : (ev.end_date   || '')
                } : null;
                showMenu(e.clientX, e.clientY, { type: 'event', id: evId, eventType: evType, eventData: evData });
                return;
            }
            hideMenu();
        });
    }

    // ── Resource panel right-click (delegation on static parent) ─
    var resPanel = document.getElementById('resource-panel');
    if (resPanel && !resPanel._ctxWired) {
        resPanel._ctxWired = true;
        resPanel.addEventListener('contextmenu', function(e) {
            e.preventDefault();
            e.stopPropagation();
            var resRow = e.target.closest('.rp-resource');
            if (resRow) {
                var cb = resRow.querySelector('.rp-resource-cb');
                var resourceId = cb ? (cb.dataset.resourceId || '') : '';
                var resName = '';
                for (var i = 0; i < allResources.length; i++) {
                    if (String(allResources[i].id) === resourceId) { resName = allResources[i].name; break; }
                }
                showMenu(e.clientX, e.clientY, {
                    type:      'resource',
                    id:        resourceId,
                    eventType: '',
                    eventData: { id: resourceId, name: resName }
                });
                return;
            }
            hideMenu();
        });
    }
}

// ═══════════════════════════════════════════════════════════════
// Resource filter toolbar (in the "Resources" panel header)
// ═══════════════════════════════════════════════════════════════
// Default: only the (funnel) filter button is shown -> click opens the BC filter popup
// (Resource No.). Once AL applies a filter (dialog closed with OK, not Cancel), a (✕)
// reset button appears next to it and hovering the filter button shows what's applied.
// Clicking (✕) clears the filter back to the default state. Distinct from the resource
// checkboxes below it, which only toggle visibility of already-loaded resources.
function _positionResFilterTooltip(e) {
    var popup = document.getElementById('res-filter-tooltip-popup');
    if (!popup) return;
    var left = e.clientX + 12;
    var top = e.clientY + 12;
    var popupW = popup.offsetWidth || 200;
    var popupH = popup.offsetHeight || 60;
    if (left + popupW > window.innerWidth) left = e.clientX - popupW - 12;
    if (top + popupH > window.innerHeight) top = e.clientY - popupH - 12;
    popup.style.left = left + 'px';
    popup.style.top = top + 'px';
}

function _updateResFilterToolbar() {
    var toolbar = document.getElementById('res-filter-toolbar');
    if (!toolbar) return;
    toolbar.innerHTML = '';

    var popup = document.getElementById('res-filter-tooltip-popup');
    if (!popup) {
        popup = document.createElement('div');
        popup.id = 'res-filter-tooltip-popup';
        document.body.appendChild(popup);
    }

    var fi = _resFilterInfo;

    popup.innerHTML = '';
    var titleEl = document.createElement('b');
    titleEl.textContent = fi ? 'Filter applied:' : 'Click to filter by Resource';
    popup.appendChild(titleEl);
    if (fi) {
        if (fi.resNo || fi.resName) {
            popup.appendChild(document.createElement('br'));
            popup.appendChild(document.createTextNode('Resource = ' + (fi.resNo || '(any)') + (fi.resName ? (' - ' + fi.resName) : '')));
        }
        if (fi.skillFilter) {
            popup.appendChild(document.createElement('br'));
            popup.appendChild(document.createTextNode('Skill = ' + fi.skillFilter));
        }
        if (fi.periodFrom || fi.periodTo) {
            popup.appendChild(document.createElement('br'));
            popup.appendChild(document.createTextNode('Period: ' + (fi.periodFrom || '') + ' to ' + (fi.periodTo || '')));
        }
    }

    // (funnel) Filter button — always visible; opens the BC filter popup
    var filterBtn = document.createElement('button');
    filterBtn.className = 'res-filter-icon';
    filterBtn.innerHTML =
        '<img src="' + Microsoft.Dynamics.NAV.GetImageResource('images/filter_image.png') + '" style="width:20px;height:20px;vertical-align:middle;pointer-events:none;">';
    filterBtn.style.cssText = 'background:transparent;border:none;border-radius:0;padding:0;line-height:0;cursor:pointer;vertical-align:middle;display:inline-block;opacity:' + (fi ? '1' : '0.6') + ';';

    filterBtn.addEventListener('mouseenter', function (e) {
        popup.style.display = 'block';
        _positionResFilterTooltip(e);
    });
    filterBtn.addEventListener('mousemove', function (e) {
        _positionResFilterTooltip(e);
    });
    filterBtn.addEventListener('mouseleave', function () {
        popup.style.display = 'none';
    });
    filterBtn.addEventListener('click', function (e) {
        e.stopPropagation();
        popup.style.display = 'none';
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('OnResourceFilterIconClick', []);
    });

    toolbar.appendChild(filterBtn);

    // (✕) Reset button — only shown once a filter is applied
    if (fi) {
        var resetBtn = document.createElement('button');
        resetBtn.className = 'res-filter-reset';
        resetBtn.title = 'Click to Reset Filter';
        resetBtn.innerHTML = '<img src="' + Microsoft.Dynamics.NAV.GetImageResource('images/Remove_Filter_image.png') + '" style="width:20px;height:20px;vertical-align:middle;pointer-events:none;">';
        resetBtn.style.cssText = 'background:transparent;border:none;border-radius:0;padding:0;line-height:0;margin-left:4px;cursor:pointer;vertical-align:middle;display:inline-block;';

        resetBtn.addEventListener('click', function (e) {
            e.stopPropagation();
            popup.style.display = 'none';
            Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('OnClearResourceFilter', []);
        });

        toolbar.appendChild(resetBtn);
    }
}

// Called by AL after a filter is applied (dialog closed with OK) or after any schedule
// refresh, to keep the toolbar/tooltip in sync. All three filter args blank means "not
// filtered" — a Skill-only (or Name-only) filter with a blank Resource No. must still
// count as "applied" (bug: previously only resNo was checked, so filtering by Skill
// alone left the toolbar showing its default/unfiltered state).
function SetResourceFilterInfo(resNo, resName, periodFrom, periodTo, skillFilter) {
    if (!resNo && !resName && !skillFilter) {
        _resFilterInfo = null;
    } else {
        _resFilterInfo = {
            resNo: resNo || '',
            resName: resName || '',
            periodFrom: periodFrom || '',
            periodTo: periodTo || '',
            skillFilter: skillFilter || ''
        };
    }
    _updateResFilterToolbar();
}