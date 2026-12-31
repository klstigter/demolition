// =======================================================
// DHTMLX Gantt ControlAddIn - Business Central (SaaS)
// Structure:
//   1) BOOT()  - runs once: create DOM, configure gantt, gantt.init, raise ControlReady
//   2) LoadProject(start,end) - runs many times: set range, parse/load data, render
//   3) SetColumnVisibility(...) - user settings: hide/show columns
//   4) Undo/Redo/AddMarker - helpers
// =======================================================

var gantt_here = null;
var _queuedColumnArgs = null;
var _booted = false;
var resourcesStore = null;
var DayPlanningsStore = null;
var _isRefreshing = false;
var _resourceFilterInfo = null; // { job, task, periodFrom, periodTo }
// Guards EVERY round trip into the resource panel's server-side mechanism - task-bar click
// ("Show Resources"), the (x) reset button, AND the background-task poll tick - against firing
// while a previous one is still in flight. Confirmed live: BC's control add-in call bridge for
// this add-in does NOT block JS execution while an InvokeExtensibilityMethod call is outstanding
// (two clicks ~150ms apart both fire), and if a second call goes out before the first has come
// back, the client's call queue gets stuck and EVERY subsequent InvokeExtensibilityMethod call -
// including unrelated ones - hangs behind it ("Working on it..." that never clears).
//
// A single shared boolean, not per-call-site cooldown timers: all three entry points
// (_ctxShowResources, the reset button, _runResourcePanelPoll) call
// _resourcePanelInvokeStart() before firing and _resourcePanelInvokeEnd() from their
// success/error callback (the 5-argument (name, args, silent, onSuccess, onError) form - see
// request_assignment/wrapper.js's NotifyDayTaskLinesTaskPending for the same proven pattern).
// That gives a TRUE completion signal instead of a guessed timeout: each of these AL triggers
// (OnShowResourcesForTask, OnResetResourceFilter, OnPollResourcePanelResult) makes several of its
// OWN nested AL->JS calls before returning (SetResourcePanelVisibility, SetResourcePanelFilterInfo,
// NotifyResourcePanelTaskPending, GetResourceFilter, ...), so a fixed cooldown window can't
// reliably outlast how long any given round trip actually takes.
var _resourcePanelInvokeInFlight = false;
function _resourcePanelInvokeStart() {
  if (_resourcePanelInvokeInFlight) return false;
  _resourcePanelInvokeInFlight = true;
  return true;
}
function _resourcePanelInvokeEnd() {
  _resourcePanelInvokeInFlight = false;
}
var _ganttTaskFilterInfo = null; // { job, task, periodFrom, periodTo } - main grid Job/Job Task filter (distinct from _resourceFilterInfo above, which drives the resource panel tooltip only)
var _ganttHolidays = {}; // { "YYYY-MM-DD": "Description", ... } loaded from BC Base Calendar
var _gtbProgressOverride = ""; // set by SetGanttTaskBarDefaults; "" = keep today's per-task _darkenHex behaviour
var skipTrigger_OnJobTaskUpdated = false;
var _allTasksCollapsed = false; // toggled by the collapse/expand-all icon in the grid header

// Last task-bar the user clicked on. Used to re-anchor the view on the same task after a
// full reload cycle (ClearData -> ... -> RenderGantt) instead of trying to restore raw
// scroll coordinates - two earlier attempts at capturing/restoring gantt.getScrollState()
// and the resource-panel scrollTop directly (both call-order-correct: capture in
// ClearData() before gantt.clearAll(), restore in RenderGantt() after its own
// gantt.render()) were confirmed NOT to work in live user testing. See
// .claude/agent-memory/al-bc-developer/project_dailyoptimizer.md for that history -
// don't reattempt raw scroll-coordinate restoration without reading it first.
var _lastClickedTaskId = null;

// -------------------------------------------------------
// Loading overlay - shown while a full data (re)load is in progress.
// Demo data volume (170+ jobs, tens of thousands of tasks/day plannings) can make a full
// load/render take a noticeable amount of time, so give the user visible feedback instead
// of an unresponsive-looking blank grid.
// -------------------------------------------------------
var _loadingOverlay = null;
var _loadingSafetyTimer = null;

function _createLoadingOverlay(host) {
  if (_loadingOverlay) return;

  var style = document.createElement("style");
  style.textContent = [
    "#gantt-loading-overlay {",
    "  position:absolute; inset:0; z-index:100000;",
    "  display:none; align-items:center; justify-content:center;",
    "  background:rgba(255,255,255,0.35);",
    "}",
    "#gantt-loading-overlay .glo-box {",
    "  background:#fff; border:1px solid #d8d8d8; border-radius:6px;",
    "  box-shadow:0 6px 24px rgba(0,0,0,0.25);",
    "  padding:18px 26px; width:170px; text-align:center;",
    "  font:13px/1.4 'Segoe UI', Tahoma, sans-serif;",
    "}",
    "#gantt-loading-overlay .glo-bar {",
    "  height:16px; border:1px solid #2f6fdb; border-radius:2px; overflow:hidden;",
    "  margin-bottom:10px; background:#fff;",
    "}",
    "#gantt-loading-overlay .glo-bar-fill {",
    "  height:100%; width:200%;",
    "  background-image: repeating-linear-gradient(-55deg, #2f6fdb 0 8px, #eaf1fd 8px 16px);",
    "  animation: glo-slide 0.9s linear infinite;",
    "}",
    "@keyframes glo-slide { from { transform: translateX(-50%); } to { transform: translateX(0%); } }",
    "#gantt-loading-overlay .glo-title { color:#2f6fdb; font-weight:700; font-size:16px; letter-spacing:1px; }",
    "#gantt-loading-overlay .glo-sub { color:#8a8a8a; margin-top:2px; }"
  ].join("\n");
  document.head.appendChild(style);

  var overlay = document.createElement("div");
  overlay.id = "gantt-loading-overlay";
  overlay.innerHTML =
    '<div class="glo-box">' +
      '<div class="glo-bar"><div class="glo-bar-fill"></div></div>' +
      '<div class="glo-title">LOADING</div>' +
      '<div class="glo-sub">Please wait...</div>' +
    '</div>';

  if (!host.style.position) host.style.position = "relative";
  host.appendChild(overlay);
  _loadingOverlay = overlay;
}

function _showGanttLoading() {
  if (!_loadingOverlay) return;
  _loadingOverlay.style.display = "flex";
  // Safety fallback: never let the overlay get stuck forever if RenderGantt is never reached
  // (e.g. an error earlier in the AL load sequence). Generous window since it now starts as
  // early as BOOT() and a full load of this data volume can legitimately take a while.
  if (_loadingSafetyTimer) clearTimeout(_loadingSafetyTimer);
  _loadingSafetyTimer = setTimeout(_hideGanttLoading, 180000);
}

function _hideGanttLoading() {
  if (_loadingOverlay) _loadingOverlay.style.display = "none";
  if (_loadingSafetyTimer) { clearTimeout(_loadingSafetyTimer); _loadingSafetyTimer = null; }
}

