// Run: node --test test/js
// Floating demand (CPO section 2): pure functions of src/dhx/capacity_planning_overview/floating-demand.js
// and the wiring of its JS->AL events.
const test = require('node:test');
const assert = require('node:assert');
const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..', '..');
const dir = path.join(root, 'src', 'dhx', 'capacity_planning_overview');
const F = require(path.join(dir, 'floating-demand.js'));

const seqs = [
    { skill: 'CARP', job: 'J1', task: '1000' },   // 0
    { skill: 'CARP', job: 'J1', task: '1000' },   // 1
    { skill: 'PLUMB', job: 'J1', task: '1000' }   // 2
];
const slot = (id, over) => Object.assign({ id: id, version: 1, requiredHours: 8, status: 'Outstanding' }, over || {});
const occ = (id, index, over) => Object.assign({
    key: 'f' + id, index: index, skill: 'CARP', job: 'J1', task: '1000', seqIndex: 0, fixed: false, unres: index === null,
    hours: 8, slot: slot(id)
}, over || {});
const base = (o) => Object.assign({ blockers: [], seqs: seqs, grabbedUnres: false, single: false, dateCount: 30, targetRow: 'seq:0' }, o);

test('group move keeps the offsets between the slots (calendar days, weekends allowed)', () => {
    const items = [occ(1, 2), occ(2, 4), occ(3, 9)];
    const plan = F.planMoves(base({ occ: items, selected: new Set(['f1', 'f2', 'f3']), from: 2, target: 5 }));
    assert.ok(plan.valid && plan.changed);
    assert.deepStrictEqual(plan.moves.map(m => m.next), [5, 7, 12]);
    assert.strictEqual(plan.delta, 3);
    assert.ok(plan.moves.every(m => m.moved));
});

test('group move: a date-locked slot and a slot outside the window stay where they are', () => {
    const items = [occ(1, 2), occ(2, 3, { fixed: true }), occ(3, 99)];
    const plan = F.planMoves(base({ occ: items, selected: new Set(['f1', 'f2', 'f3']), from: 2, target: 6 }));
    assert.ok(plan.valid && plan.changed);
    const byKey = Object.fromEntries(plan.moves.map(m => [m.x.key, m]));
    assert.strictEqual(byKey.f1.next, 6);
    assert.strictEqual(byKey.f2.moved, false);
    assert.strictEqual(byKey.f2.next, 3);
    assert.strictEqual(byKey.f3.moved, false);
});

test('a single date-locked slot cannot be moved to another date', () => {
    const plan = F.planMoves(base({ occ: [occ(1, 2, { fixed: true })], selected: new Set(['f1']), from: 2, target: 4, single: true }));
    assert.strictEqual(plan.valid, false);
    assert.match(plan.message, /fixed/);
});

test('a group that would leave the planning window is refused as a whole', () => {
    const plan = F.planMoves(base({ occ: [occ(1, 2), occ(2, 28)], selected: new Set(['f1', 'f2']), from: 2, target: 5 }));
    assert.strictEqual(plan.valid, false);
    assert.match(plan.message, /outside the planning window/);
});

test('drop on a date outside the window is refused', () => {
    const plan = F.planMoves(base({ occ: [occ(1, 2)], selected: new Set(['f1']), from: 2, target: -1, single: true }));
    assert.strictEqual(plan.valid, false);
});

test('skill compatibility: same skill sequence ok, other skill refused, new sequence only for the own skill', () => {
    const one = [occ(1, 2)];
    const sel = new Set(['f1']);
    const ok = F.planMoves(base({ occ: one, selected: sel, from: 2, target: 2, single: true, targetRow: 'seq:1' }));
    assert.ok(ok.valid && ok.changed && ok.transfer);
    assert.strictEqual(ok.moves[0].seqIndex, 1);
    assert.strictEqual(ok.moves[0].next, 2);

    const other = F.planMoves(base({ occ: one, selected: sel, from: 2, target: 2, single: true, targetRow: 'seq:2' }));
    assert.strictEqual(other.valid, false);
    assert.match(other.message, /own skill/);

    const fresh = F.planMoves(base({ occ: one, selected: sel, from: 2, target: 3, single: true, targetRow: 'new:CARP' }));
    assert.ok(fresh.valid && fresh.transfer && fresh.moves[0].toNew);

    const wrongNew = F.planMoves(base({ occ: one, selected: sel, from: 2, target: 3, single: true, targetRow: 'new:PLUMB' }));
    assert.strictEqual(wrongNew.valid, false);
});

