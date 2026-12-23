var fqr_skills = [];
var fqr_templates = [];
var fqr_excluded = {};
var ISO_WEEKDAYS = [["Mon", 1], ["Tue", 2], ["Wed", 3], ["Thu", 4], ["Fri", 5], ["Sat", 6], ["Sun", 7]];

function fqrId(id) { return document.getElementById(id); }
function fqrEsc(s) { return String(s == null ? "" : s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/"/g, "&quot;"); }

function BOOT() {
    (document.getElementById("controlAddIn") || document.body).innerHTML =
        '<div class="fqr-row">' +
        '<div class="fqr-field"><label>Skill</label><select id="fqrSkill"></select></div>' +
        '<div class="fqr-field"><label>Work-Hour Template</label><select id="fqrTemplate"></select></div>' +
        '<div class="fqr-field fqr-days"><label>Exclude days</label><div class="fqr-exclude-grid" id="fqrDays"></div></div>' +
        '<div class="fqr-field"><label>Start Date</label><input type="date" lang="en-GB" id="fqrStart"></div>' +
        '<div class="fqr-field"><label>End Date</label><input type="date" lang="en-GB" id="fqrEnd"></div>' +
        '<div class="fqr-field"><label>Number of people</label><input type="number" min="1" step="1" value="1" id="fqrPeople"></div>' +
        '</div>';
    fqrId("fqrSkill").onchange = notifyChanged;
    fqrId("fqrStart").onchange = notifyChanged;
    fqrId("fqrEnd").onchange = notifyChanged;
    fqrId("fqrPeople").onchange = notifyChanged;
    fqrId("fqrTemplate").onchange = function () {
        renderExcludeGrid(fqrId("fqrTemplate").value);
        fillDatesFromTemplate(fqrId("fqrTemplate").value);
        notifyChanged();
    };
    Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("ControlReady", []);
}

function Init(skillsJson, templatesJson, defaultSkill, defaultTemplate) {
    fqr_skills = JSON.parse(skillsJson || "[]");
    fqr_templates = JSON.parse(templatesJson || "[]");
    populateSelect("fqrSkill", fqr_skills, "Select skill...");
    populateSelect("fqrTemplate", fqr_templates, "Select template...");
    fqrId("fqrSkill").value = defaultSkill || "";
    if (fqrId("fqrSkill").value !== (defaultSkill || "")) fqrId("fqrSkill").value = "";
    fqrId("fqrTemplate").value = defaultTemplate || "";
    if (fqrId("fqrTemplate").value !== (defaultTemplate || "")) fqrId("fqrTemplate").value = "";
    fqr_excluded = {};
    renderExcludeGrid(fqrId("fqrTemplate").value);
    fillDatesFromTemplate(fqrId("fqrTemplate").value);
    notifyChanged();
}

function populateSelect(selectId, items, placeholder) {
    fqrId(selectId).innerHTML = '<option value="">' + fqrEsc(placeholder) + '</option>' + items.map(function (it) {
        return '<option value="' + fqrEsc(it.code) + '">' + fqrEsc(it.description || it.code) + '</option>';
    }).join("");
}

function activeWeekdaySet(templateCode) {
    var tmpl = fqr_templates.find(function (t) { return t.code === templateCode; });
    var allowed = {};
    if (!tmpl || !tmpl.activeWeekdays) return allowed;
    tmpl.activeWeekdays.split("|").forEach(function (w) {
        var n = parseInt(w, 10);
        if (!isNaN(n)) allowed[n] = true;
    });
    return allowed;
}

function renderExcludeGrid(templateCode) {
    var allowed = activeWeekdaySet(templateCode);
    var host = fqrId("fqrDays");
    host.innerHTML = ISO_WEEKDAYS.map(function (pair) {
        var wd = pair[1];
        return '<button type="button" class="fqr-daytoggle' + (fqr_excluded[wd] ? ' fqr-excluded' : '') + '" data-wd="' + wd + '"' + (allowed[wd] ? "" : " disabled") + '>' + pair[0] + '</button>';
    }).join("");
    host.querySelectorAll(".fqr-daytoggle:not(:disabled)").forEach(function (btn) {
        btn.addEventListener("click", function () {
            var wd = Number(btn.dataset.wd);
            if (fqr_excluded[wd]) delete fqr_excluded[wd]; else fqr_excluded[wd] = true;
            renderExcludeGrid(templateCode);
            notifyChanged();
        });
    });
}

function isoDateOnly(d) {
    return d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0") + "-" + String(d.getDate()).padStart(2, "0");
}

// Start = today; End = the Nth active day from today, N = number of active weekdays in the template.
function fillDatesFromTemplate(templateCode) {
    if (!templateCode) { fqrId("fqrStart").value = ""; fqrId("fqrEnd").value = ""; return; }
    var active = activeWeekdaySet(templateCode);
    var n = Object.keys(active).length;
    var d = new Date();
    fqrId("fqrStart").value = isoDateOnly(d);
    var counted = 0;
    while (n > 0) {
        if (active[d.getDay() || 7]) { counted++; if (counted === n) break; }
        d.setDate(d.getDate() + 1);
    }
    fqrId("fqrEnd").value = isoDateOnly(d);
}

function notifyChanged() {
    var payload = {
        skill: fqrId("fqrSkill").value,
        template: fqrId("fqrTemplate").value,
        excludedWeekdays: Object.keys(fqr_excluded).sort(function (a, b) { return a - b; }).join(","),
        startDate: fqrId("fqrStart").value,
        endDate: fqrId("fqrEnd").value,
        noOfPeople: parseInt(fqrId("fqrPeople").value, 10) || 0
    };
    Microsoft.Dynamics.NAV.InvokeExtensibilityMethod("OnValuesChanged", [JSON.stringify(payload)]);
}