// -------------------------------------------------------
// 1) BOOT (run once)
// -------------------------------------------------------
window.BOOT = function() {
	if (_booted) return;
   _booted = true;
  try {
    // Host element created by BC
    var host = document.getElementById("controlAddIn") || document.body;
    host.style.width = "100%";
    host.style.height = "100%";
    host.style.margin = "0";
    host.style.padding = "0";
    host.style.background = "lightgrey";

    // Create gantt container inside host
    var el = document.getElementById("gantt_here");
    if (!el) {
      el = document.createElement("div");
      el.id = "gantt_here";
      el.style.width = "100%";
      el.style.height = "100%";
      el.style.boxSizing = "border-box";
      host.appendChild(el);
    }
    gantt_here = el;
    _createLoadingOverlay(host);
    // Show immediately — this is the earliest point we run (right as the add-in frame's own
    // JS starts executing), well before ControlReady/LoadAllData/LoadProject ever fire.
    _showGanttLoading();

    if (typeof gantt === "undefined") {
      console.error("DHX Gantt library not found. Ensure dhtmlxgantt.js is loaded in the ControlAddIn.");
      return;
    }

    // ah: function hide due to DayPlanning-line class is created during hover on DayPlanning
    // function InstallDayPlanningEvents() {
    //   if (window._DayPlanningEventsInstalled) return;
    //   window._DayPlanningEventsInstalled = true;

    //   gantt.$root.addEventListener("dblclick", function (e) {
    //     debugger;
    //     const el = e.target.closest(".DayPlanning-line");
    //     if (!el) return;

    //     e.preventDefault();
    //     e.stopPropagation();

    //     const DayPlanningId = el.getAttribute("data-DayPlanning-id")||el.dataset.DayPlanningId;
    //     if (!DayPlanningId) return;

    //     // 🔁 call BC
    //     if (window.BC_OnDayPlanningDblClick) {
    //       window.BC_OnDayPlanningDblClick(DayPlanningId);
    //     }
    //   });

    //   gantt.$root.addEventListener("click", function (e) {
    //     const el = e.target.closest(".DayPlanning-line");
    //     if (!el) return;

    //     e.stopPropagation();

    //     const DayPlanningId = el.dataset.DayPlanningId;
    //     highlightDayPlanning(el); // optional visual
    //   });
    // }

    function InstallResourceMarkerCustomTooltipsForDayPlannings() {
      if (document._rmCustomTooltipInstalled) return;
      document._rmCustomTooltipInstalled = true;

      // One-time CSS for the Requested/Assigned detail table rendered inside
      // #bc_DayPlanning_tooltip (see _ensureCustomTooltip) — thin grid lines, small font, numeric
      // columns centered, group headers (Requested/Assigned) spanning their five sub-columns via
      // colspan. Border/header colours below assume the light default background/dark font from
      // codeunit 50609's GetTooltipBackgroundColor/GetTooltipFontColor (previously a hardcoded
      // dark #111 container, hence the original light-on-dark rgba(255,255,255,...) values this
      // replaces) - they don't dynamically re-derive from a customised Tooltip Background Color,
      // same simplification as .dp-status-tag's own fixed grey/white pill below.
      (function injectDayPlanningTooltipTableCSS() {
        var s = document.createElement("style");
        s.textContent = [
          ".dp-tooltip-table{ border-collapse:collapse; margin-top:6px; font-size:11px; white-space:nowrap; }",
          ".dp-tooltip-table th,.dp-tooltip-table td{ border:1px solid rgba(0,0,0,0.15); padding:2px 6px; text-align:center; }",
          ".dp-tooltip-table thead th{ font-weight:600; color:#2a5daa; background:rgba(0,0,0,0.04); }",
          ".dp-tooltip-table td:nth-child(1),.dp-tooltip-table td:nth-child(2),.dp-tooltip-table td:nth-child(4),.dp-tooltip-table td[data-col=\"res\"]{ text-align:left; }",
          // Day Planning already Assigned: one continuous strike-out line across its Requested cells
          ".dp-tooltip-table td.dp-req-struck{ background:linear-gradient(currentColor,currentColor) center / 100% 1px no-repeat; }",
          ".dp-tooltip-table .dp-status-tag{ background:#909090; color:#fff; border-radius:3px; padding:0 4px; font-size:10px; }"
        ].join("\n");
        document.head.appendChild(s);
      })();

      // Resolves a resource id ("RES-...") to the same "Name (No.)" label shown in the
      // resource panel's own Name column (RecreateGanttLayout's res-name-cell template),
      // so the DayPlanning marker tooltip identifies the resource by name, not just its id.
      function _getResourceLabel(resId) {
        try {
          if (window.resourcesStore && window.resourcesStore.exists(resId)) {
            var item = window.resourcesStore.getItem(resId);
            return (item && (item.text || item.label)) || resId;
          }
        } catch (e) { /* fall through to raw id */ }
        return resId;
      }

      document.addEventListener("mousemove", function (e) {
        const marker = e.target.closest?.(".gantt_resource_marker");
        if (!marker) return;

        const resId = marker.dataset.resourceId;
        const workDate = marker.dataset.workDate;
        const hoursTxt = (marker.textContent || "").trim();
        const resLabel = resId ? _getResourceLabel(resId) : resId;

        if (!resId || !workDate) {
          _showCustomTooltip(e, `<b>Marker</b><br/>${hoursTxt || "?"}h`);
          return;
        }

        const all = window.DayPlanningsByTask || {};
        const matches = [];

        for (const taskId in all) {
          const list = all[taskId] || [];
          for (let i = 0; i < list.length; i++) {
            const x = list[i];
            if (x.resource_id === resId && x.work_date === workDate) matches.push(x);
          }
        }

        if (!matches.length) {
          _showCustomTooltip(
            e,
            `<b>${resLabel}</b><br/>Date: ${workDate}<br/>Marker: ${hoursTxt}h<br/><i>No DayPlannings</i>`
          );
          return;
        }

        const rows = matches.slice(0, 8).map(x => {
          const projectNo = x.jobNo || "";
          const taskNo = x.jobTaskNo || "";
          const status = x.plan_status || "";
          const skill = x.skill ? `${x.skill}` : "";
          const seq = x.sequence_no || "";
          const escName = v => String(v || "-").replace(/[&<>"]/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]));
          const reqRes = escName(x.requested_resource_name);
          const asgRes = escName(x.assigned_resource_name);
          const reqStart = x.requested_start_time || "-";
          const reqEnd = x.requested_end_time || "-";
          const reqIdle = x.requested_idle_minutes || 0;
          const reqHours = x.requested_hours || 0;
          const asgStart = x.assigned_start_time || "-";
          const asgEnd = x.assigned_end_time || "-";
          const asgIdle = x.assigned_idle_minutes || 0;
          const asgHours = x.assigned_hours || 0;
          const reqCls = x.assigned === true ? ' class="dp-req-struck"' : "";
          return `<tr>
            <td>${projectNo}</td>
            <td>${taskNo}</td>
            <td>${status}</td>
            <td>${skill}</td>
            <td>${seq}</td>
            <td data-col="res"${reqCls}>${reqRes}</td><td${reqCls}>${reqStart}</td><td${reqCls}>${reqEnd}</td><td${reqCls}>${reqIdle}</td><td${reqCls}>${reqHours}</td>
            <td data-col="res">${asgRes}</td><td>${asgStart}</td><td>${asgEnd}</td><td>${asgIdle}</td><td>${asgHours}</td>
          </tr>`;
        }).join("");

        const table =
          `<table class="dp-tooltip-table">
            <thead>
              <tr>
                <th rowspan="2">Project No.</th>
                <th rowspan="2">Task No.</th>
                <th rowspan="2">Status</th>
                <th rowspan="2">Skill</th>
                <th rowspan="2">Seq</th>
                <th colspan="5">Requested</th>
                <th colspan="5">Assigned</th>
              </tr>
              <tr>
                <th>Resource</th><th>Start</th><th>End</th><th>Idle</th><th>Hours</th>
                <th>Resource</th><th>Start</th><th>End</th><th>Idle</th><th>Hours</th>
              </tr>
            </thead>
            <tbody>${rows}</tbody>
          </table>`;

        _showCustomTooltip(
          e,
          `<b>${resLabel}</b><br/>Date: ${workDate}
          ${table}${matches.length > 8 ? `<div style="margin-top:4px">…</div>` : ""}`
        );
      }, true);

      document.addEventListener("mouseout", function (e) {
        const marker = e.target.closest?.(".gantt_resource_marker");
        if (!marker) return;
        if (!marker.contains(e.relatedTarget)) _hideCustomTooltip();
      }, true);
    }

    function InstallResourceGridDblClick() {
      if (document._resGridDblClickInstalled) return;
      document._resGridDblClickInstalled = true;

      document.addEventListener("dblclick", function (e) {
        var cell = e.target.closest(".res-name-cell");
        if (!cell) return;
        e.preventDefault();
        e.stopPropagation();
        var resourceId = cell.getAttribute("data-rid") || "";
        if (!resourceId) return;
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OnResourceDblClick", [resourceId]);
      }, true);
    }

    // Resource-name hover tooltip (same Statistic/Value table as the Resource Scheduler). Stats are
    // computed in AL (OnResourceHover -> SetResourceStats) for the Gantt's displayed period, cached
    // per resource for 30s so moving between rows doesn't hammer the server.
    function InstallResourceNameHoverTooltip() {
      if (document._resNameHoverInstalled) return;
      document._resNameHoverInstalled = true;

      var hoverRid = "";
      var lastMouse = null;
      var cache = {}; // rid -> { t, stats }
      var esc = function (v) {
        return String(v).replace(/[&<>"]/g, function (c) { return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]; });
      };
      var fmt = function (n) { return String(Math.round((Number(n) || 0) * 100) / 100); };

      // Readable text colour (black/white) for a CSS background, by WCAG relative luminance.
      function contrastText(bg) {
        var el = document.createElement("span");
        el.style.color = bg;
        document.body.appendChild(el);
        var m = getComputedStyle(el).color.match(/[\d.]+/g) || [];
        document.body.removeChild(el);
        var lin = function (v) { v /= 255; return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); };
        var L = 0.2126 * lin(+m[0]) + 0.7152 * lin(+m[1]) + 0.0722 * lin(+m[2]);
        return L > 0.179 ? "#000" : "#fff";
      }

      function show(rid) {
        var c = cache[rid];
        if (!c || !lastMouse) return;
        var s = c.stats;
        var colors = s.skillColors || [];
        var rows = [["Resource Code", s.resCode || rid.replace(/^RES-/, "")]]
          .concat((s.skills || []).map(function (sk, i) { return ["Skill", sk, colors[i]]; }))
          .concat([
            ["Total Day Plannings", s.count],
            ["Requested Hours", fmt(s.requested)],
            ["Assigned Hours", fmt(s.assigned)],
            ["Capacity Hours", fmt(s.capacity)]
          ]);
        _showCustomTooltip(lastMouse,
          '<table class="standard-tooltip-table"><thead><tr><th>Statistic</th><th>Value</th></tr></thead><tbody>' +
          rows.map(function (r) {
            var td = r[2] ? '<td class="skill-cell" style="--skill-bg:' + esc(r[2]) + ";--skill-fg:" + contrastText(r[2]) + '">' : "<td>";
            return "<tr><th>" + esc(r[0]) + "</th>" + td + esc(r[1]) + "</td></tr>";
          }).join("") +
          "</tbody></table>");
      }

      // AL-callable (SetResourceStats): store the stats and show them if the mouse is still on that row.
      window.SetResourceStats = function (resourceId, statsJson) {
        try { cache[resourceId] = { t: Date.now(), stats: JSON.parse(statsJson) }; } catch (_) { return; }
        if (hoverRid === resourceId) show(resourceId);
      };

      document.addEventListener("mousemove", function (e) {
        var cell = e.target.closest && e.target.closest(".res-name-cell");
        var rid = cell ? (cell.getAttribute("data-rid") || "") : "";
        if (!rid || rid === "RES-") { if (hoverRid) { hoverRid = ""; _hideCustomTooltip(); } return; }
        lastMouse = { clientX: e.clientX, clientY: e.clientY };
        var c = cache[rid];
        if (c && Date.now() - c.t < 30000) { hoverRid = rid; show(rid); return; }
        if (rid !== hoverRid) {
          hoverRid = rid;
          _hideCustomTooltip();
          Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OnResourceHover", [rid]);
        }
      });
      document.addEventListener("mouseleave", function () { hoverRid = ""; _hideCustomTooltip(); });
      document.addEventListener("contextmenu", function () { hoverRid = ""; _hideCustomTooltip(); }, true);
    }

    function InstallResourceGridContextMenu() {
      if (document._resGridContextMenuInstalled) return;
      document._resGridContextMenuInstalled = true;

      // ── Resource name menu ──
      var menu = document.createElement("div");
      menu.className = "gantt-ctx-menu";
      menu.style.display = "none";
      var currentResourceId = "";

      // ── DayPlanning marker menu ──
      var markerMenu = document.createElement("div");
      markerMenu.className = "gantt-ctx-menu";
      markerMenu.style.display = "none";
      var currentMarkerResourceId = "";
      var currentMarkerWorkDate = "";
      var currentMarkerPlanStatus = "";
      var currentMarkerIdList = "";

      function makeItem(parentMenu, label, icon, onClick) {
        var item = document.createElement("div");
        item.className = "ctx-item";
        item.innerHTML = '<span class="ctx-icon">' + icon + '</span>' + label;
        item.addEventListener("mousedown", function (e) {
          e.preventDefault();
          e.stopPropagation();
          hideMenus();
          onClick();
        }, true);
        parentMenu.appendChild(item);
      }

      // Resource name menu: same items, order and icons as the Capacity Scheduler's resource list
      // (poolresourceschedule/wrapper.js setupResourceContextMenu).
      function menuImg(url) {
        return '<img src="' + url + '" style="width:16px;height:16px;vertical-align:middle;">';
      }
      function addSeparator() {
        var sep = document.createElement("div");
        sep.className = "ctx-sep";
        menu.appendChild(sep);
      }
      function resourceAction(action) {
        return function () {
          Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OnResourceMenuAction", [currentResourceId, action]);
        };
      }

      makeItem(menu, "View", menuImg(Microsoft.Dynamics.NAV.GetImageResource('images/View.png')), resourceAction("OpenResourceCard"));
      makeItem(menu, "Skills", menuImg(Microsoft.Dynamics.NAV.GetImageResource('images/Skill.png')), resourceAction("OpenResourceSkills"));
      addSeparator();
      makeItem(menu, "Sequences", menuImg(Microsoft.Dynamics.NAV.GetImageResource('images/Sequence.png')), resourceAction("OpenSequences"));
      makeItem(menu, "Assignment Board", menuImg(Microsoft.Dynamics.NAV.GetImageResource('images/AssignmentBoard.png')), resourceAction("OpenAssignmentBoard"));
      addSeparator();
      makeItem(menu, "Capacity", menuImg(Microsoft.Dynamics.NAV.GetImageResource('images/Capacity.png')), resourceAction("ShowCapacity"));
      makeItem(menu, "Set Capacity", menuImg(Microsoft.Dynamics.NAV.GetImageResource('images/Set_Capacity.png')), resourceAction("OpenSetCapacity"));
      makeItem(menu, "Absence", menuImg(Microsoft.Dynamics.NAV.GetImageResource('images/Absence.png')), resourceAction("OpenAbsence"));
      addSeparator();
      makeItem(menu, "Resource Scheduler", menuImg(Microsoft.Dynamics.NAV.GetImageResource('images/ResourceScheduler.png')), resourceAction("OpenResourceScheduler"));
      // Own event: the Gantt period spans several weeks, so AL asks which week to open.
      makeItem(menu, "Resource Calendar", menuImg(Microsoft.Dynamics.NAV.GetImageResource('images/Calendar.png')), function () {
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("onOpenResourceCalendar", [currentResourceId]);
      });
      addSeparator();
      makeItem(menu, "Day Plannings", menuImg(Microsoft.Dynamics.NAV.GetImageResource('images/Day_Planning.png')), resourceAction("OpenDayPlannings"));
      addSeparator();
      makeItem(menu, "Cancel", "&#x2715;", function () { });
      menu.lastChild.style.color = "#c00"; // red, as in the Capacity Scheduler

      makeItem(markerMenu, "Day Plannings", menuImg(Microsoft.Dynamics.NAV.GetImageResource('images/Day_Planning.png')), function () {
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OpenResourceLoadDay", [
          currentMarkerResourceId,
          currentMarkerWorkDate,
          currentMarkerPlanStatus,
          currentMarkerIdList
        ]);
      });
      makeItem(markerMenu, "Sequences", menuImg(Microsoft.Dynamics.NAV.GetImageResource('images/Sequence.png')), function () {
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OpenSequences", [currentMarkerIdList]);
      });

      makeItem(markerMenu, "Capacity Scheduler", menuImg(Microsoft.Dynamics.NAV.GetImageResource('images/CapacityScheduler.png')), function () {
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OpenCapacityScheduler", [
          currentMarkerResourceId,
          currentMarkerWorkDate
        ]);
      });

      makeItem(markerMenu, "Capacity", menuImg(Microsoft.Dynamics.NAV.GetImageResource('images/Capacity.png')), function () {
        // Only the resource of the right-clicked panel row
        var id = String(currentMarkerResourceId || "");
        if (id.indexOf("RES-") !== 0 || id === "RES-") return;
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OpenResourceCapacity", [id.substring(4)]);
      });

      // Week of the clicked day, filtered on the skill(s) of the bar's Day Plannings (not on the resource).
      makeItem(markerMenu, "Resource Scheduler", menuImg(Microsoft.Dynamics.NAV.GetImageResource('images/ResourceScheduler.png')), function () {
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OpenSkillResourceScheduler", [currentMarkerIdList, currentMarkerWorkDate]);
      });

      makeItem(markerMenu, "Daily Skill", menuImg(Microsoft.Dynamics.NAV.GetImageResource('images/Skill.png')), function () {
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OpenDailySkill", [currentMarkerWorkDate]);
      });

      // ── Empty resource timeline cell menu ──
      var emptyMenu = document.createElement("div");
      emptyMenu.className = "gantt-ctx-menu";
      emptyMenu.style.display = "none";
      var RightClickedResourceId = "";
      var RightClickedWorkDate   = "";

      makeItem(emptyMenu, "Add Day Planning", "&#x2795;", function () {
        if (!RightClickedResourceId || !RightClickedWorkDate) return;
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("onAddDayPlanning", [
          RightClickedResourceId,
          RightClickedWorkDate
        ]);
      });

      function hideMenus() {
        menu.style.display = "none";
        markerMenu.style.display = "none";
        emptyMenu.style.display = "none";
      }

      function positionMenu(m, x, y) {
        m.style.left = x + "px";
        m.style.top  = y + "px";
        m.style.display = "block";
        var rect = m.getBoundingClientRect();
        if (rect.right  > window.innerWidth)  m.style.left = Math.max(0, x - rect.width)  + "px";
        if (rect.bottom > window.innerHeight) m.style.top  = Math.max(0, y - rect.height) + "px";
      }

      document.body.appendChild(menu);
      document.body.appendChild(markerMenu);
      document.body.appendChild(emptyMenu);

      // Same mechanism as barchart_weekly/daily: close the open menu as soon as the cursor moves
      // outside it (2px slack so the opening right-click point on its corner doesn't count as outside)
      document.addEventListener("mousemove", function (e) {
        [menu, markerMenu, emptyMenu].forEach(function (m) {
          if (m.style.display === "none") return;
          var r = m.getBoundingClientRect();
          if (e.clientX < r.left - 2 || e.clientX > r.right + 2 || e.clientY < r.top - 2 || e.clientY > r.bottom + 2) m.style.display = "none";
        });
      });

      // Right-click on a resource name cell, a DayPlanning marker, or an empty timeline cell
      document.addEventListener("contextmenu", function (e) {
        var resCell    = e.target.closest(".res-name-cell");
        var markerCell = e.target.closest(".gantt_resource_marker");

        // Detect empty resource timeline cell (click lands on timeline bg, not a marker)
        var emptyCell = null;
        if (!resCell && !markerCell) {
          try {
            var rtView = gantt.$ui && gantt.$ui.getView && gantt.$ui.getView("resourceTimeline");
            if (rtView && rtView.$task_data && rtView.$task_data.contains(e.target)) {
              emptyCell = e.target;
            }
          } catch (_) {}
        }

        if (!resCell && !markerCell && !emptyCell) { hideMenus(); return; }
        e.preventDefault();
        e.stopPropagation();
        hideMenus();
        _hideAllTooltips();

        if (markerCell) {
          currentMarkerResourceId  = markerCell.dataset.resourceId  || "";
          currentMarkerWorkDate    = markerCell.dataset.workDate    || "";
          currentMarkerPlanStatus  = markerCell.dataset.planStatus  || "";
          currentMarkerIdList      = markerCell.dataset.idList      || "";
          positionMenu(markerMenu, e.clientX, e.clientY);
        } else if (emptyCell) {
          try {
            var rtView2  = gantt.$ui.getView("resourceTimeline");
            var rect     = rtView2.$task_data.getBoundingClientRect();
            var scroll   = gantt.getScrollState();
            var x        = e.clientX - rect.left + (scroll ? scroll.x : 0);
            var clickDate = gantt.dateFromPos ? gantt.dateFromPos(x) : null;
            if (!clickDate) { return; }
            clickDate = gantt.date.day_start(clickDate);
            var fmt = gantt.date.date_to_str("%Y-%m-%d");
            RightClickedWorkDate = fmt(clickDate);

            var resScrollTop = rtView2.$task_data.scrollTop || 0;
            var relY     = e.clientY - rect.top + resScrollTop;
            var rowIndex = Math.floor(relY / (gantt.config.row_height || 30));
            var resources = resourcesStore ? resourcesStore.getItems() : [];
            var resource  = (rowIndex >= 0 && rowIndex < resources.length) ? resources[rowIndex] : null;
            RightClickedResourceId = resource ? String(resource.id) : "";
            positionMenu(emptyMenu, e.clientX, e.clientY);
          } catch (_) {}
        } else {
          currentResourceId = resCell.getAttribute("data-rid") || "";
          if (!currentResourceId || currentResourceId === "RES-") return; // "- NONE -" row: no resource -> no menu (as Capacity Scheduler)
          positionMenu(menu, e.clientX, e.clientY);
        }
      }, true);

      // Click or Escape anywhere → hide all menus
      document.addEventListener("mousedown", function (e) {
        if (!menu.contains(e.target) && !markerMenu.contains(e.target) && !emptyMenu.contains(e.target)) hideMenus();
      }, true);
      document.addEventListener("keydown", function (e) {
        if (e.key === "Escape") hideMenus();
      });
    }


    // -------- DHTMLX PLUGINS --------
    gantt.plugins({
      auto_scheduling: true,
      marker: true,
      undo: true,
      resource: true,
      tooltip: true
    });
    

    // Safe defaults (prevents task_height undefined in some layouts)
    gantt.config.row_height = gantt.config.row_height || 30;
    gantt.config.task_height = gantt.config.task_height || 13;

      // keep your parsing format for task dates
    gantt.config.date_format = "%Y-%m-%d";
    gantt.config.xml_date = "%Y-%m-%d";

    // scale header
    gantt.config.scales = [
      {
        unit: "week",
        step: 1,
        format: function (date) {
          // Standard weekly period text (same as codeunit 50609's FormatWeekPeriodText):
          // "wk 39 (Mon, 21 Sep 2026 - Sun, 27 Sep 2026)"
          const week = parseInt(gantt.date.date_to_str("%W")(date), 10);
          const dayFmt = gantt.date.date_to_str("%D, %d %M %Y");
          return "wk " + week + " (" + dayFmt(date) + " - " + dayFmt(gantt.date.add(date, 6, "day")) + ")";
        },
        css: function (date) {
          const week = parseInt(gantt.date.date_to_str("%W")(date), 10);
          return (week % 2 === 0) ? "week-even" : "week-odd";
        }
      },
      {
        unit: "day",
        step: 1,
        format: function (date) {
          return gantt.date.date_to_str("%D %d")(date); // Mon 01 Dec
          //return gantt.date.date_to_str("%D %d %M")(date); // Mon 01 Dec
        },
        css: function (date) {
          // same background as the week band above
          const week = parseInt(gantt.date.date_to_str("%W")(date), 10);
          return "day-cell " + ((week % 2 === 0) ? "week-even" : "week-odd");
        }
      }
    ];
    
    //mapping resource property and DayPlannings resource property
    gantt.config.resource_property = "resource_id";


    // -------- WEEKEND + HOLIDAY HIGHLIGHT --------
    var _dateFmt = gantt.date.date_to_str("%Y-%m-%d");
    gantt.templates.scale_cell_class = function (date) {
      var d = date.getDay();
      if (d === 0 || d === 6) return "weekend";
      if (_ganttHolidays[_dateFmt(date)]) return "holiday";
      return "";
    };
    gantt.templates.timeline_cell_class = function (item, date) {
      var d = date.getDay();
      if (d === 0 || d === 6) return "weekend";
      if (_ganttHolidays[_dateFmt(date)]) return "holiday";
      return "";
    };

    // -------- TASK TYPE CLASS (CSS hook) --------
    gantt.templates.task_class = function (start, end, task) {
      var cls = task.schedulingType || "";
      if (window.requestJobTaskSet && window.requestJobTaskSet[task.id]) {
        cls = (cls ? cls + " " : "") + "bc-task-bold";
      }
      // task.bold is set (codeunit 50613) for Job Tasks whose "Job Task Type" <> Posting -
      // i.e. group/heading rows, not real postable work. Render those as a thin baseline-style
      // bar (see .gantt_task_line.bc-baseline-bar in style.css) instead of a full task bar.
      // Job Task Type = Posting (the real, postable leaf tasks) gets a modestly slimmer,
      // less-rounded rectangular bar (see .gantt_task_line.bc-posting-thin-bar) - styled after
      // the request/assignment bars on the "Day Planning Sequence" panel - text and progress
      // fill are left untouched, only the box itself is resized.
      if (task.bold) {
        cls = (cls ? cls + " " : "") + "bc-baseline-bar";
      } else {
        cls = (cls ? cls + " " : "") + "bc-posting-thin-bar";
      }
      return cls;
    };

    // -------- PROGRESS TEXT ON TASK BAR --------
    gantt.templates.progress_text = function (start, end, task) {
      var p = task.progress || 0;
      var pct = Math.round(p * 100);
      return pct > 0 ? pct + "" : "";
    };

    // Normalize BC progress (0-100 → 0-1) and move color off task.color.
    // IMPORTANT: do NOT set task.color here.
    // When task.color is truthy, DHTMLX adds the gantt_task_inline_color CSS class and
    // sets --dhx-gantt-task-background as an inline style on the outer wrapper.
    // For project/parent tasks the auto_scheduling plugin creates TWO inner bars
    // (gantt_task_line_planned + gantt_task_line_actual), both with a .gantt_project
    // CSS class that re-declares --dhx-gantt-task-background → project-green.
    // That conflict produces the striped appearance.
    // Instead we store the color in task._bcColor and emit --bc-bar / --bc-prog
    // via task_style, which DHTMLX never touches.
    gantt.attachEvent("onTaskLoading", function (task) {
      if (typeof task.progress === "number" && task.progress > 1) {
        task.progress = Math.min(task.progress, 100) / 100;
      }
      // Use DHTMLX native task.color / task.progressColor.
      // task.color  → DHTMLX sets --dhx-gantt-task-background as inline style on the outer wrapper.
      // task.progressColor → DHTMLX sets style.backgroundColor directly on .gantt_task_progress.
      if (!task.color) {
        task.color = "#3b8ef0";
      }
      task.progressColor = _gtbProgressOverride || _darkenHex(task.color, 0.60);

      // Non-Posting Job Tasks render as a thin baseline-style reference bar (see task_class
      // above) - lock drag/resize/progress-drag so it visually and functionally reads as a
      // baseline, not an editable task bar.
      if (task.bold) {
        task.readonly = true;
      }

      // Full-calendar-day bar rendering - see _normalizeTaskBarDates() for why.
      // Applies to every task loaded from BC (leaf/Posting tasks and
      // Begin-Total/parent tasks alike - both come through this same event;
      // "Total"/"End-Total" task types are filtered out server-side and never
      // reach the Gantt at all, see GanttChartDataHandler.GetJobTasksAsJson).
      _normalizeTaskBarDates(task);

      return true;
    });

    // -------- PROGRESS BAR ON TASK BARS --------
    gantt.config.show_progress = true;

    // -------- WORK TIME --------
    // Keep work_time OFF so that `duration` is always calendar days (matching BC's Integer Duration field).  
    // With work_time=true, DHTMLX interprets duration as
    // working days, which stretches the bar length whenever a drag crosses weekends.
    gantt.config.work_time = false;
    gantt.config.min_column_width = 55;

        // -------- EDITORS --------
    var textEditor = { type: "text", map_to: "text" };
    var dateEditor = { type: "date", map_to: "start_date"};
    var durationEditor = { type: "number", map_to: "duration", min: 0 };
    var progressEditor = { type: "number", map_to: "progress", min: 0, max: 100 };
    var INDENT_PAD = 14; // pixels per indent step

    var constraintTypeEditor = {
      type: "select", map_to: "constraint_type", options: [
        { key: "asap", label: gantt.locale.labels.asap },
        { key: "alap", label: gantt.locale.labels.alap },
        { key: "snet", label: gantt.locale.labels.snet },
        { key: "snlt", label: gantt.locale.labels.snlt },
        { key: "fnet", label: gantt.locale.labels.fnet },
        { key: "fnlt", label: gantt.locale.labels.fnlt },
        { key: "mso", label: gantt.locale.labels.mso },
        { key: "mfo", label: gantt.locale.labels.mfo }
      ]
    };
    var constraintDateEditor = { type: "date", map_to: "constraint_date" };

    // -------- GRID SETTINGS --------
    gantt.config.grid_width = 250;
    gantt.config.grid_resize = true;
    // expand state is driven by the 'open' field on each task JSON sent from BC

    // -------- COLUMNS --------
    gantt.config.columns = [
      {
        name: "text", tree: true, resize: false, width: 250, editor: textEditor,
        label: '<span class="gantt-collapseall-icon" title="Collapse All">' +
          '<svg class="gca-svg gca-collapse" viewBox="0 0 24 24" width="17" height="17" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="M4 14h6v6M20 10h-6V4M14 10l7-7M10 14l-7 7"/></svg>' +
          '<svg class="gca-svg gca-expand" viewBox="0 0 24 24" width="17" height="17" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="M15 3h6v6M9 21H3v-6M21 3l-7 7M3 21l7-7"/></svg>' +
          '</span><span class="gantt-collapseall-label">' +
          (gantt.locale.labels.column_text || "Task name") + '</span>'
      },
      { name: "progress", label: "%", align: "center", resize: false, width: 60,
        editor: progressEditor,
          template: function (task) { var p = task.progress || 0; return Math.round(p * 100) + "%"; }
      },
      { name: "start_date", align: "center", resize: false, width: 150, editor: dateEditor },
      { name: "duration", align: "center", resize: false, width: 80, editor: durationEditor },
      {
        name: "constraint_type", align: "center", width: 110,
        template: function (task) { return gantt.locale.labels[gantt.getConstraintType(task)]; },
        resize: false, editor: constraintTypeEditor
      },
      {
        name: "constraint_date", align: "center", width: 120,
        template: function (task) {
          var ct = gantt.config.constraint_types;
          if (task.constraint_date && task.constraint_type !== ct.ASAP && task.constraint_type !== ct.ALAP) {
            return gantt.templates.task_date(task.constraint_date);
          }
          return "";
        },
        resize: false, editor: constraintDateEditor
      },
      { name: "schedulingType", label: "Task Type", resize: false, width: 90 },
      { name: "add", resize: false, width: 44 }
    ];

    // -------- COLLAPSE / EXPAND ALL (icon in the "Task name" grid header) --------
    gantt.attachEvent("onGridHeaderClick", function (columnName, e) {
      var target = e.target || e.srcElement;
      if (target && target.closest && target.closest(".gantt-collapseall-icon")) {
        ToggleCollapseExpandAll();
        return false;
      }
      return true;
    });

    gantt.attachEvent("onAfterTaskUpdate", function (id, task) {
      if (typeof task.progress === "number" && task.progress > 1) {
        task.progress = Math.max(0, Math.min(task.progress, 100)) / 100;
      }
    });

    gantt.templates.grid_row_class = function (start, end, task) {
      return task.bold ? "bc-row-bold" : "";
    };

    gantt.templates.tooltip_text = function(start, end, task) {
      // bcConstraintType/bcConstraintDate/bcMaxDuration come from the Job Task's own
      // "Constraint Type"/"Constraint Date"/"Max Duration" fields (tableext 50605) - the BC
      // business constraint, NOT dhtmlx's own constraint_type/constraint_date (that's a separate,
      // still-incomplete auto-scheduling feature - see codeunit_50616 - and must not be confused
      // with these).
      const constraintDate = _toGanttDate(task.bcConstraintDate);

      // task.end_date is DHTMLX's internal EXCLUSIVE end (start_date + duration days) - one
      // day past the task's actual last working day, needed for correct bar-width/duration math.
      // BC's "Planned End Date" is inclusive (e.g. a task spanning Aug 3 - Sep 7 has
      // PlannedEndDate = Sep 7, but DHTMLX's own task.end_date for that same task is Sep 8).
      // Subtract a day here so the tooltip's displayed Period matches BC, not DHTMLX's internal
      // model - display-only; never apply this adjustment to task.end_date itself.
      const displayEndDate = task.end_date ? gantt.date.add(task.end_date, -1, "day") : null;

      // Constraint rows are only meaningful once a value is set - suppress each row
      // individually rather than showing "-" placeholders for empty ones.
      const constraintRows = [];
      if (task.bcConstraintType) constraintRows.push(["Constraint", task.bcConstraintType]);
      if (constraintDate) constraintRows.push(["Constraint Date", gantt.templates.date_grid(constraintDate)]);
      if (task.bcMaxDuration) constraintRows.push(["Max Duration", `${task.bcMaxDuration} days`]);

      // "Job and Task" block styled the same as the shared standard-tooltip
      // convention in src/dhx/request_assignment/wrapper.js/style.css (title +
      // a real Job/Task table with code + description columns) instead of the
      // old plain "Job: X / Task: Y" bold text lines.
      const jobTaskNo = task.bcJobTaskNo || "-";
      const jobTaskDescription = _stripJobTaskNoPrefix(task.text, task.bcJobTaskNo) || "-";
      const jobDescription = _findRootAncestorTask(task)?.text || "-";

      return `
        <div class="standard-tooltip-context">
          <div class="standard-tooltip-context-title">Job and Task</div>
          <table class="standard-tooltip-table standard-tooltip-context-table">
            <tbody>
              <tr>
                <td>${task.bcJobNo || "-"}</td>
                <td>${jobDescription}</td>
              </tr>
              <tr>
                <td>${jobTaskNo || "-"}</td>
                <td>${jobTaskDescription}</td>
              </tr>
            </tbody>
          </table>
        </div>
        <table class="standard-tooltip-table standard-tooltip-context-table">
          <thead>
            <tr>
              <th></th>
              <th>Start</th>
              <th>End</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th>Period</th>
              <td>${task.start_date ? gantt.templates.date_grid(task.start_date) : "-"}</td>
              <td>${displayEndDate ? gantt.templates.date_grid(displayEndDate) : "-"}</td>
            </tr>
          </tbody>
        </table>
        ${constraintRows.length ? `
        <table class="standard-tooltip-table standard-tooltip-constraint-table">
          <tbody>
            ${constraintRows.map(([label, value]) => `
              <tr>
                <th>${label}</th>
                <td>${value}</td>
              </tr>
            `).join("")}
          </tbody>
        </table>` : ""}
      `;
    };

    // Task.text is built AL-side as "<Job Task No.> - <Description>" for posting
    // tasks (see codeunit 50613's ReqJson 'text' field) - strip that prefix back
    // off so the tooltip table can show the No. and Description in separate
    // columns instead of one concatenated string.
    function _stripJobTaskNoPrefix(text, jobTaskNo) {
      if (!text) return "";
      const prefix = jobTaskNo ? jobTaskNo + " - " : null;
      return prefix && text.indexOf(prefix) === 0 ? text.slice(prefix.length) : text;
    }

    // Walks up task.parent to the top-level row for this Job (there is no
    // separate "Job" record/description exposed to this add-in - the top-level
    // grid row IS the Job, per codeunit 50613's tree) so its own text can stand
    // in as the Job description, same as page 50710's "Job and Task" table.
    function _findRootAncestorTask(task) {
      try {
        let current = task;
        let guard = 0;
        while (current && gantt.isTaskExists(current.parent) && guard < 50) {
          current = gantt.getTask(current.parent);
          guard++;
        }
        return current || null;
      } catch (e) {
        return null;
      }
    }



    // -------- LIGHTBOX --------
    gantt.config.lightbox.sections = [
      { name: "description", height: 38, map_to: "text", type: "textarea", focus: true },
      { name: "constraint", type: "constraint" },
      {
        name: "schedulingType",
        height: 22,
        map_to: "schedulingType",
        type: "select",
        options: [
          { key: "fixed_duration", label: "Fixed Duration" },
          { key: "fixed_units", label: "Fixed Units" },
          { key: "fixed_work", label: "Fixed Work" }
        ]
      },
      { name: "time", type: "duration", map_to: "auto" }
    ];
    gantt.config.lightbox.project_sections = gantt.config.lightbox.sections;

    // Server list (used by constraint/lightbox in some setups)
    gantt.serverList("schedulingTypes", [
      { key: "fixed_duration", label: "Fixed Duration" },
      { key: "fixed_units", label: "Fixed Units" },
      { key: "fixed_work", label: "Fixed Work" }
    ]);


    // -------- CONTEXT MENU (right-click) --------
    (function injectContextMenuCSS() {
      var s = document.createElement("style");
      s.textContent = [
        "body.gantt-ctx-open .gantt_tooltip, body.gantt-ctx-open #bc_DayPlanning_tooltip{ display:none !important; }",
        ".gantt-ctx-menu{",
        "  position:fixed;z-index:99999;",
        "  background:#fff;border:1px solid #d0d0d0;",
        "  border-radius:6px;box-shadow:0 4px 16px rgba(0,0,0,.18);",
        "  min-width:170px;padding:4px 0;font:13px/1.4 Segoe UI,sans-serif;",
        "  user-select:none;",
        "}",
        ".gantt-ctx-menu .ctx-item{",
        "  display:flex;align-items:center;gap:10px;",
        "  padding:8px 18px;cursor:pointer;color:#222;",
        "  transition:background .12s;",
        "}",
        ".gantt-ctx-menu .ctx-item:hover{ background:#f0f4ff; color:#1a56db; }",
        ".gantt-ctx-menu .ctx-item.ctx-cancel{ color:#888; }",
        ".gantt-ctx-menu .ctx-item.ctx-cancel:hover{ background:#fafafa; color:#555; }",
        ".gantt-ctx-menu .ctx-sep{",
        "  height:1px;background:#eee;margin:4px 0;",
        "}",
        ".gantt-ctx-menu .ctx-icon{ font-size:15px; width:18px; text-align:center; }"
      ].join("\n");
      document.head.appendChild(s);
    })();

    // Helper: build & show context menu at (x,y) for task id
    window._ganttCtxTaskId = null;
    function _showContextMenu(x, y, taskId) {
      _hideContextMenu();
      _hideAllTooltips();
      document.body.classList.add("gantt-ctx-open");
      window._ganttCtxTaskId = taskId;

      var menu = document.createElement("div");
      menu.id = "gantt-ctx-menu";
      menu.className = "gantt-ctx-menu";

      var items = [
        { label: "View",                 icon: '<img src="'+Microsoft.Dynamics.NAV.GetImageResource('images/View.png')+'" style="width:18px;height:18px;vertical-align:middle;">', cls: "ctx-open-task" },
        { label: "Summary",              icon: "&#x1F4C4;", cls: "ctx-show-summary" },
        window._resPanelVisible
          ? { label: "Hide Resource Panel", icon: "&#x1F465;", cls: "ctx-hide-resources" }
          : { label: "Show Resource Panel", icon: "&#x1F465;", cls: "ctx-show-resources" },
        { sep: true },
        { label: "Day Planning",        icon: '<img src="'+Microsoft.Dynamics.NAV.GetImageResource('images/Day_Planning.png')+'" style="width:18px;height:18px;vertical-align:middle;">', cls: "ctx-open-DayPlanning" },
        { label: "Task Scheduler",  icon: "&#x1F4C5;", cls: "ctx-open-DayPlanningvisual" },
        { label: "Sequence",             icon: '<img src="'+Microsoft.Dynamics.NAV.GetImageResource('images/Sequence.png')+'" style="width:18px;height:18px;vertical-align:middle;">', cls: "ctx-open-sequence" },
        { label: "Assignment Board",     icon: '<img src="'+Microsoft.Dynamics.NAV.GetImageResource('images/AssignmentBoard.png')+'" style="width:18px;height:18px;vertical-align:middle;">', cls: "ctx-open-assignment" },
        { sep: true },
        { label: "Add Filter",           icon: '<img src="'+Microsoft.Dynamics.NAV.GetImageResource('images/filter_image.png')+'" style="width:20px;height:20px;vertical-align:middle;">', cls: "ctx-add-filter" },
        { sep: true },
        { label: "Cancel",               icon: "&#x2715;",  cls: "ctx-cancel" }
      ];

      items.forEach(function(item) {
        if (item.sep) {
          var sep = document.createElement("div");
          sep.className = "ctx-sep";
          menu.appendChild(sep);
          return;
        }
        var el = document.createElement("div");
        el.className = "ctx-item " + item.cls;
        el.innerHTML = '<span class="ctx-icon">' + item.icon + '</span>' + item.label;
        el.addEventListener("mousedown", function(e) { e.stopPropagation(); });
        el.addEventListener("click", function() {
          _hideContextMenu();
          if (item.cls === "ctx-show-summary") _ctxShowSummary(taskId);
          if (item.cls === "ctx-show-resources") _ctxShowResources(taskId);
          if (item.cls === "ctx-hide-resources") Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OnHideResourcePanel", []);
          if (item.cls === "ctx-open-task")      _ctxOpenTask(taskId);
          if (item.cls === "ctx-open-DayPlanning")   _ctxOpenDayPlanning(taskId);
          if (item.cls === "ctx-open-DayPlanningvisual")   _ctxOpenDayPlanningVisual(taskId);
          if (item.cls === "ctx-open-sequence")   _ctxOpenTaskBoard("Sequence", taskId);
          if (item.cls === "ctx-open-assignment") _ctxOpenTaskBoard("Assignment", taskId);
          if (item.cls === "ctx-add-filter")     _ctxAddFilter(taskId);
          // cancel: just close
        });
        menu.appendChild(el);
      });

      document.body.appendChild(menu);

      // Position: keep within viewport
      var vw = window.innerWidth, vh = window.innerHeight;
      var mw = menu.offsetWidth || 180, mh = menu.offsetHeight || 140;
      menu.style.left = (x + mw > vw ? vw - mw - 6 : x) + "px";
      menu.style.top  = (y + mh > vh ? vh - mh - 6 : y) + "px";
    }

    function _hideContextMenu() {
      var old = document.getElementById("gantt-ctx-menu");
      if (old) old.parentNode.removeChild(old);
      document.body.classList.remove("gantt-ctx-open");
      window._ganttCtxTaskId = null;
    }

    // Close on any outside click
    document.addEventListener("mousedown", function(e) {
      var menu = document.getElementById("gantt-ctx-menu");
      if (menu && !menu.contains(e.target)) _hideContextMenu();
    }, true);

    // Close as soon as the cursor moves outside the menu (same mechanism as barchart_weekly/daily)
    document.addEventListener("mousemove", function(e) {
      var menu = document.getElementById("gantt-ctx-menu");
      if (!menu) return;
      var r = menu.getBoundingClientRect();
      if (e.clientX < r.left - 2 || e.clientX > r.right + 2 || e.clientY < r.top - 2 || e.clientY > r.bottom + 2) _hideContextMenu();
    });

    // Close on scroll / Escape
    document.addEventListener("keydown", function(e) {
      if (e.key === "Escape") _hideContextMenu();
    }, true);

    // Open Task — same logic as dblclick
    function _ctxOpenTask(id) {
      try {
        var task = gantt.getTask(id);
        var eventData = {
          id: id,
          text: task.text,
          start_date: task.start_date,
          end_date: task.end_date,
          parent: task.parent,
          schedulingType: task.schedulingType,
          constraint_type: task.constraint_type,
          constraint_date: task.constraint_date,
          bcRecordId: task.bcRecordId,
          bcTableNo: task.bcTableNo,
          bcDocumentNo: task.bcDocumentNo
        };
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("onTaskDblClick", [
          String(id),
          JSON.stringify(eventData)
        ]);
      } catch (e) {
        console.error("_ctxOpenTask failed:", e);
      }
    }

    // Show Summary — open summary panel for this task
    function _ctxShowSummary(id) {
      try {
        var fmt = gantt.date.date_to_str("%Y-%m-%d");
        var task = gantt.getTask(id);
        var periodFrom = task && task.start_date ? fmt(task.start_date) : "";
        // task.end_date is DHTMLX's internal EXCLUSIVE end - subtract a day so this matches
        // BC's inclusive Planned End Date, same as gantt.templates.tooltip_text above.
        var periodTo   = task && task.end_date   ? fmt(gantt.date.add(task.end_date, -1, "day")) : "";

        // Collect direct children of this task
        var children = [];
        gantt.eachTask(function(child) {
          children.push({
            id: String(child.id),
            text: child.text || "",
            bcJobNo: child.bcJobNo || "",
            bcJobTaskNo: child.bcJobTaskNo || "",
            start_date: child.start_date ? fmt(child.start_date) : "",
            end_date: child.end_date ? fmt(child.end_date) : ""
          });
        }, id);
        var childrenJson = JSON.stringify(children);

        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OnShowSummaryForTask", [ String(id), childrenJson, periodFrom, periodTo ]);
      } catch (e) {
        console.error("_ctxShowSummary failed:", e);
      }
    }

    // Show Resources — open resource panel filtered to this task's Day Planning resources
    function _ctxShowResources(id) {
      if (!_resourcePanelInvokeStart()) return;
      try {
        var fmt = gantt.date.date_to_str("%Y-%m-%d");
        var task = gantt.getTask(id);
        var periodFrom = task && task.start_date ? fmt(task.start_date) : "";
        // task.end_date is DHTMLX's internal EXCLUSIVE end - subtract a day so this matches
        // BC's inclusive Planned End Date, same as gantt.templates.tooltip_text above.
        var periodTo   = task && task.end_date   ? fmt(gantt.date.add(task.end_date, -1, "day")) : "";

        // Collect direct children of this task
        var children = [];
        gantt.eachTask(function(child) {
          children.push({
            id: String(child.id),
            text: child.text || "",
            bcJobNo: child.bcJobNo || "",
            bcJobTaskNo: child.bcJobTaskNo || "",
            start_date: child.start_date ? fmt(child.start_date) : "",
            end_date: child.end_date ? fmt(child.end_date) : ""
          });
        }, id);
        var childrenJson = JSON.stringify(children);

        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod(
          "OnShowResourcesForTask",
          [ String(id), childrenJson, periodFrom, periodTo ],
          false,
          _resourcePanelInvokeEnd,
          function (e) {
            console.error("OnShowResourcesForTask failed:", e);
            _resourcePanelInvokeEnd();
          }
        );
      } catch (e) {
        console.error("_ctxShowResources failed:", e);
        _resourcePanelInvokeEnd();
      }
    }

    // Open DayPlanning — BC event for day-task card
    function _ctxOpenDayPlanning(id) {
      try {
        var task = gantt.getTask(id);
        var eventData = {
          id: id,
          bcJobNo: task.bcJobNo || "",
          bcJobTaskNo: task.bcJobTaskNo || "",
          bcRecordId: task.bcRecordId || "",
          bcTableNo: task.bcTableNo || "",
          bcDocumentNo: task.bcDocumentNo || ""
        };
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("onOpenDayPlanning", [
          String(id),
          JSON.stringify(eventData)
        ]);
      } catch (e) {
        console.error("_ctxOpenDayPlanning failed:", e);
      }
    }

    // Sequence / Assignment Board — same pages as the Project Tasks list actions
    function _ctxOpenTaskBoard(kind, id) {
      try {
        var task = gantt.getTask(id);
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OnOpenTaskBoard", [
          kind, String(task.bcJobNo || ""), String(task.bcJobTaskNo || "")
        ]);
      } catch (e) {
        console.error("_ctxOpenTaskBoard failed:", e);
      }
    }

        // Open DayPlanning — BC event for day-task card
    function _ctxOpenDayPlanningVisual(id) {
      try {
        var task = gantt.getTask(id);
        var eventData = {
          id: id,
          bcJobNo: task.bcJobNo || "",
          bcJobTaskNo: task.bcJobTaskNo || "",
          bcRecordId: task.bcRecordId || "",
          bcTableNo: task.bcTableNo || "",
          bcDocumentNo: task.bcDocumentNo || ""
        };
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("onOpenDayPlanningVisual", [
          String(id),
          JSON.stringify(eventData)
        ]);
      } catch (e) {
        console.error("_ctxOpenDayPlanningVisual failed:", e);
      }
    }
    // Add Filter — unlike the grid header's (funnel) filter button (which opens a dialog for
    // the user to type a Job No./Job Task No. - OnGanttFilterIconClick), the right-clicked row
    // already IS a specific Job/Job Task, so this applies that row's own bcJobNo/bcJobTaskNo
    // directly, with no dialog in between.
    // When the right-clicked row is a summary/parent task (e.g. "Work Order Linked Tasks"),
    // filtering to just its own Job Task No. would hide every child task under it. Instead,
    // scope the filter to the whole subtree: min..max Job Task No. across the clicked row and
    // all of its descendants, sent as a BC filter-range expression (JobTaskFilter is applied
    // via SetFilter, not SetRange, so "1050..1100" works the same as a single exact value).
    function _ctxAddFilter(id) {
      try {
        var task = gantt.getTask(id);
        var jobTaskNo = (task && task.bcJobTaskNo) || "";
        if (gantt.hasChild(id)) {
          var minNo = jobTaskNo, maxNo = jobTaskNo;
          gantt.eachTask(function(child) {
            var no = child.bcJobTaskNo || "";
            if (!no) return;
            if (minNo === "" || no < minNo) minNo = no;
            if (maxNo === "" || no > maxNo) maxNo = no;
          }, id);
          jobTaskNo = (minNo === maxNo) ? minNo : (minNo + ".." + maxNo);
        }
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OnGanttContextAddFilter", [
          String((task && task.bcJobNo) || ""),
          jobTaskNo
        ]);
      } catch (e) {
        console.error("_ctxAddFilter failed:", e);
      }
    }

    // Attach right-click event
    gantt.attachEvent("onContextMenu", function(id, linkId, e) {
      if (!id) return false; // no task clicked — let browser default
      e.preventDefault();
      _showContextMenu(e.clientX, e.clientY, id);
      return true;
    });

    // -------- TASK BAR LEFT-CLICK → Show Job Resources --------
    gantt.attachEvent("onTaskClick", function(id, e) {
      if (_dragInProgress) return true; // ignore click that settles after a drag

      var el = e.target;
      // Ignore clicks on the progress drag handle
      if (el && el.classList && el.classList.contains("gantt_task_progress_drag")) return true;

      // Walk up from the click target to see if it lands on a task bar (.gantt_task_line)
      var onBar = false;
      while (el) {
        if (el.classList && el.classList.contains("gantt_task_line")) { onBar = true; break; }
        // Stop if we reach the grid side — that's a row click, not a bar click
        if (el.classList && (el.classList.contains("gantt_grid_data") || el.classList.contains("gantt_grid"))) break;
        el = el.parentElement;
      }
      if (!onBar) return true;

      // Remember this as the "last clicked task bar" so a subsequent full reload can
      // re-anchor the view on it (see RenderGantt()/_restoreTaskFocusAfterReload()).
      // Only recorded for real bar clicks (onBar === true), never grid-row clicks.
      _lastClickedTaskId = id;
      console.log("[TaskFocus] Recorded last clicked task:", id);

      _ctxShowResources(id);
      return true;
    });

    // -------- LINK HOVER TOOLTIP --------
    // NOTE: onGanttReady fires once, when gantt.init() finishes (this whole block lives
    // inside BOOT(), which the file's own header comment documents as "runs once"). It is
    // NOT a per-reload "view has settled" signal, so it is NOT used as the trigger for
    // restoring task focus after a data refresh - RenderGantt() (which AL calls explicitly
    // as the last step of every refresh cycle) is the reliable per-reload settle point and
    // is used instead. See _restoreTaskFocusAfterReload() below.
    gantt.attachEvent("onGanttReady", function() {
      var _currentLinkId = null;
      var _currentLinkHtml = "";

      gantt.$root.addEventListener("mouseover", function(e) {
        // link_id attribute lives on .gantt_task_link (the outer container)
        var linkEl = e.target.closest ? e.target.closest(".gantt_task_link") : null;
        if (!linkEl) {
          if (_currentLinkId) { _currentLinkId = null; _hideCustomTooltip(); }
          return;
        }

        var linkId = linkEl.getAttribute("link_id");
        if (!linkId || !gantt.isLinkExists(linkId)) return;
        if (linkId === _currentLinkId) return; // already showing for this link

        _currentLinkId = linkId;
        var link = gantt.getLink(linkId);
        var sourceTask = gantt.isTaskExists(link.source) ? gantt.getTask(link.source) : null;
        var targetTask = gantt.isTaskExists(link.target) ? gantt.getTask(link.target) : null;

        var typeMap = {
          "0": "Finish \u2192 Start",
          "1": "Start \u2192 Start",
          "2": "Finish \u2192 Finish",
          "3": "Start \u2192 Finish"
        };
        var typeLabel = typeMap[String(link.type)] || ("Type " + link.type);

        _currentLinkHtml =
          "<b>Dependency</b>" +
          "<hr style='margin:4px 0;border:none;border-top:1px solid #555'/>" +
          "From: <b>" + (sourceTask ? sourceTask.text : link.source) + "</b><br/>" +
          "To: &nbsp;&nbsp;&nbsp;<b>" + (targetTask ? targetTask.text : link.target) + "</b><br/>" +
          "Type: " + typeLabel;
        if (link.lag) _currentLinkHtml += "<br/>Lag: " + link.lag + " day(s)";

        _showCustomTooltip(e, _currentLinkHtml);
      }, true);

      gantt.$root.addEventListener("mousemove", function(e) {
        if (!_currentLinkId) return;
        var linkEl = e.target.closest ? e.target.closest(".gantt_task_link") : null;
        if (linkEl) {
          _showCustomTooltip(e, _currentLinkHtml); // reposition tooltip with cursor
        } else {
          _currentLinkId = null;
          _hideCustomTooltip();
        }
      }, true);

      // mouseleave on the gantt root clears any dangling tooltip
      gantt.$root.addEventListener("mouseleave", function() {
        _currentLinkId = null;
        _hideCustomTooltip();
      }, true);
    });

    gantt.attachEvent("onTaskDblClick", function (id, ev) {
      try {
        var task = gantt.getTask(id);
        var eventData = {
          id: id,
          text: task.text,
          start_date: task.start_date,
          end_date: task.end_date,
          parent: task.parent,
          schedulingType: task.schedulingType,
          constraint_type: task.constraint_type,
          constraint_date: task.constraint_date,
          // Your BC binding fields if present:
          bcRecordId: task.bcRecordId,
          bcTableNo: task.bcTableNo,
          bcDocumentNo: task.bcDocumentNo
        };

        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("onTaskDblClick", [
          String(id),
          JSON.stringify(eventData)
        ]);
      } catch (e) {
        console.error("onTaskDblClick failed:", e);
      }
      return false; // keep blocking lightbox if you want
    });

    // "+" in the grid: open BC's Opti Job Task Card on a new Job Task instead of the DHTMLX lightbox.
    // Returning false from onTaskCreated cancels the add, so no task is created client-side;
    // BC reloads the data after the card is saved.
    gantt.attachEvent("onTaskCreated", function (task) {
      try {
        var p = task.parent && gantt.isTaskExists(task.parent) ? gantt.getTask(task.parent) : null;
        // Job No. follows the row whose "+" was clicked (its bcJobNo, else the "JobNo|TaskNo" id)
        var jobNo = (p && (p.bcJobNo || String(p.id).split("|")[0])) || "";
        var taskNo = (p && (p.bcJobTaskNo || String(p.id).split("|")[1])) || "";
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("onAddTask", [String(jobNo), String(taskNo)]);
      } catch (e) {
        console.error("onAddTask failed:", e);
      }
      return false;
    });

    // -------- EVENTS (BC callback) --------
    // _dragInProgress is true from the moment onAfterTaskDrag fires until a
    // short timeout clears it. This suppresses ALL onAfterTaskUpdate calls
    // that originate from the drag itself OR from auto-scheduling cascades
    // (dependent tasks with different IDs that would otherwise each open
    // their own BC popup).
    var _dragInProgress = false;

    // _reloadInProgress is true while LoadProjectData is running a gantt.silent()
    // reload. gantt.silent() defers events and flushes them synchronously when
    // the block exits, which can fire onAfterTaskUpdate for every reloaded task
    // (even though the data came from BC, not from a user edit). Without this
    // guard, each of those phantom updates would re-open the period-sync popup.
    var _reloadInProgress = false;

    // ── Drag: redraw request overlay bars in real-time as the task moves ─────
    gantt.attachEvent("onTaskDrag", function (id, mode, task, original) {
      _renderRequestBars();
      return true;
    });

    // ── Drag: send OnJobTaskUpdated exactly once per drag operation ──────────
    gantt.attachEvent("onAfterTaskDrag", function (id, mode, e) {
      var task = gantt.getTask(id);
      // Block ALL onAfterTaskUpdate calls while drag + auto-scheduling settle.
      _dragInProgress = true;
      setTimeout(function () { _dragInProgress = false; }, 300);

      // Re-apply the same full-calendar-day normalization used at initial load
      // (onTaskLoading, above). DHTMLX's own drag-snapping
      // (gantt.config.round_dnd_dates, on by default) resnaps start_date/
      // end_date to the target day's midnight after every drag/resize, which
      // would otherwise re-introduce the "stops at the start of the day" look
      // for whichever edge the user just dragged. gantt.refreshTask (NOT
      // updateTask) repaints using the corrected in-memory dates without
      // re-firing onAfterTaskUpdate/the DataProcessor - it must not trigger a
      // second BC round-trip for what is purely a visual correction.
      _normalizeTaskBarDates(task);
      gantt.refreshTask(id);

      // Redraw overlay bars to their final position after the drag snaps
      _renderRequestBars();
      try {
        var fmt = gantt.date.date_to_str(gantt.config.date_format);
        var payload = {
          id: String(id),
          bcJobNo: task.bcJobNo || "",
          bcJobTaskNo: task.bcJobTaskNo || "",
          text: task.text || "",
          start_date: task.start_date ? fmt(task.start_date) : null,
          end_date: task.end_date ? fmt(task.end_date) : null,
          duration: task.duration || 0,
          schedulingType: task.schedulingType || "",
          constraint_type: task.constraint_type || "",
          constraint_date: task.constraint_date ? fmt(task.constraint_date) : null
        };
        debugger;
        if (!skipTrigger_OnJobTaskUpdated)
        { 
            Microsoft.Dynamics.NAV.InvokeExtensibilityMethod(
              "OnJobTaskUpdated",
              [ JSON.stringify(payload) ]
            );
        } else {
          skipTrigger_OnJobTaskUpdated = false; // reset for next time
        }
      } catch (e) { /* ignore */ }
      return true;
    });

    // ── Non-drag saves (lightbox, inline edit) ────────────────────────────────
    gantt.attachEvent("onAfterTaskUpdate", function (id, task) {
      // Suppress updates from a drag cascade OR from a BC-triggered reload.
      if (_dragInProgress || _reloadInProgress) return;

      // Same full-calendar-day re-normalization as onAfterTaskDrag above -
      // the lightbox/inline-edit save path (duration editor, date editor,
      // etc.) can also leave start_date/end_date time-of-day reset to
      // midnight. gantt.refreshTask repaints without re-firing this same
      // event (avoids recursing into another BC round-trip).
      _normalizeTaskBarDates(task);
      gantt.refreshTask(id);

      try {
        var fmt = gantt.date.date_to_str(gantt.config.date_format);

        var payload = {
          id: String(id),

          // ✅ BC bindings
          bcJobNo: task.bcJobNo || "",
          bcJobTaskNo: task.bcJobTaskNo || "",

          // Planning fields
          text: task.text || "",
          start_date: task.start_date ? fmt(task.start_date) : null,
          end_date: task.end_date ? fmt(task.end_date) : null,
          duration: task.duration || 0,
          schedulingType: task.schedulingType || "",

          constraint_type: task.constraint_type || "",
          constraint_date: task.constraint_date ? fmt(task.constraint_date) : null
        };
        debugger;
        if (!skipTrigger_OnJobTaskUpdated)
        {
            Microsoft.Dynamics.NAV.InvokeExtensibilityMethod(
              "OnJobTaskUpdated",
              [ JSON.stringify(payload) ]
            );
        } else {
          skipTrigger_OnJobTaskUpdated = false; // reset for next time
        }
      } catch (e) {
        // ignore if not wired yet
      }
    });

    // ── Auto-scheduling: re-apply start_date pinning to recalculated tasks ──
    // The auto_scheduling plugin (enabled above via gantt.plugins({auto_scheduling:true})
    // and configured in LoadProject() with apply_constraints/project_constraint)
    // recomputes start_date/end_date for any task driven by a constraint
    // (SNET/SNLT/FNET/FNLT/...) or a dependency link - independently of, and
    // AFTER, the onTaskLoading/onAfterTaskDrag/onAfterTaskUpdate normalization
    // passes above. Confirmed by reading the bundled engine source
    // (src/dhx/dhtmlxgantt.js): both of its internal scheduling code paths
    // (applyProjectPlan() and iterateTasks()) do
    //   a.start_date = c; a.end_date = e.calculateEndDate(a);
    // directly on the task object BEFORE firing their events.
    // NOTE (post-fix): _normalizeTaskBarDates() no longer touches end_date at
    // all (see its doc comment - the engine's raw exclusive end_date already
    // renders correctly; the old 23:59:59.999 stamp was the actual source of
    // a one-day rendering overshoot). So this handler's only remaining job is
    // to re-pin start_date to 00:00:00.000 for any task the auto-scheduler
    // touched, guarding against constraint/lag math leaving a sub-day time
    // component on start_date after a recalculation pass. Still worth
    // keeping for that reason.
    //
    // onAfterAutoSchedule fires once per full recalculation pass with the
    // signature (sourceTaskIds, updatedTaskIds) - updatedTaskIds is the array
    // of task ids the algorithm actually changed the dates of. Confirmed
    // directly in src/dhx/dhtmlxgantt.js: applyProjectPlan()/iterateTasks()
    // build and return exactly this id array (pushing a.id/task.id whenever
    // they change a task's start_date), and that same array is what gets
    // passed as callEvent("onAfterAutoSchedule", [n, <thatArray>])'s 2nd
    // argument in every code path that fires the event.
    gantt.attachEvent("onAfterAutoSchedule", function (sourceTaskIds, updatedTaskIds) {
      if (!updatedTaskIds || !updatedTaskIds.length) return true;
      updatedTaskIds.forEach(function (id) {
        if (!gantt.isTaskExists(id)) return;
        var task = gantt.getTask(id);
        _normalizeTaskBarDates(task);
        gantt.refreshTask(id);
      });
      return true;
    });

    // -------- LINK EVENTS (BC callback) --------
    gantt.attachEvent("onAfterLinkAdd", function (id, link) {
      try {
        var payload = {
          id:     String(id),
          source: String(link.source || ""),
          target: String(link.target || ""),
          type:   String(link.type   || "0"),
          lag:    Number(link.lag    || 0)
        };
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod(
          "OnLinkCreated",
          [ JSON.stringify(payload) ]
        );
      } catch (e) {
        console.error("OnLinkCreated callback failed:", e);
      }
    });

    gantt.attachEvent("onAfterLinkDelete", function (id, link) {
      try {
        var payload = {
          id:     String(id),
          source: String(link.source || ""),
          target: String(link.target || ""),
          type:   String(link.type   || "0"),
          lag:    Number(link.lag    || 0)
        };
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod(
          "OnLinkDeleted",
          [ JSON.stringify(payload) ]
        );
      } catch (e) {
        console.error("OnLinkDeleted callback failed:", e);
      }
    });

    // Datastores
    resourcesStore = gantt.createDatastore({
      name: "resources",
      initItem: function (item) { item.id = item.key || gantt.uid(); return item; }
    });

    // DayPlannings datastore (your BC Day Plannings table)
    DayPlanningsStore = gantt.createDatastore({
      name: "DayPlannings",
      initItem: function (item) {
        // unique key for upsert: JobNo|JobTaskNo|WorkDate|ResourceNo
        item.id = item.id || item.key || gantt.uid();
        return item;
      }
    });

    // Note: Resource refresh is handled explicitly by BC, not by auto-events

    // Note: Layout will be created dynamically in RecreateGanttLayout()

    // Resource CSS
    (function injectResourceCSS() {
      var css = ""
        + ".gantt_resource_marker{ border-radius:4px; color:#fff; }"
        + ".gantt_resource_marker_ok{ background:#21b36c; }"
        + ".gantt_resource_marker_overtime{ background:#e74c3c; }"
        + ".gantt_resource_marker_outfilter{ background:transparent !important; color:#666; }"
        + ".gantt_resource_marker_request{ background:#909090 !important; border:1px solid #666 !important; opacity:0.9; }"
        /* ── Panel header: standard BC list-header colors (rgb(246,247,248) bg /
           #666 text, matched live off a standard BC list page's column header row) ── */
        + ".gantt_grid_scale { background:#f6f7f8 !important; }"
        + ".gantt_grid_head_cell { color:#666666 !important; font-weight:600 !important; border-color:#e1e1e1 !important; }"
        + ".gantt_grid_head_cell .gantt_grid_head_add { color:#666666 !important; }"
        /* resource panel header */
        + ".gantt_resource_grid .gantt_grid_scale { background:#f6f7f8 !important; }"
        + ".gantt_resource_grid .gantt_grid_head_cell { color:#666666 !important; font-weight:600 !important; border-color:#e1e1e1 !important; }"
        /* ── Resource filter info icon ── */
        + ".res-filter-icon { display:inline-block; margin-left:5px; cursor:pointer; font-size:13px; color:#adf; opacity:0.85; vertical-align:middle; }"
        + ".res-filter-icon:hover { opacity:1; }"
        /* ── Fixed body-level tooltip (never clipped by overflow:hidden). Background/font colour
           sourced from codeunit 50609's GetTooltipBackgroundColor/GetTooltipFontColor via
           SetTooltipColors below (document.documentElement custom properties) - the literal
           #1a1a2e/#e0e0e0 fallbacks only apply before SetTooltipColors has run once. ── */
        + "#res-filter-tooltip-popup { display:none; position:fixed; background:var(--tooltip-bg-color, #1a1a2e); color:var(--tooltip-font-color, #e0e0e0); border:1px solid #4a6fa5; border-radius:5px; padding:8px 12px; font-size:12px; font-weight:normal; white-space:nowrap; z-index:999999; box-shadow:0 3px 10px rgba(0,0,0,0.5); min-width:180px; pointer-events:none; }"
        /* ── Main grid Job/Job Task filter icon (in the "Task name" column header, after the collapse/expand-all icon) ── */
        + ".gnt-filter-toolbar-host { display:flex !important; align-items:center; }"
        + "#gnt-filter-tooltip-popup { display:none; position:fixed; background:var(--tooltip-bg-color, #1a1a2e); color:var(--tooltip-font-color, #e0e0e0); border:1px solid #4a6fa5; border-radius:5px; padding:8px 12px; font-size:12px; font-weight:normal; white-space:nowrap; z-index:999999; box-shadow:0 3px 10px rgba(0,0,0,0.5); min-width:180px; pointer-events:none; }";
      var s = document.createElement("style");
      s.textContent = css;
      document.head.appendChild(s);
    })();

    // -------- BAR AND PROGRESS STYLING --------
    // DHTMLX native rendering:
    //   task.color      → DHTMLX sets --dhx-gantt-task-background as inline style on the outer wrapper div.
    //   task.progressColor → DHTMLX calls el.style.backgroundColor = task.progressColor directly.
    //
    // Problem with project/parent tasks (auto_scheduling plugin):
    //   DHTMLX renders TWO inner divs inside the outer wrapper:
    //     .gantt_task_line_planned  (5px bracket bar)
    //     .gantt_task_line_actual   (8px bar, opacity 0.3)
    //   Both have the .gantt_project CSS class which RE-DECLARES
    //   --dhx-gantt-task-background: var(--dhx-gantt-project-background) [green]
    //   on the inner element itself → overrides inheritance from parent → stripes.
    //
    // Fix: force .gantt_task_line_actual to inherit the custom property from its
    //   parent (where DHTMLX already set it via inline style from task.color).
    //   CSS !important on custom properties works in all modern browsers.
    (function injectBarCSS() {
      var s = document.createElement("style");
      s.textContent = [
        /* ── Project/parent task solid-bar fix ─────────────────────────────── */
        /* Hide the thin 5px bracket bar */
        ".gantt_task_line_planned { display: none !important; }",

        /* Make the actual bar full-height, fully opaque, and inherit the color
           the outer wrapper already has set as inline style via task.color */
        ".gantt_task_line.gantt_task_line_actual {",
        "  opacity: 1 !important;",
        "  top: 0 !important;",
        "  height: 100% !important;",
        "  --dhx-gantt-task-background: inherit !important;",
        "}",

        /* ── Progress fill cosmetics ────────────────────────────────────────── */
        /* task.progressColor is applied by DHTMLX via el.style.backgroundColor */
        /* Thin white separator at progress boundary */
        ".gantt_task_progress { border-right: 2px solid rgba(255,255,255,0.55); box-sizing: border-box; }",

        /* Clip fill inside bar corners */
        ".gantt_task_progress_wrapper { overflow: hidden; border-radius: inherit; height: 100%; }",

        /* Drag handle */
        ".gantt_task_progress_drag { background: rgba(255,255,255,0.90); width: 6px; border-radius: 2px; bottom: 4px; margin-left: -3px; box-shadow: 0 0 3px rgba(0,0,0,0.45); }"
      ].join("\n");
      document.head.appendChild(s);
    })();

    // ✅ ENGINE INIT (once) - layout will be set dynamically
    // Initial layout with resource panel visible
    RecreateGanttLayout(true);
    gantt.init("gantt_here");

    // ── Placeholder-date bar: injected directly into $task_data on every render ──────────────────
    // (addTaskLayer wrapper approach was unreliable; direct DOM injection is simpler and guaranteed)
    // NOTE: _renderRequestBars() is called from onGanttRender below

    // Apply queued column settings if AL called too early
    if (_queuedColumnArgs) {
      _applyColumnSettings(_queuedColumnArgs);
      _queuedColumnArgs = null;
    }
    
    console.log("tooltip ext:", gantt.ext && (gantt.ext.tooltip || gantt.ext.tooltips));
    
    //InstallDayPlanningLayer();   // ✅ install once
    //InstallDayPlanningEvents(); // ✅ install once //ah: the function is hide, see on top lines
    InstallResourceMarkerCustomTooltipsForDayPlannings(); // ✅ install once
    InstallResourceGridDblClick(); // ✅ install once
    InstallResourceNameHoverTooltip(); // ✅ install once
    InstallResourceGridContextMenu(); // ✅ install once
    _installGanttFilterToolbarWatcher(); // ✅ install once

    // ✅ Update resource panel header tooltip + Request bar overlays after every render
    gantt.attachEvent("onGanttRender", function() {
      _updateResourceHeaderTooltip();
      _updateGanttFilterToolbar();
      _renderRequestBars();
    });

    // ✅ Tell AL we are safe to call now
    Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("ControlReady", []);

  } catch (e) {
    console.warn("BOOT warning:", e);
  }
}