test('a group never changes sequence (only a single slot can)', () => {
    const plan = F.planMoves(base({ occ: [occ(1, 2), occ(2, 3)], selected: new Set(['f1', 'f2']), from: 2, target: 2, single: false, targetRow: 'seq:1' }));
    assert.ok(plan.valid);
    assert.strictEqual(plan.changed, false);
});

test('collisions: occupied cell of the target sequence (also by an accepted slot) is refused', () => {
    const items = [occ(1, 2), occ(2, 5, { seqIndex: 1 })];
    const hit = F.planMoves(base({ occ: items, selected: new Set(['f1']), from: 2, target: 5, single: true, targetRow: 'seq:1' }));
    assert.strictEqual(hit.valid, false);
    assert.match(hit.message, /already present/);

    const accepted = F.planMoves(base({ occ: [occ(1, 2)], blockers: [{ seqIndex: 0, index: 7 }], selected: new Set(['f1']), from: 2, target: 7, single: true }));
    assert.strictEqual(accepted.valid, false);

    // a slot may move onto the cell another selected slot leaves
    const swap = F.planMoves(base({ occ: [occ(1, 2), occ(2, 3)], selected: new Set(['f1', 'f2']), from: 2, target: 3 }));
    assert.ok(swap.valid);
});

test('an undated slot is placed on the dropped date; only the grabbed kind moves', () => {
    const items = [occ(1, null), occ(2, 4)];
    const plan = F.planMoves(base({ occ: items, selected: new Set(['f1', 'f2']), grabbedUnres: true, from: 0, target: 9 }));
    assert.ok(plan.valid && plan.changed);
    const byKey = Object.fromEntries(plan.moves.map(m => [m.x.key, m]));
    assert.strictEqual(byKey.f1.next, 9);
    assert.strictEqual(byKey.f1.moved, true);
    assert.strictEqual(byKey.f2.moved, false);
});

test('save payload: only moved slots, version and times, toSequenceNo for sequence moves', () => {
    const items = [
        occ(1, 2, { slot: slot(1, { version: 3, reqStart: '07:00', reqEnd: '15:00' }) }),
        occ(2, 3, { fixed: true, slot: slot(2) }),
        occ(3, 4, { slot: slot(3, { proposedStart: '08:00', proposedEnd: '12:00' }) })
    ];
    const plan = F.planMoves(base({ occ: items, selected: new Set(['f1', 'f2', 'f3']), from: 2, target: 4 }));
    const payload = F.placementPayload(plan.moves, i => '2027-01-' + String(i + 1).padStart(2, '0'), s => seqs[s] && 1);
    assert.deepStrictEqual(payload.map(p => p.id), [1, 3]);
    assert.deepStrictEqual(payload[0], { id: 1, version: 3, proposedDate: '2027-01-05', proposedStart: '07:00', proposedEnd: '15:00' });
    assert.strictEqual(payload[1].proposedStart, '08:00');
    assert.strictEqual('toSequenceNo' in payload[0], false);

    const t = F.planMoves(base({ occ: [occ(1, 2)], selected: new Set(['f1']), from: 2, target: 2, single: true, targetRow: 'new:CARP' }));
    assert.strictEqual(F.placementPayload(t.moves, () => 'x', () => 5)[0].toSequenceNo, 0);
    const u = F.planMoves(base({ occ: [occ(1, 2)], selected: new Set(['f1']), from: 2, target: 2, single: true, targetRow: 'seq:1' }));
    assert.strictEqual(F.placementPayload(u.moves, () => 'x', si => si + 10)[0].toSequenceNo, 11);
});

