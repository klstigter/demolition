/* Floating demand (Floating Requests pass 2): section 2 of the Capacity Planning Overview shows the
 * FLOATING requests of the task instead of the actual Day Planning occurrences.
 *
 * Identity everywhere is the slot id (Floating Request Entry No.), never an array index or a label.
 * The server owns all placement: a drop raises ONE OnSaveFloatingPlacement event, AL validates and
 * writes, and the next SetPlanningData redraws from the server. Local state is never mutated by a
 * drop, so a failed save (BC shows the error) automatically leaves the last saved placement visible.
 *
 * The code is split in two parts:
 *  1) CPOFloating - pure functions (no DOM, no class) that are unit tested with node
 *     (test/js/floating_demand.test.js): the move plan (offset preserving group shift, skill
 *     compatibility, locks, collisions), the new-request layer of the graph, the shortage lines of the
 *     acceptance dialog and the save payload.
 *  2) The CapacityPlanningOverview.prototype overrides. Every override is a no-op wrapper when the
 *     payload has no "floatingSlots" (page 50724, the dashboard, never loads this file anyway). */
(function (root) {
    'use strict';
    const F = {};

    /// Effective date of a slot (yyyy-MM-dd or ''): proposed date, else the fixed requested date, else the date its
    /// relative workday maps to for the current anchor. An accepted slot shows where it was accepted.
    F.effectiveDate = function (s) {
        if (!s) return '';
        if (s.status === 'Accepted') return s.proposedDate || s.requestedDate || '';
        return s.proposedDate || (s.dateLocked && s.requestedDate) || s.mappedDate || '';
    };

    /// Move plan of a drop. o = {occ, blockers, seqs, selected:Set(keys), grabbedUnres, from, target, targetRow,
    /// single, dateCount}. occ = [{key,index|null,skill,job,task,seqIndex,fixed,unres}] (outstanding slots only; index
    /// is the calendar day index, may be outside the window, null for an undated slot); blockers = [{seqIndex,index}]
    /// (accepted slots: they occupy their cell); seqs = [{skill,job,task}]. A group moves by the same number of
    /// calendar days (offsets preserved); date-locked slots and slots outside the window stay; a single slot may also
    /// change sequence (same skill/job/task only): "seq:<i>" or "new:<skill>" (new sequence).
    F.planMoves = function (o) {
        const fail = function (m) { return { valid: false, changed: false, transfer: false, message: m, moves: [], delta: 0, selected: o.selected, all: o.occ }; };
        const moved = o.occ.filter(function (x) { return o.selected.has(x.key); });
        if (!moved.length) return fail('No time slots selected.');
        if (!(o.target >= 0 && o.target < o.dateCount)) return fail('Choose a date within the planning window.');
        if (o.targetRow === 'outside') return fail('Drop the time slot inside the date grid.');
        const delta = o.grabbedUnres ? 0 : o.target - o.from;
        const single = !!o.single && moved.length === 1;
        let dest = null;
        if (single) {
            const x = moved[0], tr = String(o.targetRow || '');
            if (tr.indexOf('seq:') === 0) {
                const j = Number(tr.slice(4)), s = o.seqs[j];
                if (!s) return fail('Choose a sequence row.');
                if (s.skill !== x.skill || s.job !== x.job || s.task !== x.task) return fail('Different skill: a time slot can only move within its own skill.');
                if (j !== x.seqIndex) dest = { seqIndex: j, toNew: false };
            } else if (tr.indexOf('new:') === 0) {
                if (tr.slice(4) !== x.skill) return fail('Different skill: a time slot can only move within its own skill.');
                dest = { seqIndex: null, toNew: true };
            }
        }
        const moves = [];
        for (const x of moved) {
            let next = null;
            if (x.unres) { if (o.grabbedUnres) next = o.target; }
            else if (!o.grabbedUnres) next = x.index + delta;
            const inWindow = x.index !== null && x.index >= 0 && x.index < o.dateCount;
            if (next !== null && !x.unres && !inWindow) {
                if (!single) next = null; // hidden slot of a group: stays
                else return fail('Part of the selection would move outside the planning window.');
            }
            if (x.fixed && next !== null && next !== x.index) {
                if (single) return fail('This time slot has a fixed (locked) date and cannot move to another date.');
                next = null;
            }
            if (next !== null && (next < 0 || next >= o.dateCount)) return fail('Part of the selection would move outside the planning window.');
            const dateChanged = next !== null && next !== x.index;
            // every selected slot has an entry (the drag ghosts need them); only entries with moved=true are saved
            moves.push({ x: x, next: next === null ? x.index : next, seqIndex: dest && !dest.toNew ? dest.seqIndex : x.seqIndex, toNew: !!(dest && dest.toNew), dateChanged: dateChanged, transfer: !!dest, moved: dateChanged || !!dest });
        }
        const movedKeys = new Set(moves.filter(function (m) { return m.moved; }).map(function (m) { return m.x.key; }));
        const occupied = new Set();
        o.occ.forEach(function (x) { if (x.index !== null && !movedKeys.has(x.key)) occupied.add(x.seqIndex + '|' + x.index); });
        (o.blockers || []).forEach(function (b) { occupied.add(b.seqIndex + '|' + b.index); });
        for (const m of moves) {
            if (!m.moved || m.toNew || m.next === null) continue;
            const k = m.seqIndex + '|' + m.next;
            if (occupied.has(k)) return fail('A time slot is already present in that sequence on the target day.');
            occupied.add(k);
        }
        const changed = moves.some(function (m) { return m.moved; });
        return { valid: true, changed: changed, transfer: moves.length === 1 && moves[0].transfer, message: '', moves: moves, delta: delta, selected: o.selected, all: o.occ };
    };

    /// New-request layer of the graph: one {skill: hours} map per day from the slots at their current positions.
    /// items = [{index|null, skill, hours}]; undated or out-of-window slots add nothing.
    F.newRequestByDay = function (items, dayCount, skills) {
        const extra = [];
        for (let i = 0; i < dayCount; i++) { const o = {}; (skills || []).forEach(function (s) { o[s] = 0; }); extra.push(o); }
        items.forEach(function (it) {
            if (it.index === null || it.index === undefined || it.index < 0 || it.index >= dayCount) return;
            extra[it.index][it.skill] = (extra[it.index][it.skill] || 0) + (Number(it.hours) || 0);
        });
        return extra;
    };

    /// Shortage lines of the acceptance dialog: days where existing + new request exceeds the capacity and that
    /// carry a selected slot. rows = [{index, shortage}], selected = [{index, skill}] -> [{index, shortage, skills}].
    F.shortageLines = function (rows, selected) {
        const out = [];
        rows.forEach(function (r) {
            if (!(r.shortage > 0)) return;
            const skills = [];
            selected.forEach(function (s) { if (s.index === r.index && skills.indexOf(s.skill) < 0) skills.push(s.skill); });
            if (skills.length) out.push({ index: r.index, shortage: r.shortage, skills: skills });
        });
        return out;
    };

    /// Save payload of OnSaveFloatingPlacement: [{id,version,proposedDate,proposedStart,proposedEnd,toSequenceNo?}].
    /// Times keep the proposed times, else the requested times (both or none); toSequenceNo only for a sequence move
    /// (0 = new sequence).
    F.placementPayload = function (moves, isoOfIndex, seqNoOf) {
        return moves.filter(function (m) { return m.moved; }).map(function (m) {
            const s = m.x.slot;
            let start = s.proposedStart || s.reqStart || '', end = s.proposedEnd || s.reqEnd || '';
            if (!(start && end)) { start = ''; end = ''; }
            const row = { id: s.id, version: s.version, proposedDate: isoOfIndex(m.next), proposedStart: start, proposedEnd: end };
            if (m.transfer) row.toSequenceNo = m.toNew ? 0 : seqNoOf(m.seqIndex);
            return row;
        });
    };

    /// Scrollbar carry: new day index per selected slot when the view scrolls delta days. o = {items:[{key, seqIndex,
    /// index}], delta, dateCount, isOff(index), occupied:Set('seqIndex|index') of the other slots}. The earliest slot
    /// goes delta days (a non-working day moves on to the next working day in the scroll direction); that is W working
    /// days, and EVERY slot moves W working days, so the working-day spacing of the group is kept (no gaps). An
    /// occupied cell moves on to the next free working day. Returns a Map key -> index, or null when a slot would leave
    /// the planning window.
    F.carryPlan = function (o) {
        const dir = o.delta < 0 ? -1 : 1;
        const inWin = function (i) { return i >= 0 && i < o.dateCount; };
        const lead = Math.min.apply(null, o.items.map(function (x) { return x.index; }));
        let t = lead + o.delta;
        while (inWin(t) && o.isOff(t)) t += dir;
        if (!inWin(t)) return null;
        let w = 0;
        for (let i = lead; i !== t; i += dir) if (!o.isOff(i + dir)) w++;
        const taken = new Set(o.occupied);
        const out = new Map();
        const items = o.items.slice().sort(function (a, b) { return dir * (a.index - b.index); });
        for (const x of items) {
            let i = x.index, n = w;
            while (n > 0) { i += dir; if (!inWin(i)) return null; if (!o.isOff(i)) n--; }
            while (taken.has(x.seqIndex + '|' + i) || o.isOff(i)) { i += dir; if (!inWin(i)) return null; }
            taken.add(x.seqIndex + '|' + i);
            out.set(x.key, i);
        }
        return out;
    };

    /// Date of a slot that counts in the month strip; '' for accepted and undated slots, same as the Total order row.
    F.stripDate = function (s) { return s.status === 'Accepted' ? '' : F.effectiveDate(s); };

    /// Month strip: the number of sequences with an outstanding slot per date (yyyy-MM-dd).
    F.sequencesByDate = function (slots) {
        const byDate = new Map();
        slots.forEach(function (s) {
            const date = F.stripDate(s);
            if (!date) return;
            if (!byDate.has(date)) byDate.set(date, new Set());
            byDate.get(date).add(s.seqIndex);
        });
        return new Map([...byDate].map(function (e) { return [e[0], e[1].size]; }));
    };

    /// First and last month (yyyy-MM) of the strip: the months that carry slots, at least two, widened by Add Month.
    F.monthSpan = function (dates, before, after) {
        const sorted = dates.slice().sort();
        const shift = function (month, n) {
            const total = Number(month.slice(0, 4)) * 12 + Number(month.slice(5, 7)) - 1 + n;
            return Math.floor(total / 12) + '-' + String(total % 12 + 1).padStart(2, '0');
        };
        const first = sorted[0].slice(0, 7);
        let last = sorted[sorted.length - 1].slice(0, 7);
        if (first === last) last = shift(last, 1);
        return { first: shift(first, -before), last: shift(last, after) };
    };

    /// Visible window (yyyy-MM-dd) widened to include from..to; it never gets narrower.
    F.widenWindow = function (start, end, from, to) {
        const first = from < start ? from : start, last = to > end ? to : end;
        return { start: first, end: last, days: Math.round((Date.parse(last) - Date.parse(first)) / 86400000) + 1 };
    };

    root.CPOFloating = F;
    if (typeof module !== 'undefined' && module.exports) module.exports = F;
})(typeof globalThis !== 'undefined' ? globalThis : this);