// -------------------------------------------------------
// Request-DayPlanning bar overlay — rendered directly into $task_data after each gantt render
// -------------------------------------------------------
function _renderRequestBars() {
  try {
    if (!window.DayPlanningsByTask) return;

    // Resolve $task_data container (handles both simple and multi-view layouts)
    var container = gantt.$task_data
      || (gantt.$ui && gantt.$ui.getView("timeline") && gantt.$ui.getView("timeline").$task_data);
    if (!container) return;

    // Remove bars from previous render
    var old = container.querySelectorAll(".bc-req-bar");
    for (var i = 0; i < old.length; i++) {
      old[i].parentNode && old[i].parentNode.removeChild(old[i]);
    }

    gantt.eachTask(function (task) {
      var dtList = window.DayPlanningsByTask[task.id];
      if (!dtList || !dtList.length) return;

      var taskPos = gantt.getTaskPosition(task, task.start_date, task.end_date);
      if (!taskPos) return;

      var seenDate = Object.create(null);
      for (var i = 0; i < dtList.length; i++) {
        var dt = dtList[i];
        if (dt.plan_status !== "Request" || !dt.placeholder_date) continue;
        if (seenDate[dt.placeholder_date]) continue;
        seenDate[dt.placeholder_date] = true;

        var pd = gantt.date.parseDate(dt.placeholder_date, "%Y-%m-%d");
        if (!pd) continue;
        var pdEnd = gantt.date.add(new Date(pd.valueOf()), 1, "day");

        var pos = gantt.getTaskPosition(task, pd, pdEnd);
        if (!pos) continue;

        var el = document.createElement("div");
        el.className = "bc-req-bar";
        el.style.position = "absolute";
        el.style.left    = pos.left + "px";
        el.style.top     = taskPos.top + "px";
        el.style.width   = Math.max(pos.width, 6) + "px";
        el.style.height  = taskPos.height + "px";
        el.style.background    = "rgba(0,0,0,0.85)";
        el.style.borderRadius  = "3px";
        el.style.pointerEvents = "none";
        el.style.zIndex        = "10";
        container.appendChild(el);
      }
    });
  } catch (e) {
    console.warn("_renderRequestBars:", e);
  }
}

