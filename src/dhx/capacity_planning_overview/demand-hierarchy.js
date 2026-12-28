/* Demand hierarchy: selection is a set of the existing CPO occurrence identities.
 * Parent rows are display-only aggregates; persistence still uses the original CPO
 * occurrenceAnchors / pendingSequenceMoves / confirmChanges path. */
Object.assign(CapacityPlanningOverview.prototype, {
    resetDemandSelection() {
        this.clearDemandMarquee();
        this.demandAreaMode = false;
        this.demandSelection = new Set();
        this.demandSelectionOrigins = new Map();
        this.demandExplicitHeaders = new Set();
        this.demandExpanded ||= new Set(['task']);
        this.demandKnownSkills ||= new Set();
        this.clearDemandDragPreview();
        this.demandDrag = null;
        this.demandMessage = '';
    },
    demandOccurrences() {
        const out = [];
        (this.db.workOrderSequences || []).forEach((seq, seqIndex) => {
            (seq.workdays || []).forEach(wd => out.push({
                seq, seqIndex, wd, key: this.occurrenceKey(seq, wd),
                index: this.getOccurrenceDayIndex(seq, wd),
                hours: Number(seq.hoursByWorkday?.[wd] ?? 8)
            }));
        });
        return out;
    },
    demandKeysForRow(row) {
        return this.demandOccurrences().filter(x =>
            row === 'task' || row === 'skill:' + x.seq.skill || row === 'seq:' + x.seqIndex
        ).map(x => x.key);
    },
    demandSelectionState(keys) {
        const selected = keys.filter(k => this.demandSelection.has(k)).length;
        return !selected ? 'none' : selected === keys.length ? 'all' : 'partial';
    },
    demandRowDepth(row) {
        return row==='task'?0:row?.startsWith('skill:')?1:2;
    },
    // A selected child is never an implicitly selected summary bar.
    // A collapsed summary represents its otherwise invisible selected children.
    demandSelectionVisualState(row,keys) {
        const depth=this.demandRowDepth(row);
        const collapsed=depth<2&&!this.demandExpanded.has(row);
        const count=keys.filter(k=>this.demandSelection.has(k)&&
            (collapsed||(this.demandSelectionOrigins.get(k)??2)<=depth)).length;
        return !count?'none':count===keys.length?'all':'partial';
    },
    demandHeaderVisualState(row,keys) {
        return this.demandExplicitHeaders.has(row)?this.demandSelectionState(keys):'none';
    },
    clearDemandSelectedKeys() {
        this.demandSelection.clear();
        this.demandSelectionOrigins.clear();
        this.demandExplicitHeaders.clear();
    },
    demandLabel(row, text, level, expandable) {
        const keys = this.demandKeysForRow(row);
        const state = this.demandSelectionState(keys);
        const expanded = this.demandExpanded.has(row);
        const expand = expandable ? '<button type="button" class="cpo-demand-fold" data-demand-fold="' + cpoEsc(row) + '" aria-label="' + (expanded?'Collapse ':'Expand ') + cpoEsc(text) + '" aria-expanded="' + expanded + '">' + (expanded?'▾':'▸') + '</button>' : '<span class="cpo-demand-indent"></span>';
        const check = '<button type="button" class="cpo-demand-check" data-demand-check="' + cpoEsc(row) + '" role="checkbox" aria-checked="' + (state==='partial'?'mixed':state==='all'?'true':'false') + '" aria-label="Select ' + cpoEsc(text) + '">' + (state==='all'?'✓':state==='partial'?'−':'') + '</button>';
        return '<div class="cpo-demand-row cpo-demand-level-' + level + '" data-demand-row="' + cpoEsc(row) + '" data-selected="' + this.demandHeaderVisualState(row,keys) + '">' + expand + check + '<button type="button" class="cpo-demand-row-label" data-demand-label="' + cpoEsc(row) + '"' + (level==='sequence'?' aria-label="Select '+cpoEsc(text)+'; double-click for time slots"':' title="Select all time slots in '+cpoEsc(text)+'"') + '>' + cpoEsc(text) + '</button></div>';
    },
    demandSections() {
        const sequences = this.db.workOrderSequences || [];
        if (!sequences.length) return [{key:'nodata',section_id:'nodata',label:'No Day Planning lines'}];
        const skills = [...new Set(sequences.map(s => s.skill))];
        for (const skill of skills) {
            if (!this.demandKnownSkills.has(skill)) {
                this.demandKnownSkills.add(skill);
                // Start with skills; reveal sequences only when requested.
                if(this.demandExpandNewSkills) this.demandExpanded.add('skill:' + skill);
            }
        }
        const rows = [];
        const add = (key, label, level, expandable) => rows.push({key,section_id:key,label:this.demandLabel(key,label,level,expandable)});
        add('task', 'Total order', 'task', true);
        if (this.demandExpanded.has('task')) {
            for (const skill of skills) {
                add('skill:' + skill, skill, 'skill', true);
                if (this.demandExpanded.has('skill:' + skill)) {
                    sequences.forEach((seq,i) => {
                        if(seq.skill===skill) add('seq:' + i, 'Sequence ' + (seq.sequenceNo ?? ''), 'sequence', false);
                    });
                }
            }
        }
        this.demandVisibleRows = new Set(rows.map(r => r.key));
        return rows;
    },
    demandEvents(raw) {
        const visible = this.demandVisibleRows || new Set();
        const aggregates = new Map();
        const add = (row, event) => {
            if (!visible.has(row)) return;
            const groupKey = row + '|' + event.dayIndex;
            if (!aggregates.has(groupKey)) {
                aggregates.set(groupKey, {
                    ...event, id:'demand:' + groupKey, section_id:row, demandRow:row,
                    demandLevel:row==='task'?'task':'skill', skill:row==='task'?'':event.skill,
                    hours:0, requestedHours:0, assignedHours:0, shortageHours:0,
                    demandDayKeys:[], demandParts:[]
                });
            }
            const a = aggregates.get(groupKey);
            a.hours += event.hours; a.requestedHours += event.requestedHours;
            a.assignedHours += event.assignedHours; a.shortageHours += event.shortageHours;
            a.demandDayKeys.push(event.demandDayKeys[0]);
            a.demandParts.push({skill:event.skill,sequenceNo:event.sequenceNo,hours:event.hours});
        };
        for (const ev of raw) {
            ev.demandRow = ev.section_id;
            ev.demandLevel = 'sequence';
            ev.demandDayKeys = [this.occurrenceKey(this.db.workOrderSequences[ev.seqIndex], ev.workday)];
            add('task', ev);
            add('skill:' + ev.skill, ev);
        }
        for (const a of aggregates.values()) {
            a.assignedPct = a.hours ? a.assignedHours / a.hours * 100 : 0;
        }
        return [...aggregates.values(), ...raw.filter(ev=>visible.has(ev.section_id))];
    },
    demandScope(ev) {
        // A calendar bar represents one day. Only left-column labels and
        // checkboxes can explicitly select an entire sequence, skill or task.
        return [...new Set(ev?.demandDayKeys || [])];
    },
    demandDragKeys(ev) {
        const dayKeys=this.demandScope(ev);
        // Includes partially selected aggregates: a filled/dashed selected day
        // bar is a handle for the exact selection, not for its complete row.
        return this.demandSelectionVisualState(ev.demandRow,dayKeys)!=='none'?[...this.demandSelection]:dayKeys;
    },
    demandSelectDay(ev,e) {
        const keys=this.demandScope(ev);
        const toggle=!!(e?.ctrlKey||e?.metaKey);
        const additive=toggle||!!e?.shiftKey;
        if(!additive&&this.demandSelectionVisualState(ev.demandRow,keys)!=='none')return;
        this.demandSelect(keys,additive,toggle,ev.demandRow);
    },
    demandEventClass(ev) {
        const state = this.demandSelectionVisualState(ev.demandRow,ev.demandDayKeys || []);
        return ' cpo-demand-event-' + (ev.demandLevel || 'sequence') + (state==='all'?' cpo-demand-selected':state==='partial'?' cpo-demand-partial':'');
    },
    demandSelect(keys, additive, toggle, row, explicitHeader=false) {
        if (!additive) this.clearDemandSelectedKeys();
        const remove = toggle && keys.length > 0 && keys.every(k=>this.demandSelection.has(k));
        const depth=this.demandRowDepth(row);
        for (const key of keys) {
            if(remove){this.demandSelection.delete(key);this.demandSelectionOrigins.delete(key);}
            else {this.demandSelection.add(key);this.demandSelectionOrigins.set(key,Math.min(this.demandSelectionOrigins.get(key)??2,depth));}
        }
        if(explicitHeader&&row) {
            if(remove)this.demandExplicitHeaders.delete(row);
            else this.demandExplicitHeaders.add(row);
        }
        for(const header of this.demandExplicitHeaders)
            if(this.demandSelectionState(this.demandKeysForRow(header))==='none')this.demandExplicitHeaders.delete(header);
        this.demandMessage = '';
        this.refreshDemandSelection();
    },
    refreshDemandSelection() {
        const host = document.getElementById('cpo-wo-scheduler');
        if (host) {
            host.querySelectorAll('[data-demand-row]').forEach(el => {
                const keys=this.demandKeysForRow(el.dataset.demandRow);
                const state = this.demandSelectionState(keys);
                el.dataset.selected = this.demandHeaderVisualState(el.dataset.demandRow,keys);
                const btn = el.querySelector('[data-demand-check]');
                if (btn) {
                    btn.setAttribute('aria-checked',state==='partial'?'mixed':state==='all'?'true':'false');
                    btn.textContent = state==='all'?'✓':state==='partial'?'−':'';
                }
            });
            host.querySelectorAll('[event_id], [data-event-id]').forEach(el => {
                const ev = this.woScheduler?.getEvent(el.getAttribute('event_id') || el.dataset.eventId);
                if (!ev?.demandDayKeys) return;
                const state = this.demandSelectionVisualState(ev.demandRow,ev.demandDayKeys);
                el.classList.toggle('cpo-demand-selected',state==='all');
                el.classList.toggle('cpo-demand-partial',state==='partial');
                el.setAttribute('data-selection-state',state);
            });
        }
        const count = document.getElementById('cpo-demand-selection');
        if (count) {
            const selected = this.demandOccurrences().filter(x=>this.demandSelection.has(x.key));
            const hours = selected.reduce((n,x)=>n+x.hours,0);
            count.textContent = selected.length ? selected.length + ' time slot' + (selected.length===1?'':'s') + ' selected · ' + hours + 'h' : 'Nothing selected';
            count.classList.toggle('cpo-has-selection',selected.length>0);
            document.getElementById('cpo-demand-clear').disabled = !selected.length;
            document.getElementById('cpo-demand-select-area')?.setAttribute('aria-pressed',String(!!this.demandAreaMode));
            host?.classList.toggle('cpo-demand-area-mode',!!this.demandAreaMode);
        }
        const msg = document.getElementById('cpo-demand-message');
        if (msg) {msg.textContent=this.demandMessage || (this.demandAreaMode?'Drag a rectangle over the time slots to select.':this.demandSelection.size?'Drag a marked time slot to move only this selection. Shift + drag to add more.':'Shift + drag or Select area to mark time slots.'); msg.hidden=false;}
        const sk=this.demandKnownSkills || new Set();
        const openSkills=[...sk].filter(k=>this.demandExpanded.has('skill:'+k)).length;
        const currentView=!this.demandExpanded.has('task')?'task':openSkills===0?'skill':openSkills===sk.size?'sequence':'';
        document.querySelectorAll('[data-demand-view]').forEach(b=>b.setAttribute('aria-pressed',String(b.dataset.demandView===currentView)));
    },
    demandRestoreScroll(left) {
        const apply=()=>{
            this._scrollLock = true;
            this.liveHorizontalOwners().forEach(el=>el.scrollLeft=left);
            const bar=document.getElementById('cpo-shared-scroll');
            if(bar && Math.abs(this.barToOwner(bar.scrollLeft)-left)>0.5)bar.scrollLeft=left+(this._barPad||0);
            this._scrollLock=false;
        };
        apply();
        // DHTMLX can replace a scrolling wrapper during its redraw; re-align once it settles.
        requestAnimationFrame(apply);
    },
    renderDemandHierarchy() {
        const left = this.getScrollOwner('cpo-wo-scheduler')?.scrollLeft || 0;
        const view = this.woScheduler?.matrix?.workorder;
        // Native timeline options event rebuilds the y-axis and keeps the existing Scheduler and listeners.
        const rows=this.demandSections();
        this.applySchedulerContainerHeight(rows.length);
        if(view) {
            view.y_unit=rows;
            this.woScheduler.callEvent('onOptionsLoad',[]);
            this.renderWorkOrder();
        } else {
            this.renderWoScheduler(this.db);
        }
        this.demandRestoreScroll(left);
    },
    bindDemandHierarchy(s) {
        const host = document.getElementById('cpo-wo-scheduler');
        if (!host || host.dataset.demandBound) return;
        host.dataset.demandBound='1';
        this.bindSequenceDetails(host);
        const toolbar=document.createElement('div');
        toolbar.id='cpo-demand-toolbar';
        toolbar.innerHTML='<div class="cpo-demand-tools"><strong>New order</strong><button type="button" data-demand-view="task">Task</button><button type="button" data-demand-view="skill">Skills</button><button type="button" data-demand-view="sequence">Sequences</button></div><div class="cpo-demand-selection-tools"><button type="button" id="cpo-demand-select-area" aria-pressed="false" title="Select a rectangle (also Shift + drag)">Select area</button><span id="cpo-demand-selection" aria-live="polite">Nothing selected</span><button type="button" id="cpo-demand-clear" disabled>Clear selection</button></div><div id="cpo-demand-message" role="status" hidden></div>';
        document.getElementById('cpo-wo-scheduler-wrap').before(toolbar);
        toolbar.addEventListener('click',e=>{
            const view=e.target.closest('[data-demand-view]')?.dataset.demandView;
            if(view){
                this.demandExpanded.clear();
                this.demandExpandNewSkills=view==='sequence';
                if(view!=='task')this.demandExpanded.add('task');
                if(view==='sequence')for(const sk of this.demandKnownSkills)this.demandExpanded.add('skill:'+sk);
                this.renderDemandHierarchy();
            } else if(e.target.id==='cpo-demand-select-area'){
                this.demandAreaMode=!this.demandAreaMode;
                this.demandMessage='';this.refreshDemandSelection();
            } else if(e.target.id==='cpo-demand-clear'){
                this.demandAreaMode=false;
                this.clearDemandSelectedKeys();this.demandMessage='';this.refreshDemandSelection();
            }
        });
        host.addEventListener('click',e=>{
            const fold=e.target.closest('[data-demand-fold]');
            const check=e.target.closest('[data-demand-check]');
            const label=e.target.closest('[data-demand-label]');
            if(!fold&&!check&&!label)return;
            e.stopPropagation();
            if(fold){
                const key=fold.dataset.demandFold;
                this.demandExpanded.has(key)?this.demandExpanded.delete(key):this.demandExpanded.add(key);
                this.renderDemandHierarchy();
            } else if(check){
                this.demandSelect(this.demandKeysForRow(check.dataset.demandCheck),true,true,check.dataset.demandCheck,true);
            } else{
                this.demandSelect(this.demandKeysForRow(label.dataset.demandLabel),e.ctrlKey||e.metaKey,e.ctrlKey||e.metaKey,label.dataset.demandLabel,true);
            }
        },true);
        s.attachEvent('onClick',(id,e)=>{
            const ev=s.getEvent(id);
            if(ev?.demandDayKeys)this.demandSelectDay(ev,e);
            return true;
        });
        // Demand bars are for selection and dragging only. Cancel DHTMLX's
        // native double-click editor too; navigation belongs to sequence labels.
        s.attachEvent('onDblClick',()=>false);
        // DHTMLX's native drag is date-snapped and repaints the event on every
        // date change. Own the pointer gesture for this view instead: no scheduler
        // event mutations or redraws occur until the user releases the group.
        s.config.drag_move=false;
        s.attachEvent('onBeforeDrag',()=>false);
        // Track Shift as well as the pointer-event modifier. The same marquee
        // gesture is exposed by the Select area button for mouse-only operation.
        let shiftHeld=false;
        window.addEventListener('keydown',e=>{if(e.key==='Shift')shiftHeld=true;},true);
        window.addEventListener('keyup',e=>{if(e.key==='Shift')shiftHeld=false;},true);
        window.addEventListener('blur',()=>{shiftHeld=false;});
        // Capture before the scheduler's native gesture handlers. In area mode
        // a failed hit-test must never fall through and start an ordinary move.
        window.addEventListener('pointerdown',e=>{
            if(e.button!==0||e.isPrimary===false||!host.contains(e.target))return;
            this._demandSuppressClick=false;
            const label=e.target.closest('[data-demand-row]');
            if((e.shiftKey||shiftHeld||this.demandAreaMode)&&!label){
                const g=this.demandFloatGeometry();
                e.preventDefault();e.stopImmediatePropagation();
                if(g&&e.clientX>=g.left&&e.clientX<g.right&&e.clientY>=g.top&&e.clientY<g.bottom){
                    this.beginDemandMarquee(e,host,g);
                }else{
                    this.demandMessage='Start the selection inside the date grid.';
                    this.refreshDemandSelection();
                }
                return;
            }
            const node=e.target.closest('.cpo-wo-request-event');
            const id=node?.getAttribute('event_id')||node?.dataset.eventId;
            const ev=id&&s.getEvent(id);
            if(!ev?.demandDayKeys?.length)return;
            // We own the complete pointer gesture, including the initial press.
            // Do not let the native scheduler start a competing mouse gesture.
            e.preventDefault();e.stopImmediatePropagation();
            if(this.demandDrag?.started){this.clearDemandDragPreview();this.demandDrag=null;}
            const keys=this.demandDragKeys(ev);
            const rect=node.getBoundingClientRect();
            this.demandDrag={id,keys,preserveSelection:this.demandSelectionVisualState(ev.demandRow,this.demandScope(ev))!=='none',from:ev.dayIndex,row:ev.demandRow,level:ev.demandLevel,seqIndex:ev.seqIndex,wd:ev.workday,
                pointerId:e.pointerId,startX:e.clientX,startY:e.clientY,x:e.clientX,y:e.clientY,
                anchorX:rect.left+rect.width/2,anchorY:rect.top+rect.height/2,started:false,
                modifiers:{ctrlKey:e.ctrlKey,metaKey:e.metaKey,shiftKey:e.shiftKey},event:ev};
            try{host.setPointerCapture(e.pointerId);}catch(_){}
        },true);
        window.addEventListener('click',e=>{
            if(host.contains(e.target)&&this._demandSuppressClick&&e.detail!==0){
                this._demandSuppressClick=false;
                e.preventDefault();e.stopImmediatePropagation();
            }
        },true);
        const startDrag=drag=>{
            if(drag.started)return true;
            if(!this.demandFloatGeometry())return false;
            drag.started=true;
            if(!drag.preserveSelection){
                this.clearDemandSelectedKeys();
                for(const key of drag.keys)this.demandSelectionOrigins.set(key,this.demandRowDepth(drag.row));
            }
            this.demandSelection=new Set(drag.keys);
            const tip=document.getElementById('cpo-event-tip');if(tip)tip.style.display='none';
            this.refreshDemandSelection();
            return this.buildDemandFloat(drag);
        };
        const finish=(e,cancel=false,missingRelease=false)=>{
            if(this.demandMarquee&&(e?.pointerId===undefined||e.pointerId===this.demandMarquee.pointerId)){
                this.finishDemandMarquee(host,e,cancel);
                return;
            }
            const drag=this.demandDrag;
            if(!drag||(e?.pointerId!==undefined&&e.pointerId!==drag.pointerId))return;
            e?.preventDefault();e?.stopImmediatePropagation();
            this._demandSuppressClick=true;
            if(!cancel&&!missingRelease&&e?.clientX!==undefined){
                drag.x=e.clientX;drag.y=e.clientY;
            }
            // Fast gestures may deliver their final coordinates before a
            // pointermove handler has crossed the threshold.
            if(!cancel&&!drag.started&&Math.hypot(drag.x-drag.startX,drag.y-drag.startY)>=4)
                if(!startDrag(drag))cancel=true;
            const left=this.getScrollOwner('cpo-wo-scheduler')?.scrollLeft||0;
            let result={changed:false};
            if(drag.started&&!cancel){
                // Resolve the actual release synchronously from fresh grid
                // geometry. Never depend on the last animation frame.
                drag.geometry=this.demandFloatGeometry();
                if(drag.geometry){
                    const pos=this.demandFloatPosition(drag,drag.geometry);
                    result=this.moveDemandSelection(drag,pos.target,pos.targetRow);
                }else{cancel=true;}
            }
            this.clearDemandDragPreview();
            this.demandDrag=null;
            if(host.hasPointerCapture(drag.pointerId))host.releasePointerCapture(drag.pointerId);
            if(cancel){
                if(drag.started)this.demandMessage='Move cancelled.';
            }else if(!drag.started){
                // Native click is suppressed for captured presses. Select once.
                this.demandSelectDay(drag.event,drag.modifiers);
            }else if(result.changed){
                this.resetAnchorDependentCaches();
                this.renderWorkOrder();
                this.demandRestoreScroll(left);
                this.markUnconfirmedChange();
            }
            this.refreshDemandSelection();
        };
        window.addEventListener('pointermove',e=>{
            if(this.demandMarquee?.pointerId===e.pointerId){
                if(e.pointerType==='mouse'&&!(e.buttons&1)){this.finishDemandMarquee(host,e,false);return;}
                e.preventDefault();e.stopImmediatePropagation();
                this.paintDemandMarquee(e.clientX,e.clientY);
                return;
            }
            const drag=this.demandDrag;
            if(!drag||e.pointerId!==drag.pointerId)return;
            e.preventDefault();e.stopImmediatePropagation();
            // If the browser missed a mouse-up, finish at the last held
            // pointer position rather than silently discarding a valid move.
            if(e.pointerType==='mouse'&&!(e.buttons&1)){finish(e,false,true);return;}
            drag.x=e.clientX;drag.y=e.clientY;
            if(!drag.started){
                if(Math.hypot(drag.x-drag.startX,drag.y-drag.startY)<4)return;
                if(!startDrag(drag)){finish(e,true);return;}
            }
            this.scheduleDemandFloat(drag);
        },{capture:true,passive:false});
        window.addEventListener('pointerup',e=>finish(e,false),true);
        window.addEventListener('pointercancel',e=>finish(e,true),true);
        host.addEventListener('lostpointercapture',e=>finish(e,true));
        window.addEventListener('blur',()=>finish(null,true));
        document.addEventListener('keydown',e=>{
            if(e.key==='Escape'&&(this.demandDrag||this.demandMarquee)){e.preventDefault();finish(e,true);}
            else if(e.key==='Escape'&&this.demandAreaMode){this.demandAreaMode=false;this.refreshDemandSelection();}
        },true);
        const onScroll=()=>{
            if(this.demandMarquee){
                const m=this.demandMarquee, g=this.demandFloatGeometry();
                if(g){m.geometry=g;m.bars=this.demandMarqueeBars(host,g);this.paintDemandMarquee(m.x,m.y);}
            }
            const drag=this.demandDrag;
            if(drag?.started){drag.geometry=this.demandFloatGeometry();this.scheduleDemandFloat(drag);}
        };
        document.addEventListener('scroll',onScroll,true);
        window.addEventListener('resize',onScroll);
    },
    // A marquee selects only the occurrences represented by intersected visible
    // day-bars; aggregate bars contribute their day keys, never their whole row.
    demandMarqueeKeys(rect,bars,base=[]) {
        const keys=new Set(base);
        for(const bar of bars){
            if(bar.right>=rect.left&&bar.left<=rect.right&&bar.bottom>=rect.top&&bar.top<=rect.bottom)
                for(const key of bar.keys)keys.add(key);
        }
        return keys;
    },
    demandMarqueeOrigins(rect,bars,baseOrigins) {
        const origins=new Map(baseOrigins);
        for(const bar of bars){
            if(bar.right>=rect.left&&bar.left<=rect.right&&bar.bottom>=rect.top&&bar.top<=rect.bottom)
                for(const key of bar.keys)origins.set(key,Math.min(origins.get(key)??2,this.demandRowDepth(bar.row)));
        }
        return origins;
    },
    demandMarqueeBars(host,g) {
        return [...host.querySelectorAll('.cpo-wo-request-event')].map(el=>{
            const event=this.woScheduler?.getEvent(el.getAttribute('event_id')||el.dataset.eventId);
            const r=el.getBoundingClientRect();
            return {left:Math.max(r.left,g.left),right:Math.min(r.right,g.right),top:Math.max(r.top,g.top),bottom:Math.min(r.bottom,g.bottom),keys:event?.demandDayKeys||[],row:event?.demandRow};
        }).filter(r=>r.right>r.left&&r.bottom>r.top&&r.keys.length);
    },
    beginDemandMarquee(e,host,g) {
        this.clearDemandMarquee();
        this.demandDrag=null;
        const root=document.createElement('div');
        root.id='cpo-demand-marquee';root.setAttribute('aria-hidden','true');
        document.body.append(root);
        this.demandMarquee={root,pointerId:e.pointerId,startX:e.clientX,startY:e.clientY,x:e.clientX,y:e.clientY,geometry:g,
            base:new Set(this.demandSelection),baseOrigins:new Map(this.demandSelectionOrigins),bars:this.demandMarqueeBars(host,g)};
        host.classList.add('cpo-demand-marquee-active');
        this.hideSequenceSummary();
        const tip=document.getElementById('cpo-event-tip');if(tip)tip.style.display='none';
        try{host.setPointerCapture(e.pointerId);}catch(_){}
        this.paintDemandMarquee(e.clientX,e.clientY);
    },
    paintDemandMarquee(x,y) {
        const m=this.demandMarquee;if(!m)return;
        m.x=x;m.y=y;
        const g=m.geometry;
        const clampX=v=>Math.max(g.left,Math.min(g.right,v)),clampY=v=>Math.max(g.top,Math.min(g.bottom,v));
        const x1=clampX(m.startX),x2=clampX(x),y1=clampY(m.startY),y2=clampY(y);
        const rect={left:Math.min(x1,x2),right:Math.max(x1,x2),top:Math.min(y1,y2),bottom:Math.max(y1,y2)};
        Object.assign(m.root.style,{left:rect.left+'px',top:rect.top+'px',width:Math.max(1,rect.right-rect.left)+'px',height:Math.max(1,rect.bottom-rect.top)+'px'});
        const keys=this.demandMarqueeKeys(rect,m.bars,m.base);
        const origins=this.demandMarqueeOrigins(rect,m.bars,m.baseOrigins);
        if(keys.size!==this.demandSelection.size||[...keys].some(k=>!this.demandSelection.has(k)||(origins.get(k)??2)!==(this.demandSelectionOrigins.get(k)??2))){
            this.demandSelection=keys;
            this.demandSelectionOrigins=origins;
            this.demandMessage='';
            this.refreshDemandSelection();
        }
    },
    clearDemandMarquee() {
        const m=this.demandMarquee;
        if(m?.root)m.root.remove();
        this.demandMarquee=null;
        const host=document.getElementById?.('cpo-wo-scheduler');
        host?.classList.remove('cpo-demand-marquee-active');
        if(m&&host?.hasPointerCapture(m.pointerId))host.releasePointerCapture(m.pointerId);
    },
    finishDemandMarquee(host,e,cancel=false) {
        const m=this.demandMarquee;if(!m)return;
        if(!cancel&&e?.clientX!==undefined)this.paintDemandMarquee(e.clientX,e.clientY);
        if(cancel){this.demandSelection=m.base;this.demandSelectionOrigins=m.baseOrigins;}
        e?.preventDefault();e?.stopPropagation();
        this._demandSuppressClick=true;
        this.clearDemandMarquee();
        this.demandAreaMode=false;
        this.demandMessage='';
        this.refreshDemandSelection();
    },
    planDemandSelection(drag,target,targetRow) {
        const selected=new Set(drag.keys);
        const all=this.demandOccurrences();
        const moved=all.filter(x=>selected.has(x.key));
        const work=this.dates.map((d,i)=>cpoIsWeekend(d)?-1:i).filter(i=>i>=0);
        const from=work.indexOf(drag.from), to=work.indexOf(target);
        const delta=to-from;
        const working=from>=0&&to>=0;
        const moves=moved.map(x=>{
            const i=work.indexOf(x.index);
            return {x,next:working&&i>=0 ? (work[i+delta]??null) : x.index+target-drag.from,seqIndex:x.seqIndex};
        });
        const result={all,selected,moves,delta,valid:true,changed:false,transfer:false,message:''};
        const fail=message=>({...result,valid:false,message});
        if(!moved.length)return fail('No time slots selected.');
        if(!working)return fail('Choose a working day within the planning window.');
        // A single slot can transfer into a vacant sequence of the same skill.
        if(targetRow!==drag.row){
            if(drag.level!=='sequence'||moved.length!==1||!String(targetRow).startsWith('seq:'))
                return fail('Move groups horizontally; only a single time slot can change sequence.');
            const x=moved[0], destination=Number(String(targetRow).slice(4));
            const seq=this.db.workOrderSequences[destination];
            if(!seq||seq.job!==x.seq.job||seq.task!==x.seq.task||seq.skill!==x.seq.skill||all.some(y=>y.seqIndex===destination&&y.index===target))
                return fail('Choose a vacant sequence of the same skill.');
            moves[0].next=target; moves[0].seqIndex=destination;
            result.changed=true; result.transfer=true;
            return result;
        }
        const occupied=new Set(all.filter(x=>!selected.has(x.key)).map(x=>x.seqIndex+'|'+x.index));
        if(!delta)return result;
        for(const m of moves){
            if(m.next===null||work.indexOf(m.x.index)<0)return fail('Part of the selection would move outside the planning window.');
            const key=m.seqIndex+'|'+m.next;
            if(occupied.has(key))return fail('A time slot is already present in that sequence on the target day.');
            occupied.add(key);
        }
        result.changed=true;
        return result;
    },
    // Project the exact resulting hours for each visible row/day. A partial
    // aggregate retains its stationary demand instead of moving an entire bar.
    demandPreviewCells(plan) {
        const cells=new Map(), visible=this.demandVisibleRows||new Set();
        const map=new Map(plan.moves.map(m=>[m.x.key,m]));
        const bump=(x,index,seqIndex,phase,selected)=>{
            if(index===null||index<0||index>=this.dates.length)return;
            for(const row of ['task','skill:'+x.seq.skill,'seq:'+seqIndex]){
                if(!visible.has(row))continue;
                const key=row+'|'+index;
                if(!cells.has(key))cells.set(key,{row,index,before:0,after:0,incoming:0,outgoing:0});
                const c=cells.get(key);
                c[phase]+=x.hours;
                if(selected)c[phase==='before'?'outgoing':'incoming']+=x.hours;
            }
        };
        for(const x of plan.all){
            const m=map.get(x.key);
            bump(x,x.index,x.seqIndex,'before',!!m);
            bump(x,m?m.next:x.index,m?m.seqIndex:x.seqIndex,'after',!!m);
        }
        return [...cells.values()].filter(c=>c.incoming||c.outgoing);
    },
    clearDemandDragPreview() {
        if(this._capacityChartPreviewPlan) this.updateCapacityChartProposal(null);
        if(this.demandDrag?.frame)cancelAnimationFrame(this.demandDrag.frame);
        document.querySelectorAll?.('#cpo-demand-drag-preview').forEach(el=>el.remove());
        const host=document.getElementById?.('cpo-wo-scheduler');
        host?.querySelectorAll('.cpo-demand-preview-hidden').forEach(e=>e.classList.remove('cpo-demand-preview-hidden'));
        host?.classList.remove('cpo-demand-preview-active');
        document.getElementById?.('cpo-demand-message')?.classList.remove('cpo-demand-preview-invalid');
    },
    demandFloatGeometry() {
        const host=document.getElementById('cpo-wo-scheduler');
        const wrap=document.getElementById('cpo-wo-scheduler-wrap');
        const rowEls=[...host.querySelectorAll('.dhx_timeline_data_row')];
        const rows=[...this.demandVisibleRows];
        const sample=rowEls[0]?.querySelector('.dhx_matrix_cell');
        if(!sample||!wrap)return null;
        const cell=sample.getBoundingClientRect(),bounds=wrap.getBoundingClientRect();
        const label=host.querySelector('[data-demand-row]')?.getBoundingClientRect();
        const rowRect=rowEls[0].getBoundingClientRect();
        const left=Math.max(bounds.left,(label?.right??bounds.left)+1,0);
        const top=Math.max(bounds.top,rowRect.top,0);
        const right=Math.min(bounds.right,window.innerWidth);
        const bottom=Math.min(bounds.bottom,window.innerHeight);
        return {left,top,right,bottom,firstX:cell.left-Number(sample.dataset.colId||0)*cell.width,
            firstY:rowRect.top,width:cell.width,rowHeight:rowRect.height,rows};
    },
    demandFloatChip(c,g,kind,hours) {
        const chip=document.createElement('div');
        chip.className='cpo-demand-preview-chip '+kind;
        Object.assign(chip.style,{left:(c.index*g.width+Math.min(15,g.width*.16))+'px',
            top:(g.rows.indexOf(c.row)*g.rowHeight+1)+'px',
            width:Math.max(12,g.width-Math.min(30,g.width*.32))+'px',
            height:Math.min(22,g.rowHeight-3)+'px'});
        if(hours)chip.textContent=hours+'h';
        return chip;
    },
    buildDemandFloat(drag) {
        const g=this.demandFloatGeometry();
        if(!g)return false;
        drag.geometry=g;
        drag.origin=g;
        // The starting projection splits selected hours from stationary hours,
        // even in a collapsed or partially selected aggregate.
        const startPlan=this.planDemandSelection(drag,drag.from,drag.row);
        const source=this.demandPreviewCells(startPlan).filter(c=>c.outgoing);
        const root=document.createElement('div');root.id='cpo-demand-drag-preview';root.setAttribute('aria-hidden','true');
        const makeLayer=cls=>{const e=document.createElement('div');e.className=cls;root.append(e);return e;};
        drag.stationary=makeLayer('cpo-demand-stationary-layer');
        drag.guide=makeLayer('cpo-demand-guide-layer');
        drag.floating=makeLayer('cpo-demand-floating-layer');
        drag.leaves=document.createElement('div');drag.leaves.className='cpo-demand-floating-leaf-layer';
        drag.floating.append(drag.leaves);
        drag.root=root;
        const affected=new Set(source.map(c=>c.row+'|'+c.index));
        const host=document.getElementById('cpo-wo-scheduler');
        host.querySelectorAll('.cpo-wo-request-event').forEach(el=>{
            const id=el.getAttribute('event_id')||el.dataset.eventId;
            const ev=this.woScheduler.getEvent(id);
            if(ev&&affected.has(ev.demandRow+'|'+ev.dayIndex))el.classList.add('cpo-demand-preview-hidden');
        });
        for(const c of source){
            const row=c.row;
            const rest=c.before-c.outgoing;
            if(rest>0)drag.stationary.append(this.demandFloatChip(c,g,'cpo-demand-preview-stays',rest));
            // Every selected contribution is created once, not recreated when a
            // date is crossed. Translate this single composited group each frame.
            const chip=this.demandFloatChip(c,g,'cpo-demand-floating-chip',c.outgoing);
            const skill=row.startsWith('skill:')?row.slice(6):row.startsWith('seq:')?this.db.workOrderSequences[Number(row.slice(4))]?.skill:null;
            chip.style.setProperty('--float-fill',skill?this.skillMeta(skill).light:'#b2c6d1');
            if(skill)chip.style.setProperty('--skill-text',this.skillMeta(skill).textColor);
            (drag.level==='sequence'&&drag.keys.length===1&&row===drag.row?drag.leaves:drag.floating).append(chip);
        }
        document.body.append(root);
        host.classList.add('cpo-demand-preview-active');
        this.paintDemandFloat(drag);
        return true;
    },
    scheduleDemandFloat(drag) {
        if(drag.frame)return;
        drag.frame=requestAnimationFrame(()=>{
            drag.frame=0;
            if(this.demandDrag===drag&&drag.started)this.paintDemandFloat(drag);
        });
    },
    demandFloatPosition(drag,g) {
        const dx=drag.x-drag.startX,dy=drag.y-drag.startY;
        const anchorX=drag.anchorX+dx,anchorY=drag.anchorY+dy;
        const outsideX=(Number.isFinite(g.left)&&anchorX<g.left)||(Number.isFinite(g.right)&&anchorX>=g.right);
        const outsideY=(Number.isFinite(g.top)&&anchorY<g.top)||(Number.isFinite(g.bottom)&&anchorY>=g.bottom);
        const target=outsideX||outsideY?-1:Math.floor((anchorX-g.firstX)/g.width);
        const rowIndex=Math.floor((anchorY-g.firstY)/g.rowHeight);
        // Whole groups move horizontally. Small vertical pointer errors must
        // not accidentally convert a date move into a rejected row transfer.
        const single=drag.level==='sequence'&&drag.keys?.length===1;
        const targetRow=outsideY?'outside':single?(g.rows[rowIndex]||'outside'):(drag.row||g.rows[rowIndex]||'outside');
        return {dx,dy,target,targetRow};
    },
    paintDemandFloat(drag) {
        const g=drag.geometry;
        if(!g||!drag.root)return;
        const pos=this.demandFloatPosition(drag,g);
        const {dx,dy,target,targetRow}=pos;
        const o=drag.origin;
        const transform=(el,x,y)=>{el.style.transform='translate3d('+x+'px,'+y+'px,0)';};
        // Clip only at the demand viewport. The group itself tracks the pointer
        // at its original grab offset, even between date columns.
        if(drag.paintedGeometry!==g){
            Object.assign(drag.root.style,{left:g.left+'px',top:g.top+'px',width:Math.max(0,g.right-g.left)+'px',height:Math.max(0,g.bottom-g.top)+'px'});
            transform(drag.stationary,g.firstX-g.left,g.firstY-g.top);
            transform(drag.guide,g.firstX-g.left,g.firstY-g.top);
            drag.paintedGeometry=g;
        }
        transform(drag.floating,o.firstX-g.left+dx,o.firstY-g.top);
        if(drag.level==='sequence'&&drag.keys.length===1)transform(drag.leaves,0,dy);
        // Snap positions are separate guides. The floating bars NEVER jump to
        // the guides during a drag, and the guide set changes only at cell edges.
        if(drag.target===target&&drag.targetRow===targetRow)return;
        drag.target=target;drag.targetRow=targetRow;
        const plan=this.planDemandSelection(drag,target,targetRow);
        this.updateCapacityChartProposal(plan);
        drag.guide.replaceChildren();
        if(plan.valid&&plan.changed){
            for(const c of this.demandPreviewCells(plan).filter(c=>c.incoming))
                drag.guide.append(this.demandFloatChip(c,g,'cpo-demand-preview-target',0));
        }
        drag.root.classList.toggle('cpo-demand-invalid-drop',!plan.valid);
        const msg=document.getElementById('cpo-demand-message');
        if(msg){
            const n=plan.moves.length;
            msg.textContent=!plan.valid?'Cannot drop: '+plan.message:
                'Moving '+n+' time slot'+(n===1?'':'s')+' · '+(plan.transfer?'to another sequence':!plan.delta?'original position':(plan.delta>0?'+':'')+plan.delta+' working day'+(Math.abs(plan.delta)===1?'':'s'));
            msg.classList.toggle('cpo-demand-preview-invalid',!plan.valid);
        }
    },
    moveDemandSelection(drag,target,targetRow) {
        const plan=this.planDemandSelection(drag,target,targetRow);
        if(!plan.valid){
            this.demandMessage='Move cancelled: '+plan.message;
            return {changed:false};
        }
        if(!plan.changed){this.demandSelection=plan.selected;this.demandMessage='';return {changed:false};}
        if(plan.transfer){
            const m=plan.moves[0];
            if(!this.moveOccurrenceToSequence(m.x.seqIndex,m.x.wd,m.seqIndex,m.next)){
                this.demandMessage='Move cancelled: choose a vacant sequence of the same skill.';
                return {changed:false};
            }
            const occurrence=this.demandOccurrences().find(y=>y.seqIndex===m.seqIndex&&y.index===m.next);
            this.clearDemandSelectedKeys();
            if(occurrence){this.demandSelection.add(occurrence.key);this.demandSelectionOrigins.set(occurrence.key,2);}
            this.demandMessage='1 time slot moved to another sequence.';
            return {changed:true};
        }
        for(const m of plan.moves)this.setOccurrenceDayIndex(m.x.seq,m.x.wd,m.next);
        this.demandSelection=plan.selected;
        this._bulkAnchorHint=null;
        const delta=plan.delta,n=plan.moves.length;
        this.demandMessage=n+' time slot'+(n===1?'':'s')+' moved '+Math.abs(delta)+' working day'+(Math.abs(delta)===1?'':'s')+' '+(delta>0?'later':'earlier')+'.';
        return {changed:true};
    },
    demandAggregateTooltip(ev) {
        return '<div class="standard-tooltip-context"><b>'+cpoEsc(ev.demandLevel==='task'?'Task demand':ev.skill)+' · '+cpoEsc(cpoFormatDateOnly(ev.start_date))+'</b></div><div style="padding:6px 0">Requested: <b>'+ev.hours+'h</b> · Assigned: '+ev.assignedHours+'h'+(ev.shortageHours?' · Shortage: '+ev.shortageHours+'h':'')+'</div><table class="standard-tooltip-table"><thead><tr><th>Skill</th><th>Sequence</th><th>Hours</th></tr></thead><tbody>'+ev.demandParts.map(p=>'<tr><td>'+cpoEsc(p.skill)+'</td><td>'+cpoEsc(p.sequenceNo)+'</td><td>'+p.hours+'h</td></tr>').join('')+'</tbody></table><div style="padding-top:6px">Select or drag the time slots represented by this day.</div>';
    }
});