test('effective date: proposed, else fixed requested, else mapped; accepted keeps its own date; none = unresolved', () => {
    assert.strictEqual(F.effectiveDate({ status: 'Outstanding', proposedDate: '2027-01-05', mappedDate: '2027-01-08' }), '2027-01-05');
    assert.strictEqual(F.effectiveDate({ status: 'Outstanding', dateLocked: true, requestedDate: '2027-01-15', mappedDate: '2027-01-08' }), '2027-01-15');
    assert.strictEqual(F.effectiveDate({ status: 'Outstanding', mappedDate: '2027-01-08' }), '2027-01-08');
    assert.strictEqual(F.effectiveDate({ status: 'Outstanding' }), '');
    assert.strictEqual(F.effectiveDate({ status: 'Accepted', proposedDate: '2027-01-05', mappedDate: '' }), '2027-01-05');
});

test('new-request layer of the graph: hours per day and skill, undated/out-of-window slots add nothing', () => {
    const items = [
        { index: 1, skill: 'CARP', hours: 8 }, { index: 1, skill: 'CARP', hours: 4 }, { index: 1, skill: 'PLUMB', hours: 2 },
        { index: 3, skill: 'CARP', hours: 8 }, { index: null, skill: 'CARP', hours: 8 }, { index: 7, skill: 'CARP', hours: 8 }
    ];
    const extra = F.newRequestByDay(items, 5, ['CARP', 'PLUMB']);
    assert.strictEqual(extra.length, 5);
    assert.deepStrictEqual(extra[1], { CARP: 12, PLUMB: 2 });
    assert.deepStrictEqual(extra[3], { CARP: 8, PLUMB: 0 });
    assert.deepStrictEqual(extra[0], { CARP: 0, PLUMB: 0 });
});

test('capacity overlay while dragging: moving a slot shifts its hours and the shortage follows', () => {
    // existing request 10h on day 1 and 0h on day 2, capacity 16h each; new slot of 8h moves from day 1 to day 2
    const existing = [0, 10, 0], capacity = [16, 16, 16];
    const shortageOf = extra => extra.map((d, i) => Math.max(0, existing[i] + Object.values(d).reduce((a, b) => a + b, 0) - capacity[i]));
    const before = F.newRequestByDay([{ index: 1, skill: 'CARP', hours: 8 }], 3, ['CARP']);
    assert.deepStrictEqual(shortageOf(before), [0, 2, 0]);
    const after = F.newRequestByDay([{ index: 2, skill: 'CARP', hours: 8 }], 3, ['CARP']);
    assert.deepStrictEqual(shortageOf(after), [0, 0, 0]);
});

test('acceptance dialog: shortage lines only for days that carry a selected slot', () => {
    const rows = [{ index: 0, shortage: 4 }, { index: 1, shortage: 0 }, { index: 2, shortage: 6 }];
    const lines = F.shortageLines(rows, [{ index: 0, skill: 'CARP' }, { index: 0, skill: 'CARP' }, { index: 0, skill: 'PLUMB' }, { index: 1, skill: 'CARP' }]);
    assert.deepStrictEqual(lines, [{ index: 0, shortage: 4, skills: ['CARP', 'PLUMB'] }]);
});

test('floating events are declared on the control add-in and every raised event exists', () => {
    const al = fs.readFileSync(path.join(dir, 'DHXCapacityPlanningOverviewAddin.ControlAddin.al'), 'utf8');
    const js = fs.readFileSync(path.join(dir, 'floating-demand.js'), 'utf8');
    for (const ev of ['OnVisibleWindowChanged', 'OnSetAnchorDate', 'OnPreviewAcceptance', 'OnAcceptFloating']) {
        assert.match(al, new RegExp('event ' + ev + '\\('), ev + ' declared');
        assert.ok(js.includes("'" + ev + "'"), ev + ' raised');
    }
    for (const p of ['ShowAcceptancePreview', 'ShowAcceptanceResult']) {
        assert.match(al, new RegExp('procedure ' + p + '\\('), p + ' declared');
        assert.match(fs.readFileSync(path.join(dir, 'wrapper.js'), 'utf8'), new RegExp('window\\.' + p + ' '), p + ' defined');
    }
    assert.ok(al.includes('floating-demand.js'), 'script listed');
    assert.ok(al.indexOf('floating-demand.js') > al.indexOf('demand-hierarchy.js'), 'loaded after the demand hierarchy it extends');
});