// -------------------------------------------------------
// Dynamic Layout Recreation (like scheduler's RecreateTimelineView)
// -------------------------------------------------------
function RecreateGanttLayout(showResourcePanel) {
  window._resPanelVisible = !!showResourcePanel; // read by the task context menu (Show/Hide Resource Panel toggle)
  try {
    var mainGridConfig = { columns: gantt.config.columns };
    var resourcePanelConfig = {
      columns: [
        { name: "name", label: "Name", template: function (r) {
            var id = String(r.id || "").replace(/"/g, "&quot;");
            var label = r.text || r.label || "";
            return '<span class="res-name-cell" data-rid="' + id + '">' + label + '</span>';
          }
        },
        {
          name: "workload", label: "Total Hours", align: "center", template: function (r) {
            // Calculate total hours from DayPlanningsStore
            var total = 0;
            if (DayPlanningsStore) {
              var allDayPlannings = DayPlanningsStore.getItems();
              for (var i = 0; i < allDayPlannings.length; i++) {
                var dt = allDayPlannings[i];
                if (String(dt.resource_id || "") === String(r.id || "")) {
                  if (dt.in_filter === false) continue; // drawn but outside the active Job/Task/Skill filter: 0 hours
                  total += Number(dt.hours || 0);
                }
              }
            }
            return '<div style="text-align:center;width:100%;">' + total + 'h</div>';
          }
        }
      ]
    };

    if (showResourcePanel) {
      // Layout WITH resource panel
      gantt.config.layout = {
        css: "gantt_container",
        rows: [
          {
            cols: [
              { view: "grid", group: "grids", config: mainGridConfig, scrollY: "scrollVer" },
              { resizer: true, width: 1, group: "vertical" },
              { view: "timeline", id: "timeline", scrollX: "scrollHor", scrollY: "scrollVer" },
              { view: "scrollbar", id: "scrollVer", group: "vertical" }
            ],
            gravity: 2
          },
          { resizer: true, width: 1 },
          {
            config: resourcePanelConfig,
            cols: [
              { view: "grid", id: "resourceGrid", group: "grids", bind: "resources", scrollY: "resourceVScroll" },
              { resizer: true, width: 1, group: "vertical" },
              { view: "timeline", id: "resourceTimeline", bind: "resources", bindLinks: null, layers: resourceLayers, scrollX: "scrollHor", scrollY: "resourceVScroll" },
              { view: "scrollbar", id: "resourceVScroll", group: "vertical" }
            ],
            gravity: 1
          },
          { view: "scrollbar", id: "scrollHor" }
        ]
      };
    } else {
      // Layout WITHOUT resource panel
      gantt.config.layout = {
        css: "gantt_container",
        rows: [
          {
            cols: [
              { view: "grid", group: "grids", config: mainGridConfig, scrollY: "scrollVer" },
              { resizer: true, width: 1, group: "vertical" },
              { view: "timeline", id: "timeline", scrollX: "scrollHor", scrollY: "scrollVer" },
              { view: "scrollbar", id: "scrollVer", group: "vertical" }
            ]
          },
          { view: "scrollbar", id: "scrollHor" }
        ]
      };
    }

    // If gantt is already initialized, apply the new layout
    if (gantt.$root) {
      gantt.resetLayout();

      // resetLayout() rebuilds the grid/timeline/resource-panel structure, which drops
      // scroll position/selection the same way a full data reload does - but this is a
      // SEPARATE reset path from the ClearData -> ... -> RenderGantt() reload cycle, so
      // RenderGantt()'s own _restoreTaskFocusAfterReload() call never runs for it. Every
      // task-bar click triggers the resource panel to show via this exact path (onTaskClick
      // -> _ctxShowResources -> AL OnShowResourcesForTask -> SetResourcePanelVisibility ->
      // RecreateGanttLayout), and _lastClickedTaskId is already set to that task's id by
      // the time we get here (set in onTaskClick before _ctxShowResources is even called),
      // so re-firing the same restore here re-anchors the view on it instead of leaving the
      // scroll position wherever resetLayout() left it (typically the top). Safe no-op if
      // no task was ever clicked (_lastClickedTaskId === null) - see the guard at the top of
      // _restoreTaskFocusAfterReload() itself.
      _restoreTaskFocusAfterReload();
    }

    console.log("Gantt layout recreated, resource panel:", showResourcePanel ? "visible" : "hidden");
  } catch (e) {
    console.error("RecreateGanttLayout failed:", e);
  }
}

// -------------------------------------------------------
// 2) LoadProject (AL -> JS)
//    NOTE: Do NOT call gantt.init() here.
// -------------------------------------------------------
function LoadProject(projectstartdate, projectenddate) {
  // First JS call in every full (re)load cycle (ControlReady and RefreshGantt both hit this
  // before RenderGantt) — show the loading overlay here so it covers the whole sequence.
  _showGanttLoading();

	// If you pass BC dates as strings, adapt parsing here.
  // For now, keep demo range if input missing.
  if (projectstartdate) {
    try { gantt.config.project_start = new Date(projectstartdate); } catch (e) {}
  }
  if (projectenddate) {
    try { gantt.config.project_end = new Date(projectenddate); } catch (e) {}
  }

  // ✅ ADD THESE to strictly respect project boundaries
  gantt.config.start_date = gantt.config.project_start;
  gantt.config.end_date = gantt.config.project_end;
  gantt.config.fit_tasks = false; // Don't auto-expand timeline to fit tasks
  
  // schedule_on_parse:false is the load-bearing setting here - NOT just project_constraint
  // (a first attempt at this fix only turned that off and did not hold up under retest).
  // Confirmed by reading src/dhx/dhtmlxgantt.js directly: the engine wires
  //   t.attachEvent("onParse", function(){ const x = t._getAutoSchedulingConfig();
  //     x.enabled && x.schedule_on_parse && t.autoSchedule() })
  // unconditionally - this fires on EVERY gantt.parse() call, i.e. every single data reload
  // (Next/Previous/Today/initial load), and schedule_on_parse defaults to true. That full,
  // unconditional autoSchedule() pass is what actually recomputes every ASAP-constrained
  // task's start_date "as early as possible" relative to the project timeline - which for a
  // task with no predecessor link anchors to project_start regardless of project_constraint,
  // since project_constraint only governs a narrower override inside _getTaskConstraint (does
  // a task's OWN constraint get replaced by its parent's), not whether autoSchedule() runs at
  // all. gantt.config.project_start/project_end are set just above to the CURRENT PAGED
  // VIEWPORT (page 50620's AnchorDate-derived window - it changes on every Previous/Next
  // click), never a real fixed project boundary, so this app must never let ANY on-load
  // auto-scheduling pass run against it - hence schedule_on_parse:false, not merely
  // project_constraint:false. auto_scheduling stays enabled (and project_constraint is left
  // off too, belt-and-suspenders) for whatever interactive drag/link rescheduling relies on
  // it elsewhere - those paths trigger via onBeforeTaskDrag/onAfterLinkAdd/etc., not onParse,
  // so they are unaffected by this flag.
  gantt.config.auto_scheduling = {
    enabled: true,
    show_constraints: true,
    schedule_from_end: false,
    apply_constraints: true,
    project_constraint: false,
    schedule_on_parse: false
  };

  // Markers for project bounds
  //gantt.addMarker({ start_date: gantt.config.project_start, text: "project start" });
  //gantt.addMarker({ start_date: gantt.config.project_end, text: "project end" });

}

// -------------------------------------------------------
// Finalize Refresh - Call this after all data is loaded
// -------------------------------------------------------
function RenderGantt(pskipTrigger_OnJobTaskUpdated) {
  try {
    skipTrigger_OnJobTaskUpdated = pskipTrigger_OnJobTaskUpdated;
    if (!gantt_here || typeof gantt === "undefined" || !gantt.$root) {
      console.warn("RenderGantt: Gantt not initialized");
      return;
    }

    // During a full reload cycle (ClearData -> ... -> RenderGantt), LoadResourcesData/
    // LoadDayPlanningsData call resourcesStore.parse()/DayPlanningsStore.parse() but skip
    // their own gantt.render() while _isRefreshing is true, deferring the one real paint to
    // this function. That leaves a race: the resource-panel grid views are bound via
    // RecreateGanttLayout's "bind: resources" (re-triggered by SetResourcePanelVisibility just
    // before this call from AL), but the bound views were confirmed live to sometimes still
    // paint stale/empty data even though resourcesStore/DayPlanningsStore already held the
    // fresh items at that exact moment - the same .refresh() forcing-a-resync-before-redraw
    // pattern already relied on elsewhere in this file (see UpsertDayPlanning's
    // resourcesStore.refresh() after a store mutation) closes that gap here too.
    if (resourcesStore && resourcesStore.refresh) resourcesStore.refresh();
    if (DayPlanningsStore && DayPlanningsStore.refresh) DayPlanningsStore.refresh();

    // Final render after all data loaded
    gantt.render();

    // 📌 Re-anchor the view on the last clicked task bar (identity-based re-focus,
    // replacing two earlier raw-scroll-coordinate attempts that were confirmed NOT to
    // work in live testing - see the note on _lastClickedTaskId near the top of this
    // file). RenderGantt() is the true last step of every refresh cycle (RefreshGantt ->
    // ClearData -> LoadAllData -> ...LoadProjectData/LoadResourcesData/
    // LoadDayPlanningsData/LoadLinksData... -> RenderGantt), so firing here - after this
    // function's own gantt.render() - is the latest point at which the reloaded task
    // data is guaranteed to be in place.
    _restoreTaskFocusAfterReload();

    // Reset refresh flag
    _isRefreshing = false;

    console.log("Gantt render completed, refresh flag reset");
  } catch (e) {
    console.error("RenderGantt failed:", e);
    _isRefreshing = false;
  } finally {
    // Always hide, even if render threw, so the overlay never gets stuck.
    _hideGanttLoading();
  }
}

// -------------------------------------------------------
// Re-anchor the view on the last clicked task bar after a full reload, using DHTMLX's own
// task-identity APIs (gantt.showTask/gantt.selectTask) instead of recomputing scroll
// coordinates ourselves - two earlier attempts at raw coordinate capture/restore
// (gantt.getScrollState()/resource-panel scrollTop) were confirmed NOT to work in live
// user testing despite correct call-order reasoning. See the note on _lastClickedTaskId
// near the top of this file, and the project memory file, for that history.
// -------------------------------------------------------
function _restoreTaskFocusAfterReload() {
  if (_lastClickedTaskId === null || _lastClickedTaskId === undefined) {
    console.log("[TaskFocus] No last-clicked task recorded, skipping.");
    return;
  }

  console.log("[TaskFocus] Attempting restore for task:", _lastClickedTaskId);

  try {
    if (!gantt.isTaskExists(_lastClickedTaskId)) {
      // Task no longer exists in the reloaded dataset (e.g. deleted) - skip silently,
      // same tolerant style as this file's other reload-guard code.
      console.log("[TaskFocus] Task no longer exists in reloaded data, skipping.");
      return;
    }

    console.log(
      "[TaskFocus] showTask available:", typeof gantt.showTask === "function",
      "selectTask available:", typeof gantt.selectTask === "function"
    );

    if (gantt.showTask) gantt.showTask(_lastClickedTaskId);
    if (gantt.selectTask) gantt.selectTask(_lastClickedTaskId);

    console.log("[TaskFocus] Called showTask/selectTask for:", _lastClickedTaskId);
  } catch (e) {
    console.warn("Restore task focus after reload failed:", e);
  }
}

// -------------------------------------------------------
// 3) Column Visibility (AL -> JS)
// -------------------------------------------------------
function SetColumnVisibility(showStartDate, showDuration, showConstraintType, showConstraintDate, showTaskType) {
  var args = [showStartDate, showDuration, showConstraintType, showConstraintDate, showTaskType];
     if (!gantt_here || typeof gantt === "undefined" || !gantt.$root) {
    _queuedColumnArgs = args;
    return;
  }
  _applyColumnSettings(args);
}

function _applyColumnSettings(args) {
  _setColumnHidden("start_date", !args[0]);
  _setColumnHidden("duration", !args[1]);
  _setColumnHidden("constraint_type", !args[2]);
  _setColumnHidden("constraint_date", !args[3]);
  _setColumnHidden("schedulingType", !args[4]);

  gantt.render();
  if (gantt.setSizes) gantt.setSizes();
  if (gantt.resetLayout) gantt.resetLayout();
}

function _setColumnHidden(name, hidden) {
  var cols = gantt.config.columns || [];
  for (var i = 0; i < cols.length; i++) {
    if (cols[i] && cols[i].name === name) {
      cols[i].hide = hidden;
      cols[i].hidden = hidden;
      return;
    }
  }
}

// -------------------------------------------------------
// 4) Other exposed procedures (AL -> JS)
// -------------------------------------------------------
function Undo() { gantt.undo() }
function Redo() { gantt.redo() }

// -------- COLLAPSE / EXPAND ALL (Task List panel) --------
function ToggleCollapseExpandAll() {
  _allTasksCollapsed = !_allTasksCollapsed;
  var open = !_allTasksCollapsed;
  gantt.eachTask(function (task) { task.$open = open; });
  gantt.render();

  var icon = document.querySelector(".gantt-collapseall-icon");
  if (icon) {
    icon.classList.toggle("is-collapsed", _allTasksCollapsed);
    icon.title = _allTasksCollapsed ? "Expand All" : "Collapse All";
  }
}

function AddMarker(datestr, text) {
  if (!datestr) return;

  var parseISO = gantt.date.str_to_date("%Y-%m-%d");
  var date = parseISO(String(datestr).trim());
  if (!date || isNaN(date.getTime())) return;

  var id = gantt.addMarker({ start_date: date, text: text });
  gantt.showDate(date);
  gantt.updateMarker(id);
  gantt.renderMarkers();
}

// =======================================================
// UPPER PART (Gantt) - Data functions (AL -> JS)
// =======================================================

function _tryParseJson(txt) {
  if (txt == null) return null;
  if (typeof txt === "object") return txt; // already parsed
  var s = String(txt).trim();
  if (!s) return null;
  try {
    return JSON.parse(s);
  } catch (e) {
    console.error("JSON parse failed:", e, s);
    return null;
  }
}

function _normalizeId(obj) {
  return obj?.id ?? obj?.Id ?? obj?.task_id ?? obj?.TaskId ?? obj?.link_id ?? obj?.LinkId ?? null;
}

// Forces a task's start_date to 00:00:00.000, WITHOUT shifting its calendar
// date. end_date is intentionally left untouched (see history below) - do
// NOT reintroduce a time-of-day stamp on end_date without re-reading this
// comment and re-verifying against the engine.
//
// DHTMLX's own calculateEndDate (used whenever a task is loaded/dragged/
// resized with only start_date+duration, since gantt.config.work_time =
// false here) treats end_date as EXCLUSIVE - the calendar day boundary
// AFTER the last day a task occupies - and both start_date/end_date always
// carry a 00:00:00 time component once parsed via
// gantt.config.date_format = "%Y-%m-%d".
//
// Positioning in the bundled engine (src/dhx/dhtmlxgantt.js -
// TimelineView.posFromDate -> columnIndexByDate) is CONTINUOUS, not
// discrete/day-overlap: it computes a fractional column index
// c = (t - columnStart) / columnDuration for whatever Date object it is
// given. A task bar's right edge is placed at posFromDate(task.end_date)
// directly. For an untouched exclusive end_date (e.g. Aug 26 00:00:00.000
// for a task occupying only Aug 25), that fraction is exactly 0, which
// places the right edge precisely on the Aug25/Aug26 grid line - i.e. the
// bar already renders as running through the full end of Aug 25, with zero
// overlap into Aug 26. No adjustment is needed or correct.
// This is independently confirmed by _renderRequestBars() elsewhere in this
// file, which builds day-placeholder overlay bars via
// `pdEnd = gantt.date.add(pd, 1, "day")` (an untouched, exclusive end date)
// and feeds it straight into gantt.getTaskPosition - the same convention.
//
// HISTORY / WHY THIS USED TO STAMP end_date TO 23:59:59.999 (removed):
// A previous version of this function additionally did
// `ed.setHours(23, 59, 59, 999)` on end_date, based on the (incorrect,
// for this continuous-positioning engine) assumption that the bar would
// otherwise "stop at the START of its end_date's day column" and needed to
// be pushed to the end of that day to visually cover it. That mutation
// stamped the time onto end_date's EXISTING date WITHOUT shifting the date
// back by one day first - so an exclusive end_date of Aug 26 00:00:00.000
// became Aug 26 23:59:59.999 instead of Aug 25 23:59:59.999. Fed into the
// same continuous posFromDate math, that placed the bar's right edge
// almost all the way through Aug 26's column (fraction ~0.9999988), i.e.
// one full day past where the user dropped the drag handle. This was
// masked on constrained/auto-scheduled tasks because the auto_scheduling
// engine overwrote end_date with its own raw (correct) exclusive value
// AFTER this function ran, until an onAfterAutoSchedule handler was added
// to re-run this normalization on those tasks too, which is what exposed
// the bug on every task. Fix: stop touching end_date at all - the engine's
// own raw exclusive value is already correct for rendering.
//
// IMPORTANT: this only affects the in-memory Date OBJECT used for
// rendering/position math (gantt.getTaskPosition, drag-handle placement,
// etc.). The outbound payloads built in onAfterTaskDrag/onAfterTaskUpdate
// below format dates via gantt.date.date_to_str("%Y-%m-%d"), which reads
// only the year/month/day - not touching end_date here has no effect on
// what gets sent to BC either way, and BC's CalcDate('<-1D>', ...)
// conversion continues to receive DHTMLX's raw exclusive end_date exactly
// as before.
function _normalizeTaskBarDates(task) {
  if (task.start_date) {
    var sd = new Date(task.start_date);
    sd.setHours(0, 0, 0, 0);
    task.start_date = sd;
  }
}

// Darkens a hex/rgb color string by the given factor (0=black, 1=original)
function _darkenHex(color, factor) {
  try {
    var r, g, b;
    var s = String(color).trim();

    // Handle rgb(...) or rgba(...)
    var rgbMatch = s.match(/rgba?\(\s*(\d+)[,\s]+(\d+)[,\s]+(\d+)/);
    if (rgbMatch) {
      r = parseInt(rgbMatch[1], 10);
      g = parseInt(rgbMatch[2], 10);
      b = parseInt(rgbMatch[3], 10);
    } else {
      // Handle 3 or 6 digit hex (optionally with #)
      var c = s.replace("#", "");
      if (c.length === 3) c = c[0]+c[0]+c[1]+c[1]+c[2]+c[2];
      if (/^[0-9a-fA-F]{6}/.test(c)) {
        r = parseInt(c.substr(0, 2), 16);
        g = parseInt(c.substr(2, 2), 16);
        b = parseInt(c.substr(4, 2), 16);
      } else {
        // Fallback: resolve any CSS color (named, hsl, etc.) via canvas
        var cv = document.createElement("canvas");
        cv.width = cv.height = 1;
        var ctx = cv.getContext("2d");
        ctx.fillStyle = s;
        ctx.fillRect(0, 0, 1, 1);
        var px = ctx.getImageData(0, 0, 1, 1).data;
        r = px[0]; g = px[1]; b = px[2];
      }
    }
    r = Math.round(r * factor);
    g = Math.round(g * factor);
    b = Math.round(b * factor);
    return "rgb(" + r + "," + g + "," + b + ")";
  } catch (e) {
    return "rgba(0,0,0,0.45)";
  }
}

// Converts incoming date values to a JS Date using your gantt.config.date_format (%d-%m-%Y)
// Accepts: "dd-mm-yyyy" OR ISO strings OR Date objects
function _toGanttDate(v) {
  if (!v) return null;
  if (v instanceof Date) return v;

  // If already a number timestamp
  if (typeof v === "number") {
    var dNum = new Date(v);
    return isNaN(dNum.getTime()) ? null : dNum;
  }

  var s = String(v).trim();
  if (!s) return null;

  // try gantt parser first (dd-mm-yyyy)
  try {
    var parser = gantt.date.str_to_date(gantt.config.date_format);
    var d1 = parser(s);
    if (d1 && !isNaN(d1.getTime())) return d1;
  } catch (_) {}

  // fallback: Date can parse ISO
  var d2 = new Date(s);
  return isNaN(d2.getTime()) ? null : d2;
}

function _applyTaskPatch(targetTask, patch) {
  // Update only provided fields (partial update)
  for (var k in patch) {
    if (!Object.prototype.hasOwnProperty.call(patch, k)) continue;
    if (k === "id" || k === "Id") continue;

    // Normalize dates
    if (k === "start_date" || k === "end_date" || k === "constraint_date" || k === "deadline") {
      var d = _toGanttDate(patch[k]);
      if (d) targetTask[k] = d;
      else if (patch[k] === null) targetTask[k] = null;
      continue;
    }

    targetTask[k] = patch[k];
  }
}

// -------------------------------------------------------
// Full load (tasks + links) from BC
// AL calls: LoadProjectData(ProjectJsonTxt)
// -------------------------------------------------------

function ClearData(projectJsonTxt) {
  try {
    if (_isRefreshing) {
      console.warn("Refresh already in progress, skipping ClearData");
      return;
    }
    _isRefreshing = true; // Will be reset by RenderGantt()

    // Clear the DayPlannings index first
    if (window.DayPlanningsByTask) {
      window.DayPlanningsByTask = Object.create(null);
    }

    // Clear DayPlannings datastore
    if (DayPlanningsStore && DayPlanningsStore.clearAll) {
      DayPlanningsStore.clearAll();
    }
    
    // Clear resource datastore
    if (resourcesStore && resourcesStore.clearAll) {
      resourcesStore.clearAll();
    }
    
    // Clear main gantt tasks and links
    gantt.clearAll();
    
    console.log("ClearData completed, waiting for data load...");
  } catch (e) {
    console.error("ClearData failed:", e);
    _isRefreshing = false;
  }
}

function LoadProjectData(projectJsonTxt) {

  function validateConstraintsBeforeParse(tasks) {
    const ct = gantt.config.constraint_types || {};
    const keys = Object.keys(ct);
    const bad = [];

    tasks.forEach(t => {
      if (t.constraint_type !== undefined && t.constraint_type !== null) {
        const label = ct[t.constraint_type];
        if (typeof label !== "string") {
          bad.push({
            id: t.id,
            constraint_type: t.constraint_type,
            typeofConstraintType: typeof t.constraint_type,
            label,
            availableKeysSample: keys.slice(0, 20)
          });
        }
      }
    });

    if (bad.length) {
      console.warn("BAD constraint mapping BEFORE parse:", bad);
    }
  }

  try {
    if (!gantt_here || typeof gantt === "undefined" || !gantt.$root) {
      console.warn("LoadProjectData called before BOOT/init");
      return;
    }

    var payload = _tryParseJson(projectJsonTxt);
    if (!payload) {
      // An empty payload means zero task bars to focus on - RenderGantt() (called after
      // this, regardless of this branch) will still run _restoreTaskFocusAfterReload(),
      // which is a harmless no-op if the last-clicked task isn't in this (empty) dataset.
      console.warn("LoadProjectData: empty payload");
      gantt.silent(function () {
        gantt.clearAll();
        gantt.render();
      });
      return;
    }

    // ✅ accept array payload = tasks[]
    if (Array.isArray(payload)) {
      payload = { tasks: payload, links: [] };
    }

    var tasks = payload.tasks || payload.data || payload.Tasks || payload.Data || [];
    var links = payload.links || payload.Links || [];

    // Optional: project range in payload
    if (payload.project_start)
      gantt.config.project_start = _toGanttDate(payload.project_start) || gantt.config.project_start;

    if (payload.project_end)
      gantt.config.project_end = _toGanttDate(payload.project_end) || gantt.config.project_end;

    // 🔇 SILENT LOAD (this is the key)
    // Set the reload guard BEFORE silent() so that any onAfterTaskUpdate events
    // deferred inside the block (and flushed synchronously on silent() exit)
    // are suppressed and do not trigger another OnJobTaskUpdated BC round-trip.
    _reloadInProgress = true;
    gantt.silent(function () {

      validateConstraintsBeforeParse(tasks);

      gantt.clearAll();
      gantt.parse({ data: tasks, links: links });

      // layout-related calls are also safe inside silent
      gantt.render();
      if (gantt.setSizes) gantt.setSizes();
      if (gantt.resetLayout) gantt.resetLayout();
    });

    // Deferred events from gantt.silent() fire synchronously at this point.
    // Use a 500 ms window (instead of 0) so that async auto-scheduling cascades
    // triggered by the subsequent LoadLinksData / RenderGantt calls are also
    // suppressed before the guard resets.
    setTimeout(function () { _reloadInProgress = false; }, 500);

    // 🔔 Notify BC AFTER load (no task updates fired)
    Microsoft.Dynamics.NAV.InvokeExtensibilityMethod(
      "OnProjectDataLoaded",
      [ String(tasks.length), String(links.length) ]
    );

  } catch (e) {
    console.error("LoadProjectData failed:", e);
  }
}

// -------------------------------------------------------
// Upsert a single task (partial update)
// AL calls: UpsertTask(TaskJsonTxt, true)
// -------------------------------------------------------
function UpsertTask(taskJsonTxt, upsertIfMissing = false) {
  try {
    if (!gantt_here || typeof gantt === "undefined" || !gantt.$root) {
      console.warn("UpsertTask called before BOOT/init");
      return;
    }

    var patch = _tryParseJson(taskJsonTxt);
    if (!patch) return;

    var id = _normalizeId(patch);
    if (id == null) {
      console.warn("UpsertTask: missing id", patch);
      return;
    }

    var exists = gantt.isTaskExists(id);
    if (!exists) {
      if (!upsertIfMissing) return;

      // Ensure dates are proper Date objects if provided
      if (patch.start_date) patch.start_date = _toGanttDate(patch.start_date);
      if (patch.end_date) patch.end_date = _toGanttDate(patch.end_date);
      if (patch.constraint_date) patch.constraint_date = _toGanttDate(patch.constraint_date);
      if (patch.deadline) patch.deadline = _toGanttDate(patch.deadline);

      // parent is optional; gantt.addTask(task, parentId)
      var parentId = patch.parent ?? 0;
      gantt.addTask(patch, parentId);

      return;
    }

    var task = gantt.getTask(id);
    _applyTaskPatch(task, patch);
    gantt.updateTask(id);
  } catch (e) {
    console.error("UpsertTask failed:", e, taskJsonTxt);
  }
}

// -------------------------------------------------------
// Delete task
// AL calls: DeleteTask(TaskId)
// -------------------------------------------------------
function DeleteTask(taskId) {
  try {
    if (!gantt_here || typeof gantt === "undefined" || !gantt.$root) return;
    if (taskId == null) return;
    var id = String(taskId);
    if (gantt.isTaskExists(id)) gantt.deleteTask(id);
  } catch (e) {
    console.error("DeleteTask failed:", e, taskId);
  }
}

// -------------------------------------------------------
// Upsert dependency link
// AL calls: UpsertLink(LinkJsonTxt, true)
// Link shape: { id, source, target, type, lag? }
// -------------------------------------------------------
function UpsertLink(linkJsonTxt, upsertIfMissing = false) {
  try {
    if (!gantt_here || typeof gantt === "undefined" || !gantt.$root) {
      console.warn("UpsertLink called before BOOT/init");
      return;
    }

    var patch = _tryParseJson(linkJsonTxt);
    if (!patch) return;

    var id = _normalizeId(patch);
    if (id == null) {
      console.warn("UpsertLink: missing id", patch);
      return;
    }

    // DHTMLX Gantt link existence check
    var exists = !!gantt.getLink(id); // will throw if missing in some builds
    if (!exists) {
      if (!upsertIfMissing) return;
      gantt.addLink(patch);
      return;
    }

    var link = gantt.getLink(id);
    for (var k in patch) {
      if (!Object.prototype.hasOwnProperty.call(patch, k)) continue;
      if (k === "id" || k === "Id") continue;
      link[k] = patch[k];
    }
    gantt.updateLink(id);
  } catch (e) {
    // Some builds throw on getLink when missing; handle add in that case
    try {
      var patch2 = _tryParseJson(linkJsonTxt);
      if (!patch2) return;
      if (upsertIfMissing) gantt.addLink(patch2);
    } catch (_) {}
  }
}

// -------------------------------------------------------
// Delete link
// AL calls: DeleteLink(LinkId)
// -------------------------------------------------------
function DeleteLink(linkId) {
  try {
    if (!gantt_here || typeof gantt === "undefined" || !gantt.$root) return;
    if (linkId == null) return;
    var id = String(linkId);
    // deleteLink exists in Gantt
    gantt.deleteLink(id);
  } catch (e) {
    console.error("DeleteLink failed:", e, linkId);
  }
}

// -------------------------------------------------------
// Load all links at once (BC -> JS)
// AL calls: LoadLinksData(LinksJsonTxt)
// Accepts: JSON array  [{ id, source, target, type, lag }, ...]
// -------------------------------------------------------
function LoadLinksData(linksJsonTxt) {
  try {
    if (!gantt_here || typeof gantt === "undefined" || !gantt.$root) {
      console.warn("LoadLinksData called before BOOT/init");
      return;
    }

    var links = _tryParseJson(linksJsonTxt);
    if (!links || !Array.isArray(links) || links.length === 0) return;

    gantt.silent(function () {
      links.forEach(function (link) {
        try {
          // Remove existing link with same id to avoid duplicates, then add fresh
          if (gantt.getLink && gantt.getLink(link.id)) {
            gantt.deleteLink(link.id);
          }
          gantt.addLink(link);
        } catch (e) {
          console.warn("LoadLinksData: failed to add link", link, e);
        }
      });
    });

    gantt.render();
  } catch (e) {
    console.error("LoadLinksData failed:", e);
  }
}

// Real daily capacity per resource ({ "RES-<No>": { "yyyy-mm-dd": hours } }), sent by AL BEFORE the
// render that draws the cells. replaceAll=true: full load; false: merge the given resources only.
// A resource/day without an entry has capacity 0 (see renderResourceLine).
var _resCapacity = Object.create(null);
function LoadResourceCapacity(capacityJsonTxt, replaceAll) {
  try {
    var items = _tryParseJson(capacityJsonTxt) || [];
    var fresh = Object.create(null);
    for (var i = 0; i < items.length; i++) {
      var c = items[i];
      (fresh[c.r] || (fresh[c.r] = Object.create(null)))[c.d] = Number(c.h) || 0;
    }
    if (replaceAll) {
      _resCapacity = fresh;
    } else {
      for (var r in fresh) _resCapacity[r] = fresh[r];
    }
  } catch (e) {
    console.error("LoadResourceCapacity failed:", e);
  }
}
window.LoadResourceCapacity = LoadResourceCapacity;

// Grey (request) marker: Plan Status Request, or not Assigned (table 50610 AssignedCheck: resource, times,
// date and hours) - whatever the Plan Status, such a line must never get the green "ok" colour. The resource
// is tested too, because the stored Assigned flag can be out of date.
function _isUnassignedDayPlanning(dt) {
  return dt.plan_status === "Request" || dt.assigned !== true || !dt.assigned_resource_no;
}

function calculateResourceLoad(resource, scale) {
  var step = scale.unit; // day
  var timegrid = {};
  var timegridAll = {};
  var all = DayPlanningsStore ? DayPlanningsStore.getItems() : [];

  for (var i = 0; i < all.length; i++) {
    var dt = all[i];
    if (!dt) continue;

    if (String(dt.resource_id || "") !== String(resource.id || "")) continue;
    if (_isUnassignedDayPlanning(dt)) continue; // Request tasks shown as grey boxes, not counted in load

    var d = _toGanttDate(dt.work_date);
    if (!d) continue;

    var dayStart = gantt.date.day_start(new Date(d));
    if (!gantt.isWorkTime({ date: dayStart })) continue;

    var ts = dayStart.valueOf();

    // IMPORTANT: hours must be a number
    var h = dt.in_filter === false ? 0 : Number(dt.hours || 0); // outside the active filter: drawn, 0 hours
    timegrid[ts] = (timegrid[ts] || 0) + h;
    timegridAll[ts] = (timegridAll[ts] || 0) + Number(dt.hours || 0); // colour (overtime) follows ALL hours of the day
  }

  var out = [];
  for (var ts2 in timegrid) {
    var start = new Date(+ts2);
    var end = gantt.date.add(start, 1, step);
    out.push({ start_date: start, end_date: end, value: timegrid[ts2], total: timegridAll[ts2] });
  }
  return out;
}

var renderResourceLine = function (resource, timeline) {
  var tasks = gantt.getTaskBy("user", resource.id);
  var timetable = calculateResourceLoad(resource, timeline.getScale());
  var row = document.createElement("div");

  // ── Build Request day-task map BEFORE the regular loop ───────────────────
  var requestDateMap = Object.create(null); // { dateStr: [dt,...] }
  if (DayPlanningsStore) {
    var allDTReq = DayPlanningsStore.getItems();
    for (var ri = 0; ri < allDTReq.length; ri++) {
      var rdt = allDTReq[ri];
      if (!rdt || !rdt.work_date || !_isUnassignedDayPlanning(rdt)) continue;
      if (String(rdt.resource_id || "") !== String(resource.id || "")) continue;
      var rdtDate = gantt.date.date_to_str("%Y-%m-%d")(
        _toGanttDate(rdt.work_date) || new Date(rdt.work_date)
      );
      if (!requestDateMap[rdtDate]) requestDateMap[rdtDate] = [];
      requestDateMap[rdtDate].push(rdt);
    }
  }
  // ── Track which Request dates got a planned cell rendered ─────────────────
  var requestDateHandled = Object.create(null); // { dateStr: true }

  for (var i = 0; i < timetable.length; i++) {
    var day = timetable[i];
    var sizes = timeline.getItemPosition(resource, day.start_date, day.end_date);
    var cell = document.createElement("div");
    var dayStr = gantt.date.date_to_str("%Y-%m-%d")(day.start_date);
    // Capacity of this resource on this day (no entry = 0, so any planned hours is red); the
    // "- NONE -" row (id "RES-") has no capacity and keeps the old fixed 8h threshold.
    var dayCapacity = (String(resource.id || "") === "RES-") ? 8 : (((_resCapacity[resource.id] || {})[dayStr]) || 0);
    cell.className = (day.value <= dayCapacity) ?"gantt_resource_marker gantt_resource_marker_ok" : "gantt_resource_marker gantt_resource_marker_overtime";
    // Only out-of-filter hours on this day (filtered value 0, but the day has hours): vacant-cell look
    if (day.value === 0 && day.total > 0) cell.className = "gantt_resource_marker gantt_resource_marker_outfilter";
    cell.style.cssText = [
      "left:" + sizes.left + "px",
      "width:" + sizes.width + "px",
      "position:absolute",
      "height:" + (gantt.config.row_height - 1) + "px",
      "top:" + sizes.top + "px",
      "display:flex",
      "align-items:center",
      "justify-content:center",
      "font-weight:600",
      "position:absolute"
    ].join(";");

    // Count DayPlannings for this resource on this day
    var dtCount = 0;
    var cellIdList = [];
    var dtOutFilter = false;
    if (DayPlanningsStore) {
      var allDT =DayPlanningsStore.getItems();
      for (var j = 0; j < allDT.length; j++) {
        var dt = allDT[j];
        if (String(dt.resource_id || "") !== String(resource.id || "")) continue;
        var dtDate = gantt.date.date_to_str("%Y-%m-%d")(
          _toGanttDate(dt.work_date) || new Date(dt.work_date)
        );
        if (dtDate === dayStr) {
          dtCount++; // badge counts all Day Plannings of the resource + date (hours follow the filter)
          if (dt.in_filter === false) dtOutFilter = true;
          if (dt.id) cellIdList.push(dt.id);
        }
      }
    }

    // Hours label (centered)
    var hoursSpan = document.createElement("span");
    hoursSpan.textContent = (day.value === 0 && day.total > 0) ? "" : day.value; // out-of-filter only: no "0"
    cell.appendChild(hoursSpan);

    // Top-left badge: when more than 1 DayPlanning, or (even with 1) when that one is outside the filter scope
    if (dtCount > 1 || (dtCount === 1 && dtOutFilter)) {
      var badge = document.createElement("span");
      badge.textContent = dtCount;
      badge.style.cssText = [
        "position:absolute",
        "top:2px",
        "left:3px",
        "font-size:10px",
        "font-weight:700",
        "line-height:1",
        // counter colour follows ALL hours of the day vs the day capacity: over -> red, else the usual dark tint
        "background:" + (day.total > dayCapacity ? "#c0392b" : "rgba(0,0,0,0.25)"),
        "color:#fff",
        "border-radius:8px",
        "padding:1px 4px",
        "pointer-events:none"
      ].join(";");
      cell.appendChild(badge);
    }

    // ── If a Request task exists on this same date → add black bar at bottom of THIS cell ──
    if (requestDateMap[dayStr]) {
      var blackBar = document.createElement("div");
      blackBar.style.cssText = [
        "position:absolute",
        "bottom:0",
        "left:0",
        "right:0",
        "height:6px",
        "background:#ff0000",
        "border-radius:0 0 3px 3px",
        "pointer-events:none"
      ].join(";");
      cell.appendChild(blackBar);
      requestDateHandled[dayStr] = true; // mark: this date already has a planned cell
    }

    cell.dataset.resourceId = resource.id;
    cell.dataset.workDate = dayStr;
    cell.dataset.planStatus = "Planned";
    cell.dataset.idList = cellIdList.join("|");
    cell.style.cursor = "pointer";

    cell.addEventListener("dblclick", function (e) {
      e.preventDefault();
      e.stopPropagation();
      
      Microsoft.Dynamics.NAV.InvokeExtensibilityMethod(
        "OpenResourceLoadDay",
        [this.dataset.resourceId, this.dataset.workDate, this.dataset.planStatus, this.dataset.idList]
      );

      return false;
    }, true); // <-- capture phase helps if gantt stops bubbling

    
    row.appendChild(cell);
  }

  // ── Grey boxes ONLY for standalone Request tasks (no planned cell on that date) ───────────
  for (var rdateStr in requestDateMap) {
    if (requestDateHandled[rdateStr]) continue; // already handled by planned cell above

    var rfrom = gantt.date.parseDate(rdateStr, "%Y-%m-%d");
    if (!rfrom) continue;
    var rto = gantt.date.add(rfrom, 1, "day");
    var rsizes = timeline.getItemPosition(resource, rfrom, rto);
    if (!rsizes || rsizes.width <= 0) continue;

    var reqItems = requestDateMap[rdateStr];
    var reqHours = reqItems.reduce(function(s, x) { return s + (x.in_filter === false ? 0 : (Number(x.hours) || 0)); }, 0);
    var reqCount = reqItems.length; // badge counts all (hours above follow the filter)
    // Every Request of this day is outside the active filter: same vacant-cell look as planned cells
    var reqAllOut = reqItems.every(function(x) { return x.in_filter === false; });

    var reqCell = document.createElement("div");
    reqCell.className = "gantt_resource_marker " + (reqAllOut ? "gantt_resource_marker_outfilter" : "gantt_resource_marker_request");
    reqCell.style.cssText = [
      "left:" + rsizes.left + "px",
      "width:" + rsizes.width + "px",
      "position:absolute",
      "height:" + (gantt.config.row_height - 1) + "px",
      "top:" + rsizes.top + "px",
      "display:flex",
      "align-items:center",
      "justify-content:center",
      "font-weight:600"
    ].join(";");

    var reqHoursSpan = document.createElement("span");
    reqHoursSpan.textContent = reqAllOut ? "" : reqHours; // out-of-filter only: no "0"
    reqCell.appendChild(reqHoursSpan);

    // Badge: when more than 1 Request, or (even with 1) when all are outside the filter scope
    if (reqCount > 1 || reqAllOut) {
      var reqBadge = document.createElement("span");
      reqBadge.textContent = reqCount;
      reqBadge.style.cssText = [
        "position:absolute",
        "top:2px",
        "left:3px",
        "font-size:10px",
        "font-weight:700",
        "line-height:1",
        "background:rgba(0,0,0,0.25)",
        "color:#fff",
        "border-radius:8px",
        "padding:1px 4px",
        "pointer-events:none"
      ].join(";");
      reqCell.appendChild(reqBadge);
    }

    reqCell.dataset.resourceId = resource.id;
    reqCell.dataset.workDate = rdateStr;
    reqCell.dataset.isRequest = "1";
    reqCell.dataset.planStatus = "Request";
    reqCell.dataset.idList = reqItems.map(function(x) { return x.id || ""; }).filter(Boolean).join("|");
    reqCell.style.cursor = "pointer";

    reqCell.addEventListener("dblclick", function (e) {
      e.preventDefault();
      e.stopPropagation();
      Microsoft.Dynamics.NAV.InvokeExtensibilityMethod(
        "OpenResourceLoadDay",
        [this.dataset.resourceId, this.dataset.workDate, this.dataset.planStatus, this.dataset.idList]
      );
      return false;
    }, true);

    row.appendChild(reqCell);
  }
  // ── end Request grey boxes ────────────────────────────────────────────────
  return row;
};
var resourceLayers = [renderResourceLine, "taskBg"];

function LoadResourcesData(resourcesJsonTxt) {
  
  try {
    var payload = _tryParseJson(resourcesJsonTxt);
    if (!payload) return;

    var items = payload;
    if (!Array.isArray(items)) {
      items = payload.resources || payload.Resources || [];
    }

    // ✅ Create the resource datastore ONCE (first time this function is called)
    if (!window.resourcesStore) {
      window.resourcesStore = gantt.createDatastore({
        name: "resources",
        type: "treeDatastore",
        initItem: function (item) {
          // keep it flat
          item.parent = item.parent || 0;
        }
      });
    }

    // ✅ Convert your BC format {key,label} -> DHTMLX format {id,text}
    var mapped = items.map(function (r) {
      return {
        id: r.id || r.key,        // accept both
        text: r.text || r.label   // accept both
      };
    });

    resourcesStore.clearAll();
    resourcesStore.parse(items);

    // Only render if gantt is initialized and not in the middle of a refresh
    if (gantt.$root && !_isRefreshing) {
      gantt.render();
    }
  } catch (e) {
    console.error("LoadResourcesData failed:", e);
  }
}
window.LoadResourcesData = LoadResourcesData;

// isFirstChunk: true (the default/non-chunked case - Filtered-mode loads and Default-mode chunk 0)
// means REPLACE everything, exactly like the old single-shot behavior. false (Default-mode chunk
// 1+, see codeunit 50713/page 50620) means APPEND this chunk's items onto what's already loaded,
// without wiping window.DayPlanningsByTask or the accumulator first.
function LoadDayPlanningsData(DayPlanningsJsonTxt, isFirstChunk, hasMore) {
  try {
    if (!DayPlanningsStore) {
      console.warn("LoadDayPlanningsData: DayPlanningsStore not ready yet");
      return;
    }

    var items = _tryParseJson(DayPlanningsJsonTxt);
    if (!items) return;
    if (!Array.isArray(items)) {
      items = items.DayPlannings || items.DayPlannings || items.DayPlannings || [];
    }

    if (isFirstChunk) {
      // rebuild indexes from scratch
      window.DayPlanningsByTask = Object.create(null);
      window.requestJobTaskSet = Object.create(null); // task IDs that have ≥1 Request DayPlanning
    } else if (!window.DayPlanningsByTask) {
      // Defensive: a continuation chunk arriving before any first chunk (shouldn't happen given
      // the AL-side sequencing) - fall back to fresh indexes rather than throwing on undefined.
      window.DayPlanningsByTask = Object.create(null);
      window.requestJobTaskSet = Object.create(null);
    }

    // Key = jobNo + "|" + jobTaskNo  →  matches gantt task.id exactly (pipe separator)
    // (AL DayPlanning.task field uses dash; gantt task.id uses pipe — must use jobNo/jobTaskNo fields)
    for (var i = 0; i < items.length; i++) {
      var x = items[i];
      var jNo  = x.jobNo  || "";
      var jtNo = x.jobTaskNo || "";
      if (!jNo && !jtNo) continue;
      var taskId = jNo + "|" + jtNo;

      if (!window.DayPlanningsByTask[taskId]) {
        window.DayPlanningsByTask[taskId] = [];
      }
      window.DayPlanningsByTask[taskId].push(x);

      if (x.plan_status === "Request") {
        window.requestJobTaskSet[taskId] = true;
      }
    }

    // Parse ONLY this chunk: the store keeps what earlier chunks put there (parse() doesn't clear,
    // and skips ids it already holds), so every record is processed exactly once.
    if (isFirstChunk && DayPlanningsStore.clearAll) DayPlanningsStore.clearAll();
    DayPlanningsStore.parse(items);

    // More chunks pending -> defer the (expensive) full render to the last chunk.
    if (hasMore) return;

    // addTaskLayer will now find the correct DayPlannings via task.id and render black bars
    if (gantt.$root && !_isRefreshing) {
      if (resourcesStore) {
        gantt.render(); // full render including resource panel
      } else {
        gantt.refreshData(); // refresh task bars only (resources not loaded yet)
      }
    }
  } catch (e) {
    console.error("LoadDayPlanningsData failed:", e);
  }
}
window.LoadDayPlanningsData = LoadDayPlanningsData;

// ── Resource-panel background-task result polling ──────────────────────────────────────────
// BC Server rejects any CurrPage.DHXGanttControl2.* call issued directly from
// OnPageBackgroundTaskCompleted/OnPageBackgroundTaskError (confirmed live testing: "attempted to
// issue a client callback on an Automation object... disallowed callback was issued from the
// OnPageBackgroundTaskCompleted or OnPageBackgroundTaskError trigger"). So AL can only stash the
// fetched JSON in plain page vars from that trigger - this poll loop is what actually pulls it
// into the control add-in, via a normal JS-initiated synchronous trigger
// (OnPollResourcePanelResult), which AL answers by calling LoadResourcesData/LoadDayPlanningsData
// itself - from a normal call stack, not the background-task completion - if something is
// pending. Bounded (not indefinite): each NotifyResourcePanelTaskPending() call (fired by AL right
// after every resource-panel EnqueueBackgroundTask) (re)starts a short poll burst that stops on
// its own once the result arrives or a generous timeout elapses, instead of polling forever on
// every open Gantt page.
var _resourcePanelPollTimer = null;
var _resourcePanelPollAttempts = 0;
var _resourcePanelPollActive = false;
var RESOURCE_PANEL_POLL_INTERVAL_MS = 1500;
var RESOURCE_PANEL_POLL_FIRST_MS = 400;
var RESOURCE_PANEL_POLL_MAX_ATTEMPTS = 20; // 20 x 1500ms = 30s generous ceiling

// Same proven shape as src/dhx/request_assignment/wrapper.js's
// NotifyDayTaskLinesTaskPending/_runDayTaskLinesPoll (and src/dhx/projectschedule/wrapper.js's
// NotifySectionsTaskPending) - a self-rescheduling setTimeout that only fires the next
// InvokeExtensibilityMethod once the previous one has actually returned (success or error),
// via the 5-argument (name, args, silent, onSuccess, onError) callback form. A fixed-cadence
// setInterval/setTimeout that fires regardless of whether the prior round trip completed is the
// exact "wrong way" pattern Microsoft's control add-in performance guidance calls out as a
// trigger for the client's "reduced functionality" / unhealthy-add-in warning
// (learn.microsoft.com/dynamics365/business-central/dev-itpro/developer/
// devenv-control-addin-bestpractices). Gates on the SAME shared _resourcePanelInvokeInFlight flag
// (declared near _resourceFilterInfo above) as _ctxShowResources and the reset button - not a
// poll-local flag - because NotifyResourcePanelTaskPending() (re)starting the loop only clears
// the SCHEDULED timer, not a call that's already in flight, whether that in-flight call is an
// earlier poll tick, a task-bar click, or the reset button. A poll-local flag alone would let a
// poll tick collide with an outstanding task-click/reset call and vice versa; only a flag shared
// across all three entry points prevents every combination of overlap. Confirmed live: that
// overlap is what wedges BC's control add-in call bridge and produces the "Working on it..."
// freeze that never clears.
function NotifyResourcePanelTaskPending() {
  try {
    if (_resourcePanelPollTimer) {
      clearTimeout(_resourcePanelPollTimer);
      _resourcePanelPollTimer = null;
    }
    _resourcePanelPollAttempts = 0;
    _resourcePanelPollActive = true;
    _scheduleResourcePanelPoll();
  } catch (e) {
    console.error("NotifyResourcePanelTaskPending failed:", e);
  }
}
window.NotifyResourcePanelTaskPending = NotifyResourcePanelTaskPending;

function _scheduleResourcePanelPoll() {
  if (!_resourcePanelPollActive) return;
  // First tick of a burst fires early (the background task usually finishes fast, so the next
  // chunk isn't left idling a full interval); later ticks keep the normal cadence.
  _resourcePanelPollTimer = setTimeout(_runResourcePanelPoll,
    _resourcePanelPollAttempts === 0 ? RESOURCE_PANEL_POLL_FIRST_MS : RESOURCE_PANEL_POLL_INTERVAL_MS);
}

function _runResourcePanelPoll() {
  _resourcePanelPollTimer = null;
  if (!_resourcePanelPollActive) return;

  _resourcePanelPollAttempts++;
  if (_resourcePanelPollAttempts > RESOURCE_PANEL_POLL_MAX_ATTEMPTS) {
    _resourcePanelPollActive = false; // generous 30s ceiling already elapsed - give up
    return;
  }
  if (!_resourcePanelInvokeStart()) {
    // Some resource-panel round trip (this poll, a task-bar click, or the reset button) is
    // already in flight - reschedule instead of piling another call on top of it.
    _scheduleResourcePanelPoll();
    return;
  }

  var onSettled = function () {
    _resourcePanelInvokeEnd();
    _scheduleResourcePanelPoll();
  };
  try {
    Microsoft.Dynamics.NAV.InvokeExtensibilityMethod(
      "OnPollResourcePanelResult",
      [],
      false,
      onSettled,
      function (e) {
        console.error("OnPollResourcePanelResult poll failed:", e);
        onSettled();
      }
    );
  } catch (e) {
    console.error("OnPollResourcePanelResult poll failed:", e);
    onSettled();
  }
}

// Called by AL (from the OnPollResourcePanelResult trigger handler, via the normal
// LoadResourcesData/LoadDayPlanningsData methods) once a pending result was actually delivered -
// stops the poll burst early instead of waiting out the full timeout.
function StopResourcePanelPolling() {
  _resourcePanelPollActive = false;
  if (_resourcePanelPollTimer) {
    clearTimeout(_resourcePanelPollTimer);
    _resourcePanelPollTimer = null;
  }
}
window.StopResourcePanelPolling = StopResourcePanelPolling;

function UpsertDayPlanning(DayPlanningJsonTxt, upsertIfMissing = true) {
  try {
    var patch = _tryParseJson(DayPlanningJsonTxt);
    if (!patch) return;

    var id = patch.id || patch.Id || patch.key || null;

    if (!id) {
      // build stable id if BC didn’t send one
      id = [
        patch.bcJobNo || "",
        patch.bcJobTaskNo || "",
        patch.work_date || "",
        patch.resource_id || ""
      ].join("|");
      patch.id = id;
    }

    var exists = !!DayPlanningsStore.getItem(id);
    if (!exists) {
      if (!upsertIfMissing) return;
      DayPlanningsStore.addItem(patch);
    } else {
      var current = DayPlanningsStore.getItem(id);
      for (var k in patch) {
        if (!Object.prototype.hasOwnProperty.call(patch, k)) continue;
        current[k] = patch[k];
      }
      DayPlanningsStore.updateItem(id, current);
    }

    resourcesStore.refresh();
    gantt.render();
  } catch (e) {
    console.error("UpsertDayPlanning failed:", e, DayPlanningJsonTxt);
  }
}
window.UpsertDayPlanning = UpsertDayPlanning;

// Incremental update after a Day Planning sub page closes: patches only the inserted/modified
// Day Plannings (and adds any Resource rows they reference that are not in the panel yet), keeps
// the DayPlanningsByTask / requestJobTaskSet indexes in sync, and renders ONCE - instead of
// re-sending and re-parsing the whole panel.
function ApplyDayPlanningChanges(changedJsonTxt, resourcesJsonTxt) {
  try {
    var changed = _tryParseJson(changedJsonTxt) || [];
    var resources = _tryParseJson(resourcesJsonTxt) || [];
    if (!DayPlanningsStore) return;

    if (resourcesStore) {
      for (var r = 0; r < resources.length; r++) {
        var rid = resources[r].key || resources[r].id;
        if (rid && !resourcesStore.getItem(rid)) resourcesStore.addItem(resources[r]);
      }
    }

    var byTask = window.DayPlanningsByTask || (window.DayPlanningsByTask = Object.create(null));
    var reqSet = window.requestJobTaskSet || (window.requestJobTaskSet = Object.create(null));
    var touched = Object.create(null);

    for (var i = 0; i < changed.length; i++) {
      var x = changed[i];
      var id = x.id;
      if (!id) continue;
      var newTask = (x.jobNo || "") + "|" + (x.jobTaskNo || "");
      var current = DayPlanningsStore.getItem(id);
      if (current) {
        var oldTask = (current.jobNo || "") + "|" + (current.jobTaskNo || "");
        var list = byTask[oldTask];
        if (list) {
          var at = list.indexOf(current);
          if (at >= 0) list.splice(at, 1);
        }
        touched[oldTask] = true;
        if (!Object.prototype.hasOwnProperty.call(x, "in_filter")) delete current.in_filter; // flag omitted = in filter
        for (var k in x) {
          if (Object.prototype.hasOwnProperty.call(x, k)) current[k] = x[k];
        }
        DayPlanningsStore.updateItem(id, current);
        x = current;
      } else {
        DayPlanningsStore.addItem(x);
        x = DayPlanningsStore.getItem(id) || x;
      }
      (byTask[newTask] || (byTask[newTask] = [])).push(x);
      touched[newTask] = true;
    }

    for (var t in touched) {
      var items = byTask[t] || [];
      var hasReq = false;
      for (var j = 0; j < items.length; j++) {
        if (items[j].plan_status === "Request") { hasReq = true; break; }
      }
      if (hasReq) reqSet[t] = true; else delete reqSet[t];
    }

    if (resourcesStore && resourcesStore.refresh) resourcesStore.refresh();
    if (DayPlanningsStore.refresh) DayPlanningsStore.refresh();
    if (gantt.$root) gantt.render();
  } catch (e) {
    console.error("ApplyDayPlanningChanges failed:", e);
  }
}
window.ApplyDayPlanningChanges = ApplyDayPlanningChanges;

function DeleteDayPlanning(DayPlanningId) {
  try {
    if (!DayPlanningId) return;
    var id = String(DayPlanningId);
    if (DayPlanningsStore.getItem(id)) {
      DayPlanningsStore.deleteItem(id);
      resourcesStore.refresh();
      gantt.render();
    }
  } catch (e) {
    console.error("DeleteDayPlanning failed:", e, DayPlanningId);
  }
}
window.DeleteDayPlanning = DeleteDayPlanning;


// function InstallDayPlanningLayer() {
//   if (window._DayPlanningLayerInstalled) return;
//   window._DayPlanningLayerInstalled = true;

//   gantt.addTaskLayer(function (task) {
//     const lines = (window.DayPlanningsByTask && window.DayPlanningsByTask[task.id]) || null;
//     console.log("Layer:", task.id, "DayPlannings:", lines?.length || 0);

//     if (!lines || !lines.length) return false;

//     const container = document.createElement("div");

//     // stack multiple per day (and per resource) so you can see all of them
//     const stackSlot = Object.create(null);

//     for (let i = 0; i < lines.length; i++) {
//       const l = lines[i];
//       if (!l.work_date) continue;

//       const from = gantt.date.parseDate(l.work_date, "%Y-%m-%d");
//       const to = gantt.date.add(from, 1, "day");
//       const pos = gantt.getTaskPosition(task, from, to);
//       if (!pos || pos.width <= 0) continue;

//       const key = l.work_date + "|" + (l.resource_id || "");
//       const slot = stackSlot[key] || 0;
//       stackSlot[key] = slot + 1;

//       const el = document.createElement("div");
//       el.className = "DayPlanning-line";
//        // ✅ ADD THESE 2 (and keep task.id as the key)
//       el.setAttribute("data-task-id", task.id);
//       el.setAttribute("data-DayPlanning-id", l.id);
      
//       el.style.left = (pos.left + 1) + "px";
//       el.style.width = Math.max(4, pos.width - 2) + "px";
//       el.style.top = (pos.top + 4 + slot * 10) + "px";
//       el.style.height = "8px";

//       el.title = (l.resource_id || "") + " • " + (l.hours || 0) + "h";

//       container.appendChild(el);
//     }

//     return container;
//   });
// }

function highlightDayPlanning(el) {
  document
    .querySelectorAll(".DayPlanning-line.selected")
    .forEach(x => x.classList.remove("selected"));

  el.classList.add("selected");
}

function _ensureCustomTooltip() {
  let el = document.getElementById("bc_DayPlanning_tooltip");
  if (el) return el;

  el = document.createElement("div");
  el.id = "bc_DayPlanning_tooltip";
  el.style.position = "fixed";
  el.style.zIndex = "999999";
  el.style.display = "none";
  el.style.pointerEvents = "none";
  el.style.maxWidth = "calc(100vw - 16px)"; // wide enough for the Requested/Assigned table incl. Resource names
  el.style.boxSizing = "border-box";
  el.style.overflowX = "auto";
  el.style.padding = "8px 10px";
  el.style.borderRadius = "6px";
  // Background/font colour sourced from codeunit 50609's GetTooltipBackgroundColor/
  // GetTooltipFontColor via SetTooltipColors below (document.documentElement custom
  // properties) - the literal #111/#fff fallbacks only apply before SetTooltipColors has run
  // once.
  el.style.background = "var(--tooltip-bg-color, #111)";
  el.style.color = "var(--tooltip-font-color, #fff)";
  el.style.fontSize = "12px";
  el.style.lineHeight = "1.3";
  el.style.boxShadow = "0 4px 16px rgba(0,0,0,0.35)";
  el.style.whiteSpace = "normal";

  document.body.appendChild(el);
  return el;
}

function _showCustomTooltip(e, html) {
  const tip = _ensureCustomTooltip();
  tip.innerHTML = html;

  // position near mouse, keep inside viewport
  const pad = 12;
  const vw = window.innerWidth;
  const vh = window.innerHeight;

  tip.style.display = "block";
  tip.style.left = "0px";
  tip.style.top = "0px";

  // measure after display
  const w = tip.offsetWidth;
  const h = tip.offsetHeight;

  let x = e.clientX + pad;
  let y = e.clientY + pad;

  if (x + w > vw - 8) x = Math.max(8, vw - w - 8);
  if (y + h > vh - 8) y = Math.max(8, vh - h - 8);

  tip.style.left = x + "px";
  tip.style.top = y + "px";
}

function _hideCustomTooltip() {
  const tip = document.getElementById("bc_DayPlanning_tooltip");
  if (tip) tip.style.display = "none";
}

// Close every hover tooltip (custom marker/link tooltip + native gantt task tooltip) - called when a
// right-click context menu opens so the two don't overlap.
function _hideAllTooltips() {
  _hideCustomTooltip();
  try { gantt.ext.tooltips.tooltip.hide(); } catch (_) {}
}

function GetGanttData() {
  alert('gantt.config.project_start: ' + gantt.config.project_start + '\ngantt.config.project_end: ' + gantt.config.project_end);
}

function SetResourcePanelVisibility(resource_toggle) {
  try {
    if (!gantt_here || typeof gantt === "undefined" || !gantt.$root) {
      console.warn("Gantt not initialized yet");
      return;
    }

    // Use the centralized layout recreation function
    RecreateGanttLayout(resource_toggle);
    
  } catch (e) {
    console.error("SetResourcePanelVisibility failed:", e);
  }
}

// -------------------------------------------------------
// Resource Panel Filter Info (AL -> JS)
// Called by BC to store the filter context shown in tooltip
// -------------------------------------------------------
// jobCaption/taskCaption = "No. - Description" for the tooltip only; job/task stay the raw filters (round-tripped to AL via OnResourceFilterRetrieved).
function SetResourcePanelFilterInfo(jobNo, taskNo, periodFrom, periodTo, skill, resource, jobCaption, taskCaption) {  _resourceFilterInfo = {
    job: jobNo || "",
    task: taskNo || "",
    skill: skill || "",
    resource: resource || "",
    jobCaption: jobCaption || "",
    taskCaption: taskCaption || "",
    periodFrom: periodFrom || "",
    periodTo: periodTo || ""
  };
  _updateResourceHeaderTooltip();
}

// Called by BC to get the active resource filter info — result is sent back via OnResourceFilterRetrieved event
function GetResourceFilter() {
  Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('OnResourceFilterRetrieved', [JSON.stringify(_resourceFilterInfo || {})]);
}
window.GetResourceFilter = GetResourceFilter;

// Called by BC to clear the active resource filter and hide the (ℹ) button
function ClearResourceFilter() {
  _resourceFilterInfo = null;
  _updateResourceHeaderTooltip();
}
window.ClearResourceFilter = ClearResourceFilter;

function _updateResourceHeaderTooltip() {
  try {
    // DHTMLX Gantt layout gives the resource grid cell the class "resourceGrid_cell"
    // (derived from id: "resourceGrid" in the layout config)
    var cell = document.querySelector(".resourceGrid_cell .gantt_grid_head_workload")
            || document.querySelector(".resourceGrid_cell .gantt_grid_scale .gantt_grid_head_cell:last-child");
    if (!cell) {
      // DOM not ready yet (resetLayout() still in progress) — retry once after paint
      setTimeout(_updateResourceHeaderTooltip, 150);
      return;
    }

    // Remove any previously injected filter buttons
    cell.querySelectorAll(".res-filter-icon, .res-filter-reset").forEach(function(el) {
      el.parentNode.removeChild(el);
    });

    if (!_resourceFilterInfo) return;

    // Ensure fixed tooltip popup exists in body (never clipped by overflow:hidden)
    var popup = document.getElementById("res-filter-tooltip-popup");
    if (!popup) {
      popup = document.createElement("div");
      popup.id = "res-filter-tooltip-popup";
      document.body.appendChild(popup);
    }

    // Build tooltip HTML lines
    var fi = _resourceFilterInfo;
    var lines = ["<b>Filter applied:</b>"];
    if (fi.job) lines.push("Job = " + _escHtml(fi.jobCaption || fi.job));
    if (fi.task) lines.push("Task = " + _escHtml(fi.taskCaption || fi.task));
    if (fi.skill) lines.push("Skill = " + _escHtml(fi.skill));
    if (fi.resource) lines.push("Resource = " + _escHtml(fi.resource));
    if (fi.periodFrom || fi.periodTo)
      lines.push(" " + _escHtml(fi.periodFrom) + " to " + _escHtml(fi.periodTo));
    popup.innerHTML = lines.join("<br/>");

    // (ℹ) Info button — hover shows filter details, no click action
    var infoBtn = document.createElement("button");
    infoBtn.className = "res-filter-icon";
    // Same inline SVG funnel glyph as the main grid's (funnel) filter button
    // (_updateGanttFilterToolbar), for visual consistency between the two icon pairs.
    infoBtn.innerHTML =
      '<img src="' + Microsoft.Dynamics.NAV.GetImageResource('images/filter_image.png') + '" style="width:20px;height:20px;vertical-align:middle;pointer-events:none;">';
    infoBtn.style.cssText = "background:transparent;border:none;border-radius:0;padding:0;line-height:0;margin-left:6px;cursor:default;vertical-align:middle;display:inline-block;";

    infoBtn.addEventListener("mouseenter", function(e) {
      popup.style.display = "block";
      _positionResFilterTooltip(e);
    });
    infoBtn.addEventListener("mousemove", function(e) {
      _positionResFilterTooltip(e);
    });
    infoBtn.addEventListener("mouseleave", function() {
      popup.style.display = "none";
    });

    cell.appendChild(infoBtn);
  } catch (e) {
    console.error("_updateResourceHeaderTooltip failed:", e);
  }
}

function _positionResFilterTooltip(e) {
  var popup = document.getElementById("res-filter-tooltip-popup");
  if (!popup) return;
  var pad = 14;
  var vw = window.innerWidth;
  var vh = window.innerHeight;
  var w = popup.offsetWidth;
  var h = popup.offsetHeight;
  var x = e.clientX + pad;
  var y = e.clientY + pad;
  if (x + w > vw - 8) x = e.clientX - w - pad;
  if (y + h > vh - 8) y = e.clientY - h - pad;
  popup.style.left = x + "px";
  popup.style.top  = y + "px";
}

// -------------------------------------------------------
// Main grid Job/Job Task filter (AL <-> JS)
// Distinct from the resource-panel filter info above (_resourceFilterInfo /
// SetResourcePanelFilterInfo / OnResetResourceFilter), which only displays context for
// a filter applied elsewhere. This one drives the actual task list: the (funnel) button
// is always shown in the "Task name" grid column header, immediately after the
// collapse/expand-all icon, and opens a BC filter dialog; once applied, a (✕) reset button
// appears next to it. Mirrors the wiring added for the Task Scheduler page
// (src/dhx/projectschedule/wrapper.js: setupFilterToolbar/SetTaskFilterInfo).
// -------------------------------------------------------
function SetGanttTaskFilterInfo(jobNo, taskNo, periodFrom, periodTo, skill, resource) {
  if (!jobNo && !taskNo && !skill && !resource) {
    _ganttTaskFilterInfo = null;
  } else {
    _ganttTaskFilterInfo = {
      job: jobNo || "",
      task: taskNo || "",
      skill: skill || "",
      resource: resource || "",
      periodFrom: periodFrom || "",
      periodTo: periodTo || ""
    };
  }
  _updateGanttFilterToolbar();
}
window.SetGanttTaskFilterInfo = SetGanttTaskFilterInfo;

// AL-callable: SetBarFontColor - applies "Daily Optimizer Setup"."Bar Font Color" (via codeunit
// 50609's GetBarFontColor) uniformly to every task bar's on-bar label text (.gantt_task_content,
// see the matching override in style.css). Scoped to the #gantt_here container only, so it can't
// leak onto anything outside the chart. Does NOT affect .gantt_tooltip text - hover/tooltip
// popups have their own separate setting, see SetTooltipColors below.
function SetBarFontColor(fontColorHex) {
  var root = document.getElementById("gantt_here");
  if (!root) return;
  if (fontColorHex) root.style.setProperty("--bar-font-color", fontColorHex);
}
window.SetBarFontColor = SetBarFontColor;

// AL-callable: SetDayOffColors - applies "Daily Optimizer Setup"."Weekend Color"/"Holiday Color"
// (via codeunit 50609's GetWeekendColor/GetHolidayColor) to the .weekend/.holiday cell shading
// (see the matching var(--gantt-weekend-color)/var(--gantt-holiday-color) in style.css). Scoped
// to the #gantt_here container only, same convention as SetBarFontColor above.
function SetDayOffColors(weekendColorHex, holidayColorHex) {
  var root = document.getElementById("gantt_here");
  if (!root) return;
  if (weekendColorHex) root.style.setProperty("--gantt-weekend-color", weekendColorHex);
  if (holidayColorHex) root.style.setProperty("--gantt-holiday-color", holidayColorHex);
}
window.SetDayOffColors = SetDayOffColors;

// AL-callable: SetGanttTaskBarDefaults - applies "Daily Optimizer Setup"."GTB *" fields (via
// codeunit 50609's GetGanttTaskBar* getters) as the GLOBAL default look for every task bar's
// border/progress-fill/font/height. "GTB Color" (fill) is NOT a param here - codeunit 50613
// already resolves it server-side into each task's own "color" JSON field, same as its
// existing task-type/per-task overrides, so there is nothing to do for it client-side.
// borderColorHex/fontColorHex/fontSizePx/heightPx arrive '' or 0 only if BC's own Get*
// getter itself returned blank (shouldn't normally happen - those getters always fall back to
// a built-in default - see codeunit 50609), so the `if` guards here are just defensive.
// progressColorHex is the one field allowed to genuinely be '' (no override configured) -
// that's the signal to keep computing each task's progress colour dynamically, see onTaskLoading.
function SetGanttTaskBarDefaults(borderColorHex, progressColorHex, fontColorHex, fontSizePx, heightPx) {
  var root = document.getElementById("gantt_here");
  if (!root) return;
  if (borderColorHex) root.style.setProperty("--gtb-border-color", borderColorHex);
  _gtbProgressOverride = progressColorHex || "";
  // Deliberately writes to the SAME --bar-font-color custom property that SetBarFontColor above
  // already sets (not a new --gtb-font-color var) - codeunit 50609's GetGanttTaskBarFontColor()
  // already resolves "GTB Font Color if set, else Bar Font Color" server-side, so the value
  // arriving here is already final. Called right after SetBarFontColor in page 50620's
  // LoadAllData, so this is a harmless no-op re-apply when "GTB Font Color" is blank, and the
  // intended override when it's set.
  if (fontColorHex) root.style.setProperty("--bar-font-color", fontColorHex);
  if (fontSizePx) root.style.setProperty("--gtb-font-size", fontSizePx + "px");
  if (heightPx) {
    // Reassigns gantt.config.task_height on top of the safe-default fallback set earlier in
    // init (see `gantt.config.task_height = gantt.config.task_height || 13` above) - same
    // layering convention as SetDayOffColors layering on top of style.css's own CSS defaults
    // rather than replacing them. Runs every LoadAllData, so a setup change takes effect on
    // the next refresh too.
    gantt.config.task_height = heightPx;
  }
}
window.SetGanttTaskBarDefaults = SetGanttTaskBarDefaults;

// AL-callable: SetTooltipColors - applies "Daily Optimizer Setup"."Tooltip Background Color"/
// "Tooltip Font Color" (via codeunit 50609's GetTooltipBackgroundColor/GetTooltipFontColor) to
// every hover/tooltip popup this add-in renders: the vendored .gantt_tooltip (style.css),
// #bc_DayPlanning_tooltip (_ensureCustomTooltip above), and #res-filter-tooltip-popup/
// #gnt-filter-tooltip-popup (this file's own injected <style> block). Set on
// document.documentElement rather than #gantt_here - all four of these popups are appended at
// document.body level (or read inline styles set at that scope), outside #gantt_here's own DOM
// subtree, so the custom property must live on a common ancestor of all of them.
function SetTooltipColors(backgroundColorHex, fontColorHex) {
  var root = document.documentElement;
  if (backgroundColorHex) root.style.setProperty("--tooltip-bg-color", backgroundColorHex);
  if (fontColorHex) root.style.setProperty("--tooltip-font-color", fontColorHex);
}
window.SetTooltipColors = SetTooltipColors;

// The filter buttons/tooltips below are DOM we inject by hand into two different header cells -
// the main grid's "Task name" column header (.gnt-filter-icon, from _updateGanttFilterToolbar)
// and the resource panel's header (.res-filter-icon/.res-filter-reset, from
// _updateResourceHeaderTooltip) - normally kept alive by re-running both on every onGanttRender.
// Dragging the resizer between the main Gantt and the resource panel (or the grid/timeline
// splitter, in either panel) re-renders just the affected header through DHTMLX's own layout
// module - which doesn't fire onGanttRender - wiping our injected buttons out without anything
// re-adding them (BUG: "move top border of resource panel then filter controls disappear" - this
// hits both the main grid's funnel icon AND the resource panel's own (i)/(x) icons independently,
// so both must be checked). Rather than chase every DHTMLX-internal resize code path that can
// cause this, self-heal: watch both headers for their buttons going missing and re-inject.
var _filterToolbarWatcherBusy = false;
function _installGanttFilterToolbarWatcher() {
  if (document._ganttFilterToolbarWatcherInstalled) return;
  document._ganttFilterToolbarWatcherInstalled = true;
  var target = document.getElementById("gantt_here") || document.body;
  var observer = new MutationObserver(function() {
    if (_filterToolbarWatcherBusy) return;

    var needsMainToolbar = false;
    var collapseIcon = document.querySelector(".gantt-collapseall-icon");
    if (collapseIcon && !collapseIcon.parentElement.querySelector(".gnt-filter-icon")) {
      needsMainToolbar = true;
    }

    var needsResourceToolbar = false;
    if (_resourceFilterInfo) {
      var resCell = document.querySelector(".resourceGrid_cell .gantt_grid_head_workload")
              || document.querySelector(".resourceGrid_cell .gantt_grid_scale .gantt_grid_head_cell:last-child");
      if (resCell && !resCell.querySelector(".res-filter-icon")) {
        needsResourceToolbar = true;
      }
    }

    if (!needsMainToolbar && !needsResourceToolbar) return;

    _filterToolbarWatcherBusy = true;
    if (needsMainToolbar) _updateGanttFilterToolbar();
    if (needsResourceToolbar) _updateResourceHeaderTooltip();
    setTimeout(function() { _filterToolbarWatcherBusy = false; }, 0);
  });
  observer.observe(target, { childList: true, subtree: true });
}

function _updateGanttFilterToolbar() {
  try {
    // Anchor on the collapse/expand-all icon (unique to the main grid's "Task name" column
    // header, not the resource panel) and inject the filter button right after it.
    var collapseIcon = document.querySelector(".gantt-collapseall-icon");
    if (!collapseIcon) {
      // DOM not ready yet (resetLayout() still in progress) — retry once after paint
      setTimeout(_updateGanttFilterToolbar, 150);
      return;
    }
    var cell = collapseIcon.parentElement;
    cell.classList.add("gnt-filter-toolbar-host");

    // Remove any previously injected filter buttons
    cell.querySelectorAll(".gnt-filter-icon, .gnt-filter-reset").forEach(function(el) {
      el.parentNode.removeChild(el);
    });

    // Ensure fixed tooltip popup exists in body (never clipped by overflow:hidden)
    var popup = document.getElementById("gnt-filter-tooltip-popup");
    if (!popup) {
      popup = document.createElement("div");
      popup.id = "gnt-filter-tooltip-popup";
      document.body.appendChild(popup);
    }

    // Build tooltip content without innerHTML string-building (user-controlled values)
    var fi = _ganttTaskFilterInfo;
    popup.innerHTML = "";
    var titleEl = document.createElement("b");
    titleEl.textContent = fi ? "Filter applied:" : "Click to filter by Resource / Job / Job Task";
    popup.appendChild(titleEl);
    if (fi) {
      if (fi.job) {
        popup.appendChild(document.createElement("br"));
        popup.appendChild(document.createTextNode("Job = " + fi.job));
      }
      if (fi.task) {
        popup.appendChild(document.createElement("br"));
        popup.appendChild(document.createTextNode("Task = " + fi.task));
      }
      if (fi.resource) {
        popup.appendChild(document.createElement("br"));
        popup.appendChild(document.createTextNode("Resource = " + fi.resource));
      }
      if (fi.skill) {
        popup.appendChild(document.createElement("br"));
        popup.appendChild(document.createTextNode("Skill = " + fi.skill));
      }
      if (fi.periodFrom || fi.periodTo) {
        popup.appendChild(document.createElement("br"));
        popup.appendChild(document.createTextNode(" " + (fi.periodFrom || "") + " to " + (fi.periodTo || "")));
      }
    }

    // (funnel) Filter button — always visible; opens the BC filter popup. Inline SVG
    // (self-contained, no network fetch) instead of an external icon asset.
    var filterBtn = document.createElement("button");
    filterBtn.className = "gnt-filter-icon";
    filterBtn.innerHTML =
      '<img src="' + Microsoft.Dynamics.NAV.GetImageResource('images/filter_image.png') + '" style="width:20px;height:20px;vertical-align:middle;pointer-events:none;">';
    filterBtn.style.cssText = "background:transparent;border:none;border-radius:0;padding:0;line-height:0;margin-left:6px;cursor:pointer;vertical-align:middle;display:inline-block;opacity:" + (fi ? "1" : "0.6") + ";";

    filterBtn.addEventListener("mouseenter", function(e) {
      popup.style.display = "block";
      _positionGanttFilterTooltip(e);
    });
    filterBtn.addEventListener("mousemove", function(e) {
      _positionGanttFilterTooltip(e);
    });
    filterBtn.addEventListener("mouseleave", function() {
      popup.style.display = "none";
    });
    filterBtn.addEventListener("click", function(e) {
      e.stopPropagation();
      popup.style.display = "none";
      Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OnGanttFilterIconClick", []);
    });

    // Place right after the collapse/expand-all icon, ahead of the "Task name" label.
    collapseIcon.insertAdjacentElement("afterend", filterBtn);

    // (✕) Reset button — only shown once a filter is applied
    if (fi) {
      var resetBtn = document.createElement("button");
      resetBtn.className = "gnt-filter-reset";
      resetBtn.title = "Click to Reset Filter";
      resetBtn.innerHTML = '<img src="' + Microsoft.Dynamics.NAV.GetImageResource('images/Remove_Filter_image.png') + '" style="width:20px;height:20px;vertical-align:middle;pointer-events:none;">';
      resetBtn.style.cssText = "background:transparent;border:none;border-radius:0;padding:0;line-height:0;margin-left:4px;cursor:pointer;vertical-align:middle;display:inline-block;";

      resetBtn.addEventListener("click", function(e) {
        e.stopPropagation();
        popup.style.display = "none";
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OnGanttClearTaskFilter", []);
      });

      filterBtn.insertAdjacentElement("afterend", resetBtn);
    }
  } catch (e) {
    console.error("_updateGanttFilterToolbar failed:", e);
  }
}

function _positionGanttFilterTooltip(e) {
  var popup = document.getElementById("gnt-filter-tooltip-popup");
  if (!popup) return;
  var pad = 14;
  var vw = window.innerWidth;
  var vh = window.innerHeight;
  var w = popup.offsetWidth;
  var h = popup.offsetHeight;
  var x = e.clientX + pad;
  var y = e.clientY + pad;
  if (x + w > vw - 8) x = e.clientX - w - pad;
  if (y + h > vh - 8) y = e.clientY - h - pad;
  popup.style.left = x + "px";
  popup.style.top  = y + "px";
}

function _escHtml(str) {
  return String(str || "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

// -------------------------------------------------------
// LoadHolidaysData - called from BC with Base Calendar non-working days
// JSON: [{ "date": "2026-01-01", "description": "New Year", "type": "holiday" }, ...]
// -------------------------------------------------------
function LoadHolidaysData(holidaysJsonTxt) {
  _ganttHolidays = {};
  try {
    var data = JSON.parse(holidaysJsonTxt || "[]");
    if (Array.isArray(data)) {
      data.forEach(function(h) {
        if (h.date) _ganttHolidays[h.date] = h.description || "Holiday";
      });
    }
  } catch (e) {
    console.error("LoadHolidaysData parse error:", e);
  }
  // Re-render so the new highlighting takes effect immediately
  if (gantt && typeof gantt.render === "function") {
    gantt.render();
  }
}
window.LoadHolidaysData = LoadHolidaysData;