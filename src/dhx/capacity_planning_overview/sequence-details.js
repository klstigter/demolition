/* Read-only sequence inspection for the floating demand in section 2.
   The proposed placement and the original Day Planning record identity are separate. */
Object.assign(CapacityPlanningOverview.prototype,{
    sequenceDetailDateParts(date){
        if(!date||!Number.isFinite(date.getTime()))return {date:'—',weekday:'—',week:'—'};
        const weekdays=['Sunday','Monday','Tuesday','Wednesday','Thursday','Friday','Saturday'];
        const months=['jan','feb','mar','apr','may','jun','jul','aug','sep','oct','nov','dec'];
        return {date:date.getDate()+'-'+months[date.getMonth()]+'-'+String(date.getFullYear()).slice(-2),
            weekday:weekdays[date.getDay()],week:cpoIsoWeekNumber(date)};
    },
    sequenceDetailDate(date){
        const parts=this.sequenceDetailDateParts(date);
        return parts.date==='—'?'—':parts.weekday+' '+parts.date;
    },
    sequenceDetailHours(n){
        return (Number(n)||0).toFixed(2);
    },
    demandSequenceDetail(seqIndex){
        const seq=this.db.workOrderSequences?.[seqIndex];
        if(!seq)return null;
        const lines=(this.db.dayPlanningLines||[]).filter(l=>
            l.workOrderNo===this.db.workOrder?.no&&l.job===seq.job&&l.task===seq.task&&l.requestedSkill===seq.skill);
        // Look up slots using their original identity even after a local date move
        // or transfer to another sequence. Show their proposed dates in the list.
        const byOriginal=new Map();
        for(const line of lines){
            const key=String(line.sequenceNo)+'|'+line.requestDate;
            if(!byOriginal.has(key))byOriginal.set(key,[]);
            byOriginal.get(key).push(line);
        }
        const rows=[];
        const occurrences=this.demandOccurrences().filter(x=>x.seqIndex===seqIndex);
        for(const x of occurrences){
            const transfer=this.pendingSequenceMoves?.[x.key];
            const oldWd=transfer?.originalWd??x.wd;
            const oldSeq=transfer?.originalSequenceNo??seq.sequenceNo;
            const originalDate=this.dates[this.idxWork(0,oldWd)];
            const proposedDate=this.dates[x.index];
            const changed=!!transfer||!originalDate||!proposedDate||originalDate.getTime()!==proposedDate.getTime();
            const matched=originalDate?byOriginal.get(String(oldSeq)+'|'+cpoFormatDateOnly(originalDate))||[]:[];
            for(const line of matched.length?matched:[null]){
                // A moved slot's old assignment does not cover its proposed date.
                // This mirrors the demo's Confirm behavior (clear moved assignments).
                const requested=Number(line?.requestedHours??x.hours)||0;
                const assigned=changed?0:Math.min(requested,Math.max(0,Number(line?.assignedHours)||0));
                rows.push({
                    date:proposedDate,originalDate,changed,
                    requestStart:line?.requestedStartTime||'',requestEnd:line?.requestedEndTime||'',
                    requested,assigned,open:Math.max(0,requested-assigned),
                    resource:assigned>0?(line?.assignedResourceName||line?.assignedResourceNo||'Unspecified resource'):'',
                    assignedStart:assigned>0?(line?.assignedStartTime||''):'',assignedEnd:assigned>0?(line?.assignedEndTime||''):'',
                    fallback:!line
                });
            }
        }
        rows.sort((a,b)=>(a.date?.getTime()??Infinity)-(b.date?.getTime()??Infinity)||a.requestStart.localeCompare(b.requestStart));
        const resources=new Map();
        let requested=0,assigned=0,open=0;
        const add=(name,r,a)=>{
            if(!resources.has(name))resources.set(name,{name,open:0,assigned:0});
            const row=resources.get(name);row.open+=r;row.assigned+=a;
        };
        for(const row of rows){
            requested+=row.requested;assigned+=row.assigned;open+=row.open;
            if(row.assigned>0)add(row.resource,0,row.assigned);
            if(row.open>0)add('Unassigned',row.open,0);
        }
        return {seq,rows,requested,assigned,open,resources:[...resources.values()],percentage:requested?Math.min(100,Math.round(assigned/requested*100)):0,
            firstDate:rows[0]?.date,lastDate:rows[rows.length-1]?.date,
            jobDescription:this.db.project?.description||'',taskDescription:this.db.workOrder?.description||''};
    },
    sequenceSummaryHtml(d){
        const esc=cpoEsc,hr=n=>this.sequenceDetailHours(n),date=x=>esc(this.sequenceDetailDate(x));
        return '<div class="cpo-sequence-tip-heading">'+esc(d.seq.skill)+' · Seq '+esc(d.seq.sequenceNo)+'</div>'+
            '<div class="cpo-sequence-overline">Job and task</div>'+
            '<div class="cpo-sequence-context"><strong>'+esc(d.seq.job)+'</strong> '+esc(d.jobDescription)+'</div>'+
            '<div class="cpo-sequence-context"><strong>'+esc(d.seq.task)+'</strong> '+esc(d.taskDescription)+'</div>'+
            '<div class="cpo-sequence-dates"><div><span>Start Date</span><b>'+date(d.firstDate)+'</b></div><div><span>End Date</span><b>'+date(d.lastDate)+'</b></div></div>'+
            '<div class="cpo-sequence-overline">Resources &amp; hours</div>'+
            '<table class="cpo-sequence-resource-table"><thead><tr><th>Resource</th><th>Open Request</th><th>Assigned</th></tr></thead><tbody>'+
            d.resources.map(r=>'<tr><td>'+esc(r.name)+'</td><td>'+hr(r.open)+'</td><td>'+hr(r.assigned)+'</td></tr>').join('')+
            '<tr class="cpo-sequence-totals"><td>Total hours</td><td>'+hr(d.open)+'</td><td>'+hr(d.assigned)+'</td></tr></tbody></table>'+
            '<div class="cpo-sequence-outstanding"><span>Outstanding hours</span><strong>'+hr(d.open)+'</strong></div>'+
            '<div class="cpo-sequence-progress" role="progressbar" aria-valuemin="0" aria-valuemax="100" aria-valuenow="'+d.percentage+'"><span style="width:'+d.percentage+'%"></span></div>'+
            '<div class="cpo-sequence-tip-foot">'+d.percentage+'% assigned</div>';
    },
    hideSequenceSummary(){
        const tip=document.getElementById?.('cpo-event-tip');
        if(tip?.classList.contains('cpo-sequence-summary-tip')){
            tip.style.display='none';
            tip.classList.remove('cpo-sequence-summary-tip');
        }
        this._sequenceHoverIndex=null;
    },
    showSequenceSummary(index,anchor,pointer){
        if(this.demandDrag?.started||this.demandMarquee||document.querySelector('dialog[open]'))return;
        const tip=document.getElementById('cpo-event-tip');
        if(!tip)return;
        if(this._sequenceHoverIndex!==index||!tip.classList.contains('cpo-sequence-summary-tip')||tip.style.display!=='block'){
            const details=this.demandSequenceDetail(index);
            if(!details)return;
            tip.classList.remove('cpo-group-tip','cpo-stats-tip');
            tip.classList.add('cpo-sequence-summary-tip');
            tip.innerHTML=this.sequenceSummaryHtml(details);
            tip.style.display='block';
            this._sequenceHoverIndex=index;
        }
        const a=anchor.getBoundingClientRect(),b=tip.getBoundingClientRect();
        const px=pointer?.clientX??a.left+14,py=pointer?.clientY??a.bottom;
        const x=Math.max(8,Math.min(window.innerWidth-b.width-8,px+12));
        const y=py+12+b.height<=window.innerHeight-8?py+12:Math.max(8,py-b.height-12);
        tip.style.left=x+'px';tip.style.top=y+'px';
    },
    bindSequenceDetails(host){
        // One summary popup for sequence labels and bars; the shared event-tip
        // element is also used by the existing skill/task and current-plan views.
        const row=e=>e.target.closest?.('[data-demand-row^="seq:"]');
        const index=el=>Number(el.dataset.demandRow.slice(4));
        host.addEventListener('focusin',e=>{
            const el=row(e);
            if(el)this.showSequenceSummary(index(el),el);
        });
        host.addEventListener('focusout',e=>{const el=row(e);if(el&&!el.contains(e.relatedTarget))this.hideSequenceSummary();});
        host.addEventListener('dblclick',e=>{
            const el=row(e);if(!el)return;
            if(e.target.closest('[data-demand-check]'))return;
            e.preventDefault();e.stopImmediatePropagation();
            this.openDemandSequenceDetail(index(el));
        },true);
        host.addEventListener('keydown',e=>{
            const el=row(e);if(el&&e.key==='Enter'&&e.ctrlKey){
                e.preventDefault();this.openDemandSequenceDetail(index(el));
            }
        });
        host.addEventListener('pointerdown',()=>this.hideSequenceSummary(),true);
        document.addEventListener('scroll',()=>this.hideSequenceSummary(),true);
        document.addEventListener('keydown',e=>{if(e.key==='Escape')this.hideSequenceSummary();},true);
    },
    openDemandSequenceDetail(index){
        const d=this.demandSequenceDetail(index);
        if(!d)return;
        this.hideSequenceSummary();
        const oldTip=document.getElementById('cpo-event-tip');if(oldTip)oldTip.style.display='none';
        let dialog=document.getElementById('cpo-sequence-details');
        if(!dialog){
            dialog=document.createElement('dialog');dialog.id='cpo-sequence-details';dialog.setAttribute('aria-labelledby','cpo-sequence-page-title');
            document.body.append(dialog);
        }
        const esc=cpoEsc,hr=n=>this.sequenceDetailHours(n),date=x=>esc(this.sequenceDetailDate(x));
        const range=(a,b)=>a&&b?esc(a)+' – '+esc(b):'—';
        dialog.innerHTML='<header class="cpo-sequence-page-header"><div><div class="cpo-sequence-page-parent">Capacity Planning Overview</div><h2 id="cpo-sequence-page-title">Day Planning Sequence</h2><div class="cpo-sequence-page-subtitle">'+esc(d.seq.skill)+' · Sequence '+esc(d.seq.sequenceNo)+'</div></div><form method="dialog"><button type="submit" class="cpo-sequence-back" autofocus>Back to planning</button></form></header>'+
            '<div class="cpo-sequence-page-context"><div><span>Job</span><strong>'+esc(d.seq.job)+' · '+esc(d.jobDescription)+'</strong></div><div><span>Task</span><strong>'+esc(d.seq.task)+' · '+esc(d.taskDescription)+'</strong></div><div><span>Start date</span><strong>'+date(d.firstDate)+'</strong></div><div><span>End date</span><strong>'+date(d.lastDate)+'</strong></div></div>'+
            '<div class="cpo-sequence-page-summary"><div><span>Time slots</span><strong>'+d.rows.length+'</strong></div><div><span>Requested hours</span><strong>'+hr(d.requested)+'</strong></div><div><span>Assigned hours</span><strong>'+hr(d.assigned)+'</strong></div><div><span>Outstanding hours</span><strong class="'+(d.open?'cpo-sequence-outstanding-value':'cpo-sequence-assigned-value')+'">'+hr(d.open)+'</strong></div></div>'+
            '<div class="cpo-sequence-page-list-title"><h3>Time slots</h3>'+(d.rows.some(r=>r.changed)?'<span>Proposed placement · not yet confirmed</span>':'')+'</div>'+
            '<div class="cpo-sequence-page-table-wrap" tabindex="0" role="region" aria-label="Scrollable time slots"><table class="cpo-sequence-page-table"><thead><tr><th rowspan="2">Date</th><th rowspan="2">Weekday</th><th rowspan="2" class="cpo-sequence-slot-week">Week No.</th><th colspan="2" class="cpo-sequence-table-group">Request</th><th colspan="3" class="cpo-sequence-table-group">Assigned</th><th rowspan="2" class="num">Open request</th></tr><tr><th>Start / End</th><th class="num">Hours</th><th>Resource</th><th>Start / End</th><th class="num">Hours</th></tr></thead><tbody>'+
            d.rows.map(r=>{const parts=this.sequenceDetailDateParts(r.date);return '<tr><td class="cpo-sequence-slot-date">'+esc(parts.date)+(r.changed?'<span class="cpo-sequence-original-date">From '+esc(this.sequenceDetailDateParts(r.originalDate).date)+'</span>':'')+'</td><td class="cpo-sequence-slot-weekday">'+esc(parts.weekday)+'</td><td class="cpo-sequence-slot-week">'+esc(parts.week)+'</td><td>'+range(r.requestStart,r.requestEnd)+'</td><td class="num">'+hr(r.requested)+'</td><td>'+(r.resource?esc(r.resource):'<span class="cpo-sequence-unassigned">Unassigned</span>')+'</td><td>'+range(r.assignedStart,r.assignedEnd)+'</td><td class="num">'+hr(r.assigned)+'</td><td class="num">'+hr(r.open)+'</td></tr>'}).join('')+
            (!d.rows.length?'<tr><td colspan="9">No time slots in this sequence.</td></tr>':'')+'</tbody><tfoot><tr><td colspan="4">Total</td><td class="num">'+hr(d.requested)+'</td><td colspan="2"></td><td class="num">'+hr(d.assigned)+'</td><td class="num">'+hr(d.open)+'</td></tr></tfoot></table></div>';
        if(!dialog.open)dialog.showModal();
    }
});