if (typeof CapacityPlanningOverview !== 'undefined') (function () {
    'use strict';
    const P = CapacityPlanningOverview.prototype;
    const F = CPOFloating;
    const ICON_LOCK = '\uD83D\uDD12 ';
    const ICON_WARN = '\u26A0 ';
    const wrap = function (name, fn) {
        const orig = P[name];
        P[name] = function () {
            const args = Array.prototype.slice.call(arguments);
            if (!this.fl) return orig ? orig.apply(this, args) : undefined;
            return fn.apply(this, [orig].concat(args));
        };
    };
    const hoursText = function (n) { return (Math.round((Number(n) || 0) * 100) / 100) + 'h'; };

    // ------------------------------------------------------------------ state

    /// Builds the floating state from the payload (called before the base applyPlanningData renders).
    P.prepareFloating = function (json) {
        const root = document.getElementById(this.containerId);
        if (!json || !Array.isArray(json.floatingSlots)) {
            this.fl = null;
            if (root) root.classList.remove('cpo-fl-mode');
            return;
        }
        const slots = json.floatingSlots.map(function (s) { return Object.assign({}, s, { savedProposedDate: s.proposedDate || '', savedSequenceNo: Number(s.sequenceNo) || 0 }); });
        // a wider window reloads the page data: keep the moves that are shown but not accepted yet
        (this._flWindowChange ? this._flWindowChange.moves : []).forEach(function (m) {
            const s = slots.find(function (x) { return x.id === m.id && x.version === m.version && x.status !== 'Accepted'; });
            if (s) Object.assign(s, m);
        });
        const seqs = [], seqIndexByKey = {};
        slots.slice().sort(function (a, b) {
            return String(a.skill).localeCompare(String(b.skill)) || (Number(a.sequenceNo) || 0) - (Number(b.sequenceNo) || 0);
        }).forEach(function (s) {
            const key = s.skill + '|' + (Number(s.sequenceNo) || 0);
            if (seqIndexByKey[key] === undefined) {
                seqIndexByKey[key] = seqs.length;
                seqs.push({ key: key, job: s.job, task: s.task, skill: s.skill, sequenceNo: Number(s.sequenceNo) || 0, viewNew: !!s.viewNew });
            }
            s.seqIndex = seqIndexByKey[key];
        });
        this.fl = { slots: slots, seqs: seqs, anchor: json.anchorDate || '', workday1: json.anchorWorkday1 || '' };
        if (this._flLocked === undefined) this._flLocked = false;
        this.demandExpandNewSkills = true; // sequence rows are the drop targets: show them for a new skill
        if (root) root.classList.add('cpo-fl-mode');
    };

    P.floatSlotById = function (id) {
        return this.fl ? this.fl.slots.find(function (s) { return s.id === id; }) : null;
    };
    P.floatKey = function (s) { return 'f' + s.id; };
    P.floatIndexOf = function (s) {
        const d = F.effectiveDate(s);
        return d ? this.dayIndex(cpoParseDateOnly(d)) : null;
    };
    P.floatIso = function (idx) { return this.dates[idx] ? cpoFormatDateOnly(this.dates[idx]) : ''; };
    P.floatHours = function (s) { return Number(s.requiredHours) || 0; };
    P.floatWarnings = function (s) { return Array.isArray(s.warnings) ? s.warnings : []; };

    /// Selectable, outstanding slots as the occurrence objects the demand hierarchy works with.
    P.demandOccurrences = (function (orig) {
        return function () {
            if (!this.fl) return orig.call(this);
            const self = this, out = [];
            let col = 0;
            this.fl.slots.forEach(function (s) {
                if (s.status === 'Accepted') return;
                const idx = self.floatIndexOf(s);
                const seq = self.fl.seqs[s.seqIndex];
                out.push({
                    seq: seq, seqIndex: s.seqIndex, wd: null, key: self.floatKey(s), index: idx,
                    col: idx === null ? (col++ % Math.max(1, self.dates.length)) : idx,
                    hours: self.floatHours(s), slot: s, skill: s.skill, job: s.job, task: s.task,
                    fixed: !!s.dateLocked, unres: idx === null
                });
            });
            return out;
        };
    })(P.demandOccurrences);

    wrap('demandKeysForRow', function (orig, row) {
        if (row === 'unres') return this.demandOccurrences().filter(function (x) { return x.unres; }).map(function (x) { return x.key; });
        if (String(row).indexOf('new:') === 0 || row === 'nodata') return [];
        return orig.call(this, row);
    });

    // ------------------------------------------------------------------ rows

    wrap('demandSections', function (orig) {
        const slots = this.fl.slots;
        if (!slots.length) {
            this.demandVisibleRows = new Set(['nodata']);
            return [{ key: 'nodata', section_id: 'nodata', label: '<div class="cpo-demand-row cpo-demand-level-task cpo-fl-nodata" data-demand-row="nodata" title="Use Generate floating requests on the Job Task Card">No floating demand</div>' }];
        }
        const skills = [];
        this.fl.seqs.forEach(function (q) { if (skills.indexOf(q.skill) < 0) skills.push(q.skill); });
        for (const skill of skills) {
            if (!this.demandKnownSkills.has(skill)) {
                this.demandKnownSkills.add(skill);
                if (this.demandExpandNewSkills) this.demandExpanded.add('skill:' + skill);
            }
        }
        const rows = [];
        const add = (key, label, level, expandable) => rows.push({ key: key, section_id: key, label: this.demandLabel(key, label, level, expandable) });
        add('task', 'Total order', 'task', true);
        if (this.demandExpanded.has('task')) {
            for (const skill of skills) {
                add('skill:' + skill, skill, 'skill', true);
                if (this.demandExpanded.has('skill:' + skill)) {
                    this.fl.seqs.forEach(function (q, i) { if (q.skill === skill) add('seq:' + i, 'Sequence ' + q.sequenceNo, 'sequence', false); });
                    rows.push({ key: 'new:' + skill, section_id: 'new:' + skill,
                        label: '<div class="cpo-demand-row cpo-demand-level-sequence cpo-fl-newseq" data-demand-row="new:' + cpoEsc(skill) + '" title="Drop a single ' + cpoEsc(skill) + ' time slot here to start a new sequence"><span class="cpo-demand-indent"></span><span class="cpo-fl-newseq-label">+ New sequence (drop a single slot)</span></div>' });
                }
            }
        }
        const unres = this.demandOccurrences().filter(function (x) { return x.unres; }).length;
        if (unres) add('unres', 'Unresolved (no date) \u00B7 ' + unres, 'sequence', false);
        this.demandVisibleRows = new Set(rows.map(function (r) { return r.key; }));
        return rows;
    });

    // ------------------------------------------------------------------ events

    P.floatRawEvents = function () {
        const self = this, events = [];
        const unresIdx = new Map();
        this.demandOccurrences().forEach(function (x) { unresIdx.set(x.key, x); });
        this.fl.slots.forEach(function (s) {
            const accepted = s.status === 'Accepted';
            const x = accepted ? null : unresIdx.get(self.floatKey(s));
            const idx = accepted ? self.floatIndexOf(s) : x.index;
            const unres = !accepted && x.unres;
            let dayIdx = unres ? x.col : idx;
            if (dayIdx === null || dayIdx < 0 || dayIdx >= self.dates.length) return;
            const seq = self.fl.seqs[s.seqIndex];
            const d = self.dates[dayIdx];
            const start = new Date(d); start.setHours(8, 0, 0, 0);
            const end = new Date(d); end.setHours(16, 0, 0, 0);
            const warns = self.floatWarnings(s);
            const hasErr = warns.some(function (w) { return w.severity === 'Error'; });
            const hasWarn = warns.length > 0;
            const key = self.floatKey(s);
            const hours = self.floatHours(s);
            const ev = {
                id: 'fl' + s.id, start_date: start, end_date: end, text: '',
                section_id: unres ? 'unres' : 'seq:' + s.seqIndex, seqIndex: s.seqIndex, skill: s.skill,
                hours: hours, requestedHours: hours, assignedHours: accepted ? hours : 0, shortageHours: 0,
                workday: null, dayIndex: dayIdx, job: s.job, task: s.task, sequenceNo: seq.sequenceNo,
                jobDescription: (self.db.project && self.db.project.description) || '',
                taskDescription: (self.db.workOrder && self.db.workOrder.description) || '',
                kind: 'floating', assignedPct: accepted ? 100 : 0, assignedResource: '', assignedTime: '\u2014',
                planStatus: accepted ? 'Accepted' : 'Outstanding', floatSlot: s, floatKey: key,
                floatIcon: (accepted ? ICON_LOCK : '') + (!accepted && hasWarn ? ICON_WARN : ''),
                floatAccepted: accepted, floatUnres: unres, floatFixed: !!s.dateLocked, floatWarn: hasWarn, floatErr: hasErr
            };
            if (!accepted) { ev.demandDayKeys = [key]; ev.demandRow = ev.section_id; ev.demandLevel = 'sequence'; }
            else { ev.demandRow = ev.section_id; ev.demandLevel = 'slot'; }
            events.push(ev);
        });
        return events;
    };

    wrap('demandEvents', function (orig, raw) {
        const visible = this.demandVisibleRows || new Set();
        const aggregates = new Map();
        const add = function (row, event) {
            if (!visible.has(row)) return;
            const groupKey = row + '|' + event.dayIndex;
            if (!aggregates.has(groupKey)) {
                aggregates.set(groupKey, Object.assign({}, event, {
                    id: 'demand:' + groupKey, section_id: row, demandRow: row,
                    demandLevel: row === 'task' ? 'task' : 'skill', skill: row === 'task' ? '' : event.skill,
                    hours: 0, requestedHours: 0, assignedHours: 0, shortageHours: 0, demandDayKeys: [], demandParts: [],
                    floatSlot: null, floatIcon: '', floatAccepted: false, floatUnres: false, floatFixed: false, floatWarn: false, floatErr: false
                }));
            }
            const a = aggregates.get(groupKey);
            a.hours += event.hours; a.requestedHours += event.requestedHours;
            a.demandDayKeys.push(event.demandDayKeys[0]);
            a.demandParts.push({ skill: event.skill, sequenceNo: event.sequenceNo, hours: event.hours });
        };
        for (const ev of raw) {
            if (ev.floatAccepted || ev.floatUnres) continue; // accepted/undated slots are not part of a day aggregate
            add('task', ev);
            add('skill:' + ev.skill, ev);
        }
        for (const a of aggregates.values()) a.assignedPct = 0;
        return [...aggregates.values()].concat(raw.filter(function (ev) { return visible.has(ev.section_id); }));
    });

    wrap('demandEventClass', function (orig, ev) {
        let cls = orig.call(this, ev);
        if (ev.floatAccepted) cls += ' cpo-fl-accepted';
        if (ev.floatFixed) cls += ' cpo-fl-fixed';
        if (ev.floatUnres) cls += ' cpo-fl-unres';
        if (ev.floatErr) cls += ' cpo-fl-err';
        else if (ev.floatWarn) cls += ' cpo-fl-warn';
        return cls;
    });

    wrap('renderWorkOrder', function () {
        if (!this.woScheduler) return;
        this.floatEnsureChrome();
        this.woScheduler.clearAll();
        this.woScheduler.parse(this.demandEvents(this.floatRawEvents()), 'json');
        this.woScheduler.setCurrentView(this.dates[0], 'workorder');
        if (this.woSummaryScheduler) this.woSummaryScheduler.setCurrentView(this.dates[0], 'workordersummary');
        this.floatRenderMonths();
        this.renderCapacityBars(this.db);
        this.bindScrollSync();
        this.floatBindScrollCarry();
        this.refreshDemandSelection();
    });

    // The retired reschedule path (Confirm changes) is never enabled in floating mode.
    wrap('markUnconfirmedChange', function () { /* floating drops are saved immediately */ });

    // ------------------------------------------------------------------ drag and drop

    wrap('planDemandSelection', function (orig, drag, target, targetRow) {
        const occ = this.demandOccurrences();
        const blockers = [];
        const self = this;
        this.fl.slots.forEach(function (s) {
            if (s.status !== 'Accepted') return;
            const idx = self.floatIndexOf(s);
            if (idx !== null) blockers.push({ seqIndex: s.seqIndex, index: idx });
        });
        return F.planMoves({
            occ: occ, blockers: blockers, seqs: this.fl.seqs, selected: new Set(drag.keys),
            grabbedUnres: drag.row === 'unres', from: drag.from, target: target, targetRow: targetRow,
            single: drag.level === 'sequence' && drag.keys.length === 1, dateCount: this.dates.length
        });
    });

    wrap('demandPreviewCells', function (orig, plan) {
        const cells = new Map(), visible = this.demandVisibleRows || new Set();
        const map = new Map(plan.moves.map(function (m) { return [m.x.key, m]; }));
        const bump = function (rows, index, phase, selected, hours) {
            if (index === null || index < 0 || index >= this.dates.length) return;
            for (const row of rows) {
                if (!visible.has(row)) continue;
                const key = row + '|' + index;
                if (!cells.has(key)) cells.set(key, { row: row, index: index, before: 0, after: 0, incoming: 0, outgoing: 0 });
                const c = cells.get(key);
                c[phase] += hours;
                if (selected) c[phase === 'before' ? 'outgoing' : 'incoming'] += hours;
            }
        }.bind(this);
        for (const x of plan.all) {
            const m = map.get(x.key);
            const aggRows = function (seqRow) { return ['task', 'skill:' + x.skill, seqRow]; };
            if (x.unres) bump(['unres'], x.col, 'before', !!m, x.hours);
            else bump(aggRows('seq:' + x.seqIndex), x.index, 'before', !!m, x.hours);
            if (m) bump(aggRows(m.toNew ? 'new:' + x.skill : 'seq:' + m.seqIndex), m.next, 'after', true, x.hours);
            else if (x.unres) bump(['unres'], x.col, 'after', false, x.hours);
            else bump(aggRows('seq:' + x.seqIndex), x.index, 'after', false, x.hours);
        }
        return [...cells.values()].filter(function (c) { return c.incoming || c.outgoing; });
    });

    P.floatRowSkill = function (row) {
        if (String(row).indexOf('skill:') === 0) return row.slice(6);
        if (String(row).indexOf('new:') === 0) return row.slice(4);
        if (String(row).indexOf('seq:') === 0) return this.fl.seqs[Number(row.slice(4))]?.skill;
        return null;
    };

    // Same as the base ghost builder, but resolves the colour of a sequence row from the floating sequences.
    wrap('buildDemandFloat', function (orig, drag) {
        const g = this.demandFloatGeometry();
        if (!g) return false;
        drag.geometry = g;
        drag.origin = g;
        const startPlan = this.planDemandSelection(drag, drag.from, drag.row);
        const source = this.demandPreviewCells(startPlan).filter(function (c) { return c.outgoing; });
        const root = document.createElement('div'); root.id = 'cpo-demand-drag-preview'; root.setAttribute('aria-hidden', 'true');
        const makeLayer = function (cls) { const e = document.createElement('div'); e.className = cls; root.append(e); return e; };
        drag.stationary = makeLayer('cpo-demand-stationary-layer');
        drag.guide = makeLayer('cpo-demand-guide-layer');
        drag.floating = makeLayer('cpo-demand-floating-layer');
        drag.leaves = document.createElement('div'); drag.leaves.className = 'cpo-demand-floating-leaf-layer';
        drag.floating.append(drag.leaves);
        drag.root = root;
        const affected = new Set(source.map(function (c) { return c.row + '|' + c.index; }));
        const host = document.getElementById('cpo-wo-scheduler');
        host.querySelectorAll('.cpo-wo-request-event').forEach((el) => {
            const id = el.getAttribute('event_id') || el.dataset.eventId;
            const ev = this.woScheduler.getEvent(id);
            if (ev && affected.has(ev.demandRow + '|' + ev.dayIndex)) el.classList.add('cpo-demand-preview-hidden');
        });
        for (const c of source) {
            const rest = c.before - c.outgoing;
            if (rest > 0) drag.stationary.append(this.demandFloatChip(c, g, 'cpo-demand-preview-stays', rest));
            const chip = this.demandFloatChip(c, g, 'cpo-demand-floating-chip', c.outgoing);
            const skill = this.floatRowSkill(c.row) || drag.event.skill;
            chip.style.setProperty('--float-fill', skill ? this.skillMeta(skill).light : '#b2c6d1');
            if (skill) chip.style.setProperty('--skill-text', this.skillMeta(skill).textColor);
            (drag.level === 'sequence' && drag.keys.length === 1 && c.row === drag.row ? drag.leaves : drag.floating).append(chip);
        }
        document.body.append(root);
        host.classList.add('cpo-demand-preview-active');
        this.paintDemandFloat(drag);
        return true;
    });

    /// View only: a drop moves the slots on screen (date and/or sequence); nothing is saved. Accept selected sends
    /// the shown placement (viewDates) and Business Central applies it in the acceptance transaction.
    wrap('moveDemandSelection', function (orig, drag, target, targetRow) {
        const plan = this.planDemandSelection(drag, target, targetRow);
        if (!plan.valid) { this.demandMessage = 'Move cancelled: ' + plan.message; return { changed: false }; }
        this.demandSelection = plan.selected;
        if (!plan.changed) { this.demandMessage = ''; return { changed: false }; }
        const moved = plan.moves.filter(function (m) { return m.moved; });
        let newSeqIndex = null, transfer = false;
        moved.forEach((m) => {
            const s = m.x.slot;
            if (m.dateChanged) s.proposedDate = this.floatIso(m.next);
            if (!m.transfer) return;
            transfer = true;
            let si = m.seqIndex;
            if (m.toNew) {
                if (newSeqIndex === null) {
                    const maxNo = Math.max(0, ...this.fl.seqs.filter(function (q) { return q.skill === s.skill; }).map(function (q) { return q.sequenceNo; }));
                    newSeqIndex = this.fl.seqs.length;
                    this.fl.seqs.push({ key: s.skill + '|view' + newSeqIndex, job: s.job, task: s.task, skill: s.skill, sequenceNo: maxNo + 1, viewNew: true });
                }
                si = newSeqIndex;
            }
            s.seqIndex = si;
            s.sequenceNo = this.fl.seqs[si].sequenceNo;
        });
        this.demandMessage = 'View only: ' + moved.length + ' time slot' + (moved.length === 1 ? '' : 's') + ' moved. Not saved - Accept selected saves the shown placement.';
        if (transfer) { this.resetAnchorDependentCaches(); this.renderDemandHierarchy(); }
        return { changed: true };
    });

    /// Raises an add-in event with the loading overlay; on a failed call (a BC error) the overlay is removed and
    /// the unchanged state stays on screen.
    P.floatInvoke = function (eventName, args, failMessage) {
        if (typeof Microsoft === 'undefined') return;
        const self = this;
        this.showLoading();
        const done = function () { self.hideLoading(); };
        const failed = function () {
            self._flWindowChange = null;
            self.hideLoading();
            self.demandMessage = failMessage;
            self.refreshDemandSelection();
            self.renderWorkOrder();
        };
        try {
            Microsoft.Dynamics.NAV.InvokeExtensibilityMethod(eventName, args, false, done, failed);
        } catch (e) {
            console.error('CPO floating: ' + eventName + ' failed', e);
            failed();
        }
    };

    // ------------------------------------------------------------------ section 3 (graph)

    /// Outstanding floating hours per day and skill, at the slots' current positions.
    P.floatNewRequestByDay = function () {
        const items = this.demandOccurrences().map(function (x) { return { index: x.index, skill: x.skill, hours: x.hours }; });
        return F.newRequestByDay(items, this.dates.length, this.skills);
    };

    /// Bottom (in hours from the baseline) of each floating skill in the R bar: its top is level with the top of the same
    /// skill in the Day Planning bar. A skill without open Day Planning hours that day goes on top of the bar. A segment
    /// that would overlap the floating one below it moves up.
    P.floatSegmentBottoms = function (x, skills) {
        const bottoms = {}, unmatched = [];
        let existingTop = x.assignedRequest, floatTop = 0;
        skills.forEach(function (sk) {
            const existing = x.unassignedBySkill[sk] || 0, hours = x.newRequestBySkill[sk] || 0;
            existingTop += existing;
            if (!(hours > 0)) return;
            if (!(existing > 0)) { unmatched.push(sk); return; }
            bottoms[sk] = Math.max(existingTop - hours, floatTop);
            floatTop = bottoms[sk] + hours;
        });
        floatTop = Math.max(floatTop, existingTop);
        unmatched.forEach(function (sk) { bottoms[sk] = floatTop; floatTop += x.newRequestBySkill[sk]; });
        return bottoms;
    };

    wrap('workOrderExtraCurrent', function (orig) {
        const extra = orig.call(this);
        this.floatNewRequestByDay().forEach(function (day, i) {
            Object.keys(day).forEach(function (sk) { if (extra[i]) extra[i][sk] = (extra[i][sk] || 0) + day[sk]; });
        });
        return extra;
    });

    wrap('renderCapacityBars', function (orig, json) {
        orig.call(this, json);
        const legend = document.querySelector('#cpo-capacity-bars .cpo-v2-chart-legend');
        if (legend) legend.innerHTML = legend.innerHTML
            .replace('Existing + new order', 'Existing + new request')
            .replace('New order (striped by skill)', 'New request (floating, dashed)');
    });

    wrap('dailyRequestProjectionTooltipHtml', function (orig, x) {
        return orig.call(this, x)
            .replace('>New order<', '>New request<')
            .replace('Overall balance is not skill-specific availability.',
                'Potential capacity per skill - not allocated across skills; not a guaranteed time-slot fit.');
    });

    // ------------------------------------------------------------------ tooltips

    P.floatTooltipHtml = function (ev) {
        const s = ev.floatSlot;
        const parts = s ? this.sequenceDetailDateParts(cpoParseDateOnly(F.effectiveDate(s))) : null;
        const row = function (k, v) { return v ? '<tr><th>' + cpoEsc(k) + '</th><td colspan="3">' + cpoEsc(v) + '</td></tr>' : ''; };
        const range = function (a, b) { return a && b ? a + '\u2013' + b : (a || b || ''); };
        const dateOr = (d) => d ? this.sequenceDetailDateParts(cpoParseDateOnly(d)).date : '';
        const warns = this.floatWarnings(s);
        const reqs = [];
        if (s.dateLocked) reqs.push('Fixed date ' + dateOr(s.requestedDate));
        else if (s.requestedDate) reqs.push('Requested date ' + dateOr(s.requestedDate));
        if (s.earliest || s.latest) reqs.push('Window ' + (dateOr(s.earliest) || '\u2026') + ' \u2013 ' + (dateOr(s.latest) || '\u2026'));
        if (s.reqStart || s.reqEnd) reqs.push('Requested time ' + range(s.reqStart, s.reqEnd) + (s.startLocked || s.endLocked ? ' (locked)' : ''));
        if (s.windowStart || s.windowEnd) reqs.push('Time window ' + range(s.windowStart, s.windowEnd));
        if (s.relWorkday) reqs.push('Relative workday ' + s.relWorkday);
        return '<div class="standard-tooltip-context">' +
            '<div class="standard-tooltip-context-title">Job and Task</div>' +
            '<table class="standard-tooltip-table standard-tooltip-context-table"><tbody>' +
            '<tr><td>' + cpoEsc(s.job) + '</td><td>' + cpoEsc(ev.jobDescription || '\u2014') + '</td></tr>' +
            '<tr><td>' + cpoEsc(s.task) + '</td><td>' + cpoEsc(ev.taskDescription || '\u2014') + '</td></tr>' +
            '</tbody></table></div>' +
            '<div class="standard-tooltip-head">' +
            '<div class="standard-tooltip-title">Skill: ' + cpoEsc(s.skill) + '</div>' +
            '<div class="standard-tooltip-detail">Sqnc ' + cpoEsc(ev.sequenceNo) + '</div>' +
            (parts ? '<div class="standard-tooltip-detail">' + cpoEsc(parts.weekday) + ' (wk ' + cpoEsc(parts.week) + ')</div><div class="standard-tooltip-detail">' + cpoEsc(parts.date) + '</div>' : '<div class="standard-tooltip-detail cpo-fl-unres-text">Unresolved (no date)</div>') +
            '<div class="standard-tooltip-detail">Status: ' + cpoEsc(s.status) + '</div></div>' +
            '<table class="standard-tooltip-table"><tbody>' +
            row('Required', hoursText(this.floatHours(s))) +
            row('Proposed', (F.effectiveDate(s) ? dateOr(F.effectiveDate(s)) : 'none') + (range(s.proposedStart, s.proposedEnd) ? ' ' + range(s.proposedStart, s.proposedEnd) : '') + (s.proposedHours ? ' \u00B7 ' + hoursText(s.proposedHours) : '')) +
            row('Requirements', reqs.join(' \u00B7 ') || 'none') +
            row('Resource', s.requestedResourceNo) + row('Description', s.description) +
            '</tbody></table>' +
            (warns.length ? '<div class="cpo-fl-tip-warnings">' + warns.map(function (w) { return '<div class="' + (w.severity === 'Error' ? 'cpo-fl-tip-err' : 'cpo-fl-tip-warn') + '">' + cpoEsc(w.message) + '</div>'; }).join('') + '</div>' : '') +
            (s.status === 'Accepted' ? '<div class="cpo-fl-tip-note">Accepted as a Day Planning line - change it with the Day Planning tools.</div>' : '');
    };

    wrap('eventTooltipHtml', function (orig, ev) {
        return ev.floatSlot ? this.floatTooltipHtml(ev) : orig.call(this, ev);
    });

    wrap('showSequenceSummary', function (orig, index, anchor, pointer) {
        const id = anchor && anchor.getAttribute ? (anchor.getAttribute('event_id') || anchor.dataset.eventId) : null;
        const ev = id && this.woScheduler ? this.woScheduler.getEvent(id) : null;
        if (!ev || !ev.floatSlot) return orig.call(this, index, anchor, pointer);
        if (this.demandDrag?.started || this.demandMarquee || document.querySelector('dialog[open]')) return;
        const tip = document.getElementById('cpo-event-tip');
        if (!tip) return;
        tip.classList.remove('cpo-group-tip', 'cpo-stats-tip', 'cpo-sequence-summary-tip');
        tip.classList.add('cpo-fl-slot-tip');
        tip.innerHTML = this.floatTooltipHtml(ev);
        tip.style.display = 'block';
        const b = tip.getBoundingClientRect();
        const px = pointer?.clientX ?? 20, py = pointer?.clientY ?? 20;
        tip.style.left = Math.max(8, Math.min(window.innerWidth - b.width - 8, px + 12)) + 'px';
        tip.style.top = (py + 12 + b.height <= window.innerHeight - 8 ? py + 12 : Math.max(8, py - b.height - 12)) + 'px';
    });

    wrap('hideSequenceSummary', function (orig) {
        orig.call(this);
        const tip = document.getElementById('cpo-event-tip');
        if (tip && tip.classList.contains('cpo-fl-slot-tip')) { tip.style.display = 'none'; tip.classList.remove('cpo-fl-slot-tip'); }
    });

    // ------------------------------------------------------------------ sequence list (double-click on a label)

    wrap('demandSequenceDetail', function (orig, seqIndex) {
        const seq = this.fl.seqs[seqIndex];
        if (!seq) return null;
        const self = this;
        const rows = this.fl.slots.filter(function (s) { return s.seqIndex === seqIndex; }).map(function (s) {
            const d = F.effectiveDate(s);
            return { slot: s, date: d ? cpoParseDateOnly(d) : null, hours: self.floatHours(s), accepted: s.status === 'Accepted' };
        });
        rows.sort(function (a, b) { return (a.date ? a.date.getTime() : Infinity) - (b.date ? b.date.getTime() : Infinity) || a.slot.id - b.slot.id; });
        let requested = 0, accepted = 0;
        rows.forEach(function (r) { requested += r.hours; if (r.accepted) accepted += r.hours; });
        const dated = rows.filter(function (r) { return r.date; });
        return {
            seq: seq, rows: rows, requested: requested, assigned: accepted, open: requested - accepted,
            resources: [{ name: 'Open floating request', open: requested - accepted, assigned: accepted }],
            percentage: requested ? Math.min(100, Math.round(accepted / requested * 100)) : 0,
            firstDate: dated[0] && dated[0].date, lastDate: dated.length ? dated[dated.length - 1].date : null,
            jobDescription: (this.db.project && this.db.project.description) || '',
            taskDescription: (this.db.workOrder && this.db.workOrder.description) || ''
        };
    });

    wrap('openDemandSequenceDetail', function (orig, seqIndex) {
        const d = this.demandSequenceDetail(seqIndex);
        if (!d) return;
        this.hideSequenceSummary();
        const oldTip = document.getElementById('cpo-event-tip'); if (oldTip) oldTip.style.display = 'none';
        let dialog = document.getElementById('cpo-sequence-details');
        if (!dialog) {
            dialog = document.createElement('dialog'); dialog.id = 'cpo-sequence-details'; dialog.setAttribute('aria-labelledby', 'cpo-sequence-page-title');
            document.body.append(dialog);
        }
        const esc = cpoEsc, hr = hoursText;
        const body = d.rows.map((r) => {
            const s = r.slot, p = r.date ? this.sequenceDetailDateParts(r.date) : null;
            const time = s.proposedStart && s.proposedEnd ? s.proposedStart + ' \u2013 ' + s.proposedEnd : '\u2014';
            const warns = this.floatWarnings(s);
            return '<tr><td class="cpo-sequence-slot-date">' + (p ? esc(p.date) : '<span class="cpo-fl-unres-text">Unresolved</span>') + '</td>' +
                '<td class="cpo-sequence-slot-weekday">' + (p ? esc(p.weekday) : '\u2014') + '</td>' +
                '<td class="cpo-sequence-slot-week">' + (p ? esc(p.week) : '\u2014') + '</td>' +
                '<td>' + esc(time) + '</td><td class="num">' + hr(r.hours) + '</td>' +
                '<td>' + esc(s.status) + (s.dateLocked ? ' \u00B7 fixed date' : '') + '</td>' +
                '<td>' + (warns.length ? esc(warns.map(function (w) { return w.message; }).join(' ')) : '') + '</td></tr>';
        }).join('') || '<tr><td colspan="7">No time slots in this sequence.</td></tr>';
        const date = (x) => esc(this.sequenceDetailDate(x));
        dialog.innerHTML = '<header class="cpo-sequence-page-header"><div><div class="cpo-sequence-page-parent">Capacity Planning Overview</div><h2 id="cpo-sequence-page-title">Floating sequence</h2><div class="cpo-sequence-page-subtitle">' + esc(d.seq.skill) + ' \u00B7 Sequence ' + esc(d.seq.sequenceNo) + '</div></div><form method="dialog"><button type="submit" class="cpo-sequence-back" autofocus>Back to planning</button></form></header>' +
            '<div class="cpo-sequence-page-context"><div><span>Job</span><strong>' + esc(d.seq.job) + ' \u00B7 ' + esc(d.jobDescription) + '</strong></div><div><span>Task</span><strong>' + esc(d.seq.task) + ' \u00B7 ' + esc(d.taskDescription) + '</strong></div><div><span>First date</span><strong>' + date(d.firstDate) + '</strong></div><div><span>Last date</span><strong>' + date(d.lastDate) + '</strong></div></div>' +
            '<div class="cpo-sequence-page-summary"><div><span>Time slots</span><strong>' + d.rows.length + '</strong></div><div><span>Required hours</span><strong>' + hr(d.requested) + '</strong></div><div><span>Accepted hours</span><strong>' + hr(d.assigned) + '</strong></div><div><span>Outstanding hours</span><strong>' + hr(d.open) + '</strong></div></div>' +
            '<div class="cpo-sequence-page-list-title"><h3>Time slots</h3><span>Floating requests \u00B7 proposed placement</span></div>' +
            '<div class="cpo-sequence-page-table-wrap" tabindex="0" role="region" aria-label="Scrollable time slots"><table class="cpo-sequence-page-table"><thead><tr><th>Date</th><th>Weekday</th><th class="cpo-sequence-slot-week">Week No.</th><th>Time</th><th class="num">Hours</th><th>Status</th><th>Warnings</th></tr></thead><tbody>' + body + '</tbody></table></div>';
        if (!dialog.open) dialog.showModal();
    });

    // ------------------------------------------------------------------ chrome: accept button, anchor, lock

    P.floatEnsureChrome = function () {
        const root = document.getElementById(this.containerId);
        const confirm = document.getElementById('cpo-confirm-btn');
        if (confirm) confirm.style.display = 'none';
        if (!document.getElementById('cpo-accept-btn') && confirm) {
            const btn = document.createElement('button');
            btn.id = 'cpo-accept-btn'; btn.type = 'button'; btn.className = 'cpo-accept-btn'; btn.disabled = true;
            btn.textContent = 'Accept selected';
            btn.title = 'Review and accept the selected floating time slots as Requested Day Planning lines';
            btn.addEventListener('click', () => this.floatRequestPreview());
            confirm.after(btn);
        }
        const strong = document.querySelector('#cpo-demand-toolbar .cpo-demand-tools strong');
        if (strong) strong.textContent = 'Floating requests';
        const meta = document.querySelector('#cpo-v2-capacity-panel .cpo-v2-panel-meta');
        if (meta) meta.textContent = 'All skills \u00B7 existing + new request';
        const toolbar = document.getElementById('cpo-demand-toolbar');
        if (toolbar && !document.getElementById('cpo-fl-anchor')) {
            const box = document.createElement('div');
            box.id = 'cpo-fl-anchor'; box.className = 'cpo-fl-anchor';
            box.innerHTML = '<span class="cpo-fl-wd1-flag" id="cpo-fl-wd1-flag"></span>' +
                '<label>Move Workday 1 to <input type="date" id="cpo-fl-anchor-input"></label>' +
                '<button type="button" id="cpo-fl-anchor-set">Set</button>' +
                '<button type="button" id="cpo-fl-lock" aria-pressed="false" title="Locked: the floating section keeps its position while the lower sections scroll on their own">Lock reference</button>' +
                '<span class="cpo-fl-anchor-note">View reference for relative slots - not a customer date. Fixed-date slots never move.</span>';
            toolbar.append(box);
            box.querySelector('#cpo-fl-anchor-set').addEventListener('click', () => {
                const v = box.querySelector('#cpo-fl-anchor-input').value;
                if (v) this.floatSetAnchor(v);
            });
            box.querySelector('#cpo-fl-lock').addEventListener('click', () => this.floatToggleLock());
        }
        const flag = document.getElementById('cpo-fl-wd1-flag');
        if (flag) {
            const p = this.fl.workday1 ? this.sequenceDetailDateParts(cpoParseDateOnly(this.fl.workday1)) : null;
            flag.textContent = p ? 'Workday 1 = ' + p.date + ' (' + p.weekday + ')' : 'Workday 1 = not set';
        }
        const input = document.getElementById('cpo-fl-anchor-input');
        if (input && this.fl.anchor) input.value = this.fl.anchor;
        this.floatUpdateLockButton();
        if (!this._flHeaderBound) {
            const host = document.getElementById('cpo-wo-scheduler');
            if (host) {
                this._flHeaderBound = true;
                host.addEventListener('click', (e) => {
                    if (!this.fl || this._flLocked) return;
                    const bar = e.target.closest('.dhx_scale_bar');
                    const iso = bar && bar.querySelector('[data-cpo-date]')?.getAttribute('data-cpo-date');
                    if (iso) this.floatSetAnchor(iso);
                });
                // Double-click on a slot bar: its Floating Request card. The pointer capture of the drag gesture
                // retargets the event to the host, so the bar is looked up by position. Aggregate bars
                // (Total order / skill rows) stand for several requests and open nothing.
                host.addEventListener('dblclick', (e) => {
                    if (!this.fl || !this.woScheduler) return;
                    const node = document.elementFromPoint(e.clientX, e.clientY)?.closest('.cpo-wo-request-event');
                    const id = node && (node.getAttribute('event_id') || node.dataset.eventId);
                    const slot = id && this.woScheduler.getEvent(id)?.floatSlot;
                    if (!slot) return;
                    e.preventDefault(); e.stopPropagation();
                    const tip = document.getElementById('cpo-event-tip'); if (tip) tip.style.display = 'none';
                    Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('OnOpenFloatingRequestCard', [slot.id]);
                }, true);
            }
        }
    };

    P.floatUpdateLockButton = function () {
        const b = document.getElementById('cpo-fl-lock');
        if (!b) return;
        b.setAttribute('aria-pressed', String(!!this._flLocked));
        b.textContent = this._flLocked ? 'Reference locked' : 'Lock reference';
    };

    P.floatToggleLock = function () {
        this._flLocked = !this._flLocked;
        this.floatUpdateLockButton();
        if (!this._flLocked) {
            // back to one shared horizontal position: the upper sections follow the lower ones
            const bar = document.getElementById('cpo-shared-scroll');
            this.bindScrollSync();
            this.demandRestoreScroll(bar ? this.barToOwner(bar.scrollLeft) : 0);
        }
    };

    P.floatSetAnchor = function (iso) {
        if (!iso) return;
        this.demandMessage = 'Moving Workday 1 to ' + iso + '...';
        this.floatInvoke('OnSetAnchorDate', [iso], 'The reference date was not changed. Review the Business Central message.');
    };

    // The red Workday 1 marker and the date of a header cell travel with the header html.
    wrap('v2DemandDateHeader', function (orig, date) {
        const iso = cpoFormatDateOnly(date);
        const flag = iso === this.fl.workday1 ? '<span class="cpo-fl-wd1" title="Workday 1 (view reference)"><b>WD1</b></span>' : '';
        return '<span class="cpo-fl-datewrap" data-cpo-date="' + iso + '" style="display:contents">' + orig.call(this, date) + flag + '</span>';
    });

    wrap('liveHorizontalOwners', function (orig) {
        const owners = orig.call(this);
        if (!this._flLocked) return owners;
        const upper = [this.getScrollOwner('cpo-wo-summary'), this.getScrollOwner('cpo-wo-scheduler')];
        return owners.filter(function (o) { return upper.indexOf(o) < 0; });
    });

    wrap('refreshDemandSelection', function (orig) {
        orig.call(this);
        this.floatApplyScrollPad();
        const btn = document.getElementById('cpo-accept-btn');
        if (btn) {
            const n = this.demandOccurrences().filter((x) => this.demandSelection.has(x.key)).length;
            btn.disabled = n === 0;
            btn.textContent = n ? 'Accept selected (' + n + ')' : 'Accept selected';
        }
        const msg = document.getElementById('cpo-demand-message');
        if (msg) {
            if (!this.fl.slots.length) {
                msg.textContent = 'No floating demand \u2013 use "Generate floating requests" on the Job Task Card.';
            } else if (!this.demandMessage && !this.demandSelection.size) {
                const hidden = this.demandOccurrences().filter((x) => !x.unres && (x.index < 0 || x.index >= this.dates.length)).length;
                msg.textContent = 'Click or Shift + drag to select time slots, then drag them to a date. Accepted slots are locked.' +
                    (hidden ? ' ' + hidden + ' outstanding slot' + (hidden === 1 ? ' is' : 's are') + ' outside the visible window.' : '');
            }
        }
    });

    // ------------------------------------------------------------------ acceptance

    P.floatSelectedSlots = function () {
        return this.demandOccurrences().filter((x) => this.demandSelection.has(x.key)).map(function (x) { return x.slot; });
    };

    P.floatRequestPreview = function () {
        const slots = this.floatSelectedSlots();
        if (!slots.length) return;
        this._flAcceptPayload = {
            jobNo: slots[0].job, taskNo: slots[0].task,
            selection: slots.map(function (s) { return { id: s.id, version: s.version }; }),
            // view-only scrollbar moves: the dates shown, applied by Business Central on Accept only
            viewDates: slots.filter(function (s) { return (s.proposedDate || '') !== s.savedProposedDate || Number(s.sequenceNo) !== s.savedSequenceNo; })
                .map((s) => {
                    const row = { id: s.id, date: s.proposedDate || '' };
                    if (Number(s.sequenceNo) !== s.savedSequenceNo) {
                        if (this.fl.seqs[s.seqIndex].viewNew) row.newSequence = s.sequenceNo; else row.toSequenceNo = s.sequenceNo;
                    }
                    return row;
                })
        };
        this._flAcceptSlots = slots;
        this.floatInvoke('OnPreviewAcceptance', [JSON.stringify(this._flAcceptPayload)], 'The acceptance preview could not be built. Review the Business Central message.');
    };

    /// AL answer of OnPreviewAcceptance (PreviewAcceptanceJson result): the review dialog.
    P.floatShowAcceptancePreview = function (result) {
        this.hideLoading();
        const slots = this._flAcceptSlots || [];
        const warnings = result.warnings || [];
        const esc = cpoEsc;
        const byId = new Map();
        warnings.forEach(function (w) { if (!byId.has(w.id)) byId.set(w.id, []); byId.get(w.id).push(w); });
        const items = slots.map((s) => ({ index: this.floatIndexOf(s), skill: s.skill }));
        const proj = this.dailyCapacityProjection(this.dailyCapacityRequestData());
        const short = F.shortageLines(proj.map(function (x, i) { return { index: i, shortage: x.shortage }; }), items);
        const skillNames = [...new Set(slots.map(function (s) { return s.skill; }))].join(', ');
        const rows = slots.map((s) => {
            const idx = this.floatIndexOf(s), seq = this.fl.seqs[s.seqIndex];
            const p = idx !== null && this.dates[idx] ? this.sequenceDetailDateParts(this.dates[idx]) : (F.effectiveDate(s) ? this.sequenceDetailDateParts(cpoParseDateOnly(F.effectiveDate(s))) : null);
            const when = p ? p.weekday.slice(0, 3) + ' ' + p.date + (s.proposedStart && s.proposedEnd ? ' ' + s.proposedStart + '\u2013' + s.proposedEnd : '') : 'Unresolved (no date)';
            const w = byId.get(s.id) || [];
            const check = w.length ? w.map(function (x) { return '<div class="' + (x.severity === 'Error' ? 'cpo-fl-chk-err' : 'cpo-fl-chk-warn') + '">' + (x.severity === 'Error' ? '\u2717 ' : '! ') + esc(x.message) + '</div>'; }).join('') : '<span class="cpo-fl-chk-ok">OK</span>';
            return '<tr><td>' + esc('Seq ' + seq.sequenceNo + (s.relWorkday ? ' / WD' + s.relWorkday : ' / #' + s.id)) + '</td><td>' + esc(when) + '</td><td class="num">' + hoursText(this.floatHours(s)) + '</td><td>' + check + '</td></tr>';
        }).join('');
        const general = warnings.filter(function (w) { return !slots.some(function (s) { return s.id === w.id; }); });
        const errors = Number(result.errors) || 0;
        const needsReview = (Number(result.warningCount) || 0) > 0 || short.length > 0;
        let dialog = document.getElementById('cpo-fl-accept-dialog');
        if (!dialog) { dialog = document.createElement('dialog'); dialog.id = 'cpo-fl-accept-dialog'; dialog.setAttribute('aria-labelledby', 'cpo-fl-accept-title'); document.body.append(dialog); }
        dialog.innerHTML = '<header class="cpo-fl-dlg-head"><h2 id="cpo-fl-accept-title">Accept floating requests - review</h2></header>' +
            '<div class="cpo-fl-dlg-body"><div class="cpo-fl-dlg-sum">Selected: ' + slots.length + ' slot' + (slots.length === 1 ? '' : 's') + ' (' + esc(skillNames) + ') \u2192 ' + slots.length + ' Requested Day Planning line' + (slots.length === 1 ? '' : 's') + ', no resource assigned</div>' +
            '<table class="cpo-fl-dlg-table"><thead><tr><th>Slot</th><th>Proposed</th><th class="num">Hours</th><th>Check</th></tr></thead><tbody>' + rows + '</tbody></table>' +
            (short.length ? '<div class="cpo-fl-dlg-short"><b>Capacity (estimate)</b>' + short.map((l) => '<div>! Capacity short ' + hoursText(l.shortage) + ' on ' + esc(this.sequenceDetailDateParts(this.dates[l.index]).date) + ' (' + esc(l.skills.join(', ')) + ') \u2013 potential capacity per skill, not allocated across skills</div>').join('') + '</div>' : '') +
            (general.length ? '<div class="cpo-fl-dlg-general">' + general.map(function (w) { return '<div class="' + (w.severity === 'Error' ? 'cpo-fl-chk-err' : 'cpo-fl-chk-warn') + '">' + esc(w.message) + '</div>'; }).join('') + '</div>' : '') +
            '<div class="cpo-fl-dlg-note">Warnings do not block. Customer requirements and locks stay unchanged.' + (errors ? ' <span class="cpo-fl-chk-err">Errors block the acceptance and nothing is saved.</span>' : '') + '</div>' +
            (needsReview && !errors ? '<label class="cpo-fl-dlg-review"><input type="checkbox" id="cpo-fl-reviewed"> I have reviewed the warnings</label>' : '') + '</div>' +
            '<footer class="cpo-fl-dlg-foot"><button type="button" id="cpo-fl-accept-go" class="cpo-fl-primary"' + (errors || needsReview ? ' disabled' : '') + '>Accept ' + slots.length + ' slot' + (slots.length === 1 ? '' : 's') + '</button><button type="button" id="cpo-fl-accept-back">Back to matching</button></footer>';
        const go = dialog.querySelector('#cpo-fl-accept-go');
        const reviewed = dialog.querySelector('#cpo-fl-reviewed');
        if (reviewed) reviewed.addEventListener('change', () => { go.disabled = !reviewed.checked || errors > 0; });
        dialog.querySelector('#cpo-fl-accept-back').addEventListener('click', () => dialog.close());
        go.addEventListener('click', () => {
            if (go.disabled) return;
            dialog.close();
            this.floatInvoke('OnAcceptFloating', [JSON.stringify(this._flAcceptPayload)], 'The acceptance failed. Nothing was accepted; review the Business Central message.');
        });
        if (!dialog.open) dialog.showModal();
    };

    /// AL answer of OnAcceptFloating (AcceptJson result), shown after the refreshed payload arrived.
    P.floatShowAcceptanceResult = function (result) {
        this.hideLoading();
        if (result && result.ok) {
            const n = Number(result.accepted) || 0;
            this.demandMessage = n + ' time slot' + (n === 1 ? '' : 's') + ' accepted as Requested Day Planning lines.' + (result.warningCount ? ' ' + result.warningCount + ' warning(s) were reviewed.' : '');
            this.refreshDemandSelection();
            this.floatToast(this.demandMessage);
            return;
        }
        const lines = ((result && result.warnings) || []).filter(function (w) { return w.severity === 'Error'; }).map(function (w) { return w.message; });
        let dialog = document.getElementById('cpo-fl-accept-dialog');
        if (!dialog) { dialog = document.createElement('dialog'); dialog.id = 'cpo-fl-accept-dialog'; document.body.append(dialog); }
        dialog.innerHTML = '<header class="cpo-fl-dlg-head"><h2>Nothing was accepted</h2></header><div class="cpo-fl-dlg-body">' +
            (lines.length ? lines.map(function (m) { return '<div class="cpo-fl-chk-err">\u2717 ' + cpoEsc(m) + '</div>'; }).join('') : '<div>The selection could not be accepted.</div>') +
            '</div><footer class="cpo-fl-dlg-foot"><button type="button" id="cpo-fl-accept-back">Back to matching</button></footer>';
        dialog.querySelector('#cpo-fl-accept-back').addEventListener('click', () => dialog.close());
        if (!dialog.open) dialog.showModal();
    };

    // ------------------------------------------------------------------ month strip (same as the Sequence add-in)

    /// Calendar strip below the floating requests: each date shows the number of sequences with an outstanding slot.
    /// It covers every slot, also those outside the visible window.
    P.floatRenderMonths = function () {
        let strip = document.getElementById('cpo-fl-months');
        const counts = F.sequencesByDate(this.fl.slots);
        const daysInput = document.getElementById('cpo-days-to-show-input');
        if (daysInput) {
            daysInput.disabled = counts.size > 0;
            daysInput.title = counts.size ? 'Set by the month bar below the floating requests: use Add Month or click a date' : '';
        }
        if (!counts.size) { if (strip) strip.remove(); return; }
        if (!strip) {
            strip = document.createElement('div'); strip.id = 'cpo-fl-months';
            document.getElementById('cpo-wo-scheduler-wrap').after(strip);
            strip.addEventListener('click', (e) => {
                const add = Number(e.target.closest('[data-month-add]')?.dataset.monthAdd);
                if (add) {
                    if (add < 0) this._flMonthsBefore = (this._flMonthsBefore || 0) + 1;
                    else this._flMonthsAfter = (this._flMonthsAfter || 0) + 1;
                    this.floatRenderMonths();
                    strip.scrollLeft = add < 0 ? 0 : strip.scrollWidth;
                    this.floatShowDate((add < 0 ? this._flMonthSpan.first : this._flMonthSpan.last) + '-01');
                    return;
                }
                const date = e.target.closest('[data-date]')?.dataset.date;
                if (date) this.floatShowDate(date);
            });
            this.floatBindMonthTooltip(strip);
        }
        const span = F.monthSpan([...counts.keys()], this._flMonthsBefore || 0, this._flMonthsAfter || 0);
        this._flMonthSpan = span;
        const date = new Date(span.first + '-01T12:00:00');
        const months = [], weeks = [], days = [];
        for (let col = 1; cpoFormatDateOnly(date).slice(0, 7) <= span.last; col++, date.setDate(date.getDate() + 1)) {
            const iso = cpoFormatDateOnly(date), week = cpoIsoWeekNumber(date), band = week % 2 ? ' cpo-fl-week-odd' : '';
            if (date.getDate() === 1) months.push({ start: col, text: date.toLocaleDateString(undefined, { month: 'long', year: 'numeric' }) });
            if (col === 1 || date.getDay() === 1) weeks.push({ start: col, text: 'Week ' + week, band: band });
            months[months.length - 1].end = weeks[weeks.length - 1].end = col + 1;
            const count = counts.get(iso) || 0;
            const off = cpoIsWeekend(date) ? ' cpo-fl-day-weekend' : cpoIsHoliday(date) ? ' cpo-fl-day-holiday' : '';
            const title = date.toLocaleDateString(undefined, { dateStyle: 'full' }) + ' \u00B7 Week ' + week + ' \u00B7 ' +
                (count ? count + (count === 1 ? ' sequence' : ' sequences') : 'No floating requests');
            days.push('<button type="button" class="cpo-fl-day' + band + off + (date.getDay() === 1 ? ' cpo-fl-week-start' : '') +
                '" style="grid-column:' + col + '" data-date="' + iso + '"' + (count ? '' : ' title="' + cpoEsc(title) + '"') + ' aria-label="' + cpoEsc(title) + '">' +
                '<span>' + date.getDate() + '</span>' + (count ? '<b>' + count + '</b>' : '') + '</button>');
        }
        const heading = function (cls) {
            return function (h) { return '<div class="' + cls + (h.band || '') + '" style="grid-column:' + h.start + '/' + h.end + '">' + cpoEsc(h.text) + '</div>'; };
        };
        const left = strip.scrollLeft;
        strip.innerHTML = '<button type="button" class="cpo-fl-add-month" data-month-add="-1" aria-label="Add previous month">\u2190 Add Month</button>' +
            '<div class="cpo-fl-calendar">' + months.map(heading('cpo-fl-month')).join('') + weeks.map(heading('cpo-fl-week')).join('') + days.join('') + '</div>' +
            '<button type="button" class="cpo-fl-add-month" data-month-add="1" aria-label="Add next month">Add Month \u2192</button>';
        strip.scrollLeft = left;
    };

    /// Tooltip of a counted date: one row per outstanding slot, same table as the Day Planning group tooltip.
    P.floatDayTooltipHtml = function (iso) {
        const slots = this.fl.slots.filter(function (s) { return F.stripDate(s) === iso; }).sort(function (a, b) {
            return String(a.skill).localeCompare(String(b.skill)) || (Number(a.sequenceNo) || 0) - (Number(b.sequenceNo) || 0);
        });
        if (!slots.length) return '';
        // same skill colours (setup) as the slot bars
        const skillCell = (skill) => {
            const meta = this.skillMeta(skill);
            return '<td style="background:' + cpoEsc(meta.light) + (meta.textColor ? ';color:' + cpoEsc(meta.textColor) : '') + '">' + cpoEsc(skill) + '</td>';
        };
        return 'Date: ' + iso + '<table class="dp-tooltip-table cpo-fl-day-table"><thead>' +
            '<tr><th rowspan="2">Project No.</th><th rowspan="2">Task No.</th><th rowspan="2">Skill</th><th rowspan="2">Seq</th><th colspan="5">Requested</th></tr>' +
            '<tr><th>Resource</th><th>Start</th><th>End</th><th>Idle</th><th>Hours</th></tr></thead><tbody>' +
            slots.map((s) => '<tr><td>' + cpoEsc(s.job) + '</td><td>' + cpoEsc(s.task) + '</td>' + skillCell(s.skill) + '<td>' + cpoEsc(s.sequenceNo) + '</td>' +
                '<td data-col="res">' + cpoEsc(s.requestedResourceName || s.requestedResourceNo || '-') + '</td>' +
                '<td>' + cpoEsc(s.proposedStart || s.reqStart || '-') + '</td><td>' + cpoEsc(s.proposedEnd || s.reqEnd || '-') + '</td>' +
                '<td>' + (Number(s.idleMinutes) || 0) + '</td><td>' + this.floatHours(s) + '</td></tr>').join('') +
            '</tbody></table>';
    };

    P.floatBindMonthTooltip = function (strip) {
        const tip = document.getElementById('cpo-event-tip');
        const hide = function () { tip.style.display = 'none'; };
        let shown = null;
        strip.addEventListener('mousemove', (e) => {
            const day = e.target.closest('.cpo-fl-day');
            if (!day || !day.querySelector('b')) { shown = null; hide(); return; }
            if (day !== shown) {
                shown = day;
                tip.classList.remove('cpo-stats-tip', 'cpo-sequence-summary-tip', 'cpo-fl-slot-tip');
                tip.classList.add('cpo-group-tip');
                tip.innerHTML = this.floatDayTooltipHtml(day.dataset.date);
                tip.style.display = 'block';
            }
            const r = tip.getBoundingClientRect();
            tip.style.left = Math.max(8, Math.min(window.innerWidth - r.width - 8, e.clientX + 12)) + 'px';
            tip.style.top = (e.clientY + 12 + r.height <= window.innerHeight - 8 ? e.clientY + 12 : Math.max(8, e.clientY - r.height - 12)) + 'px';
        });
        strip.addEventListener('mouseleave', function () { shown = null; hide(); });
        strip.addEventListener('click', hide);
    };

    /// Scrolls the sections to a date of the strip. A date outside the visible window first widens the window to all
    /// months of the strip (same as the Sequence add-in); applyPlanningData scrolls once the wider data arrived.
    P.floatShowDate = function (iso) {
        const idx = this.dayIndex(cpoParseDateOnly(iso));
        if (idx >= 0 && idx < this.dates.length) {
            this.demandRestoreScroll(idx * (this.measuredColumnWidth || CapacityPlanningOverview.COLUMN_WIDTH));
            return;
        }
        const last = this._flMonthSpan.last;
        const w = F.widenWindow(this.floatIso(0), this.floatIso(this.dates.length - 1), this._flMonthSpan.first + '-01',
            cpoFormatDateOnly(new Date(Number(last.slice(0, 4)), Number(last.slice(5, 7)), 0)));
        this._flWindowChange = {
            date: iso,
            moves: this.fl.slots.filter(function (s) { return (s.proposedDate || '') !== s.savedProposedDate || Number(s.sequenceNo) !== s.savedSequenceNo; })
                .map((s) => ({ id: s.id, version: s.version, proposedDate: s.proposedDate, sequenceNo: s.sequenceNo, viewNew: !!this.fl.seqs[s.seqIndex].viewNew }))
        };
        this.floatInvoke('OnVisibleWindowChanged', [w.start, w.days], 'The visible window was not changed. Review the Business Central message.');
    };

    P.floatToast = function (text) {
        let t = document.getElementById('cpo-fl-toast');
        if (!t) { t = document.createElement('div'); t.id = 'cpo-fl-toast'; t.setAttribute('role', 'status'); document.getElementById(this.containerId).append(t); }
        t.textContent = text; t.style.display = 'block';
        clearTimeout(this._flToastTimer);
        this._flToastTimer = setTimeout(function () { t.style.display = 'none'; }, 6000);
    };

    // ------------------------------------------------------------------ scrollbar carry

    /// Dragging the bottom scrollbar with a selection carries the selected outstanding slots along: they move by
    /// the scrolled number of days (non-working days and occupied cells are skipped in the scroll direction) and the
    /// graph follows live. View only: nothing is saved.
    P.floatBindScrollCarry = function () {
        const bar = document.getElementById('cpo-shared-scroll');
        if (!bar || bar.dataset.cpoCarryBound === '1') return;
        bar.dataset.cpoCarryBound = '1';
        bar.addEventListener('pointerdown', () => this.floatCarryStart(bar));
        bar.addEventListener('scroll', () => { if (this._flCarry) this.floatCarryUpdate(bar); }, { passive: true });
        const end = () => { if (this._flCarry) this.floatCarryEnd(); };
        window.addEventListener('pointerup', end);
        window.addEventListener('mouseup', end);
    };

    /// With a selection the shared bar gets one window width of extra room on both ends, so the carry can move
    /// slots to the first/last day even when the view is already scrolled to that edge (the sections stay put there).
    P.floatApplyScrollPad = function () {
        if (this._flCarry) return;
        const pad = this.demandSelection && this.demandSelection.size ? this.dates.length * CapacityPlanningOverview.COLUMN_WIDTH : 0;
        if (pad === (this._barPad || 0)) return;
        const bar = document.getElementById('cpo-shared-scroll');
        const left = this.getScrollOwner('cpo-wo-scheduler')?.scrollLeft || 0;
        this._barPad = pad;
        this.refreshSharedScrollbar();
        if (bar) { this._scrollLock = true; bar.scrollLeft = left + pad; this._scrollLock = false; }
    };

    P.floatCarryStart = function (bar) {
        if (!this.fl || !this.demandSelection || !this.demandSelection.size) return;
        const items = this.demandOccurrences().filter((x) => this.demandSelection.has(x.key) && !x.unres && !x.fixed && x.index >= 0 && x.index < this.dates.length);
        if (!items.length) return;
        const keys = new Set(items.map(function (x) { return x.key; }));
        const occupied = new Set();
        this.fl.slots.forEach((s) => {
            if (keys.has(this.floatKey(s))) return;
            const idx = this.floatIndexOf(s);
            if (idx !== null) occupied.add(s.seqIndex + '|' + idx);
        });
        this._flCarry = {
            startLeft: bar.scrollLeft, delta: 0, occupied: occupied,
            items: items.map(function (x) { return { key: x.key, seqIndex: x.seqIndex, index: x.index, slot: x.slot, orig: x.slot.proposedDate }; })
        };
    };

    P.floatCarryUpdate = function (bar) {
        const c = this._flCarry;
        let delta = Math.round((bar.scrollLeft - c.startLeft) / CapacityPlanningOverview.COLUMN_WIDTH);
        const dates = this.dates;
        const planFor = function (d) {
            return F.carryPlan({ items: c.items, delta: d, dateCount: dates.length, occupied: c.occupied,
                isOff: function (i) { return cpoIsWeekend(dates[i]) || cpoIsHoliday(dates[i]); } });
        };
        // past the window edge: stop the group exactly at the edge (the furthest delta that still fits)
        let plan = delta === 0 ? null : planFor(delta);
        while (delta !== 0 && !plan) { delta -= Math.sign(delta); plan = delta === 0 ? null : planFor(delta); }
        if (delta === c.delta) return;
        c.delta = delta;
        c.items.forEach((it) => { it.slot.proposedDate = plan ? this.floatIso(plan.get(it.key)) : it.orig; });
        c.changed = plan ? c.items.filter(function (it) { return plan.get(it.key) !== it.index; }) : [];
        this.demandMessage = c.changed.length ? 'Moving ' + c.changed.length + ' time slot' + (c.changed.length === 1 ? '' : 's') + ' ' + (delta > 0 ? '+' : '') + delta + ' day(s) - view only, not saved.' : '';
        this.resetAnchorDependentCaches();
        this.renderWorkOrder();
        this.demandRestoreScroll(this.barToOwner(bar.scrollLeft));
    };

    /// View only: the carried slots keep their new dates on screen; nothing is saved (the next refresh from
    /// Business Central shows the stored dates again).
    P.floatCarryEnd = function () {
        const c = this._flCarry;
        this._flCarry = null;
        const n = (c.changed || []).length;
        this.demandMessage = n ? 'View only: ' + n + ' time slot' + (n === 1 ? '' : 's') + ' shown ' + (c.delta > 0 ? '+' : '') + c.delta + ' day(s). Not saved - Accept selected saves the shown placement.' : '';
        this.refreshDemandSelection();
    };

    // ------------------------------------------------------------------ entry point

    const baseApply = P.applyPlanningData;
    P.applyPlanningData = function (json) {
        this.prepareFloating(json);
        const change = this._flWindowChange;
        this._flWindowChange = null;
        baseApply.call(this, json);
        if (!change || !this.fl) return;
        const idx = this.dayIndex(cpoParseDateOnly(change.date));
        if (idx >= 0 && idx < this.dates.length) this.floatShowDate(change.date);
        if (change.moves.length) {
            this.demandMessage = 'View only: ' + change.moves.length + ' moved time slot' + (change.moves.length === 1 ? ' is' : 's are') + ' not saved - Accept selected saves the shown placement.';
            this.refreshDemandSelection();
        }
    };
})();