test('scrollbar carry: shifts by delta, skips non-working days in the scroll direction, avoids occupied cells', () => {
    const off = (i) => i === 5 || i === 6; // Sat/Sun
    const items = [{ key: 'a', seqIndex: 0, index: 2 }, { key: 'b', seqIndex: 0, index: 3 }];
    let r = F.carryPlan({ items, delta: 2, dateCount: 20, occupied: new Set(), isOff: off });
    assert.equal(r.get('a'), 4); assert.equal(r.get('b'), 7); // 5 = Sat -> Mon
    r = F.carryPlan({ items, delta: 3, dateCount: 20, occupied: new Set(), isOff: off });
    assert.equal(r.get('a'), 7); assert.equal(r.get('b'), 8); // both would hit the weekend: no collision
    r = F.carryPlan({ items: [{ key: 'a', seqIndex: 0, index: 7 }], delta: -1, dateCount: 20, occupied: new Set(), isOff: off });
    assert.equal(r.get('a'), 4); // left: Sun -> Fri
    r = F.carryPlan({ items: [{ key: 'a', seqIndex: 0, index: 2 }], delta: 1, dateCount: 20, occupied: new Set(['0|3']), isOff: off });
    assert.equal(r.get('a'), 4);
    assert.equal(F.carryPlan({ items, delta: 30, dateCount: 20, occupied: new Set(), isOff: off }), null);
});

test('scrollbar carry keeps the working-day spacing: no gap after a weekend', () => {
    const off = (i) => i === 3 || i === 4; // Wed 0, Thu 1, Fri 2, Sat 3, Sun 4, Mon 5 ...
    const items = [0, 1, 2, 5, 6].map((i) => ({ key: 'k' + i, seqIndex: 0, index: i }));
    const r = F.carryPlan({ items, delta: 3, dateCount: 20, occupied: new Set(), isOff: off });
    assert.deepEqual(items.map((x) => r.get(x.key)), [5, 6, 7, 8, 9]);
});

test('month strip: counts the sequences with an outstanding slot per date', () => {
    const s = (seqIndex, proposedDate, over) => Object.assign({ seqIndex, proposedDate, status: 'Outstanding' }, over);
    const counts = F.sequencesByDate([
        s(0, '2027-01-04'), s(1, '2027-01-04'), s(2, '2027-01-04'), s(3, '2027-01-04'), s(3, '2027-01-04'),
        s(0, '2027-01-05', { status: 'Accepted' }), s(1, ''), s(2, '', { mappedDate: '2027-01-18' })
    ]);
    assert.deepStrictEqual([...counts], [['2027-01-04', 4], ['2027-01-18', 1]]);
});

test('month strip: spans the months with slots, at least two, widened by Add Month', () => {
    assert.deepStrictEqual(F.monthSpan(['2027-01-18', '2027-01-04'], 0, 0), { first: '2027-01', last: '2027-02' });
    assert.deepStrictEqual(F.monthSpan(['2026-12-29', '2027-02-04'], 0, 0), { first: '2026-12', last: '2027-02' });
    assert.deepStrictEqual(F.monthSpan(['2027-01-04'], 1, 11), { first: '2026-12', last: '2028-01' });
});

test('visible window: widens to the months of the strip and never narrows', () => {
    assert.deepStrictEqual(F.widenWindow('2026-12-30', '2027-01-28', '2027-01-01', '2027-02-28'), { start: '2026-12-30', end: '2027-02-28', days: 61 });
    assert.deepStrictEqual(F.widenWindow('2026-12-30', '2027-02-28', '2026-12-01', '2027-01-31'), { start: '2026-12-01', end: '2027-02-28', days: 90 });
});
