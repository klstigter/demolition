// Shared by every DHX add-in with hover tooltips: keeps a tooltip invisible until the mouse has
// rested on the same item for "Daily Optimizer Setup"."Tooltip Delay (sec.)".
// Each add-in still shows/hides/positions its tooltip itself. The CSS animation below restarts
// whenever a tooltip is (re)displayed and holds it at visibility:hidden for the delay; the observer
// restarts it when the content changes while displayed (mouse moved straight to another item).
// Drag feedback (#pool-drag-tooltip, .sequence-drag-tooltip) is deliberately not delayed.
(function () {
    var SELECTORS = [
        '.gantt_tooltip', '.dhtmlXTooltip:not(#pool-drag-tooltip)', '#bc_DayPlanning_tooltip',
        '#res-filter-tooltip-popup', '#gnt-filter-tooltip-popup', '#tsk-filter-tooltip-popup',
        '#res-section-tooltip-popup', '.dps-tooltip', '.cpo-event-tip', '.cpo-daily-summary-tip',
        '.request-detail-tooltip', '.assignment-detail-tooltip', '.resource-skill-warning-tooltip',
        '.bc-hover-tip'
    ];
    var style = document.createElement('style');
    style.textContent =
        '@keyframes bcTooltipDelay{from,to{visibility:hidden}}' +
        SELECTORS.join(',') +
        '{animation-name:bcTooltipDelay !important;animation-duration:var(--tooltip-delay,1000ms) !important;}';
    document.head.appendChild(style);

    var tips = new WeakMap(); // tooltip element -> { anim, text }
    document.addEventListener('animationstart', function (e) {
        if (e.animationName !== 'bcTooltipDelay') return;
        var el = e.target;
        var tip = tips.get(el);
        if (!tip) {
            tip = {};
            tips.set(el, tip);
            new MutationObserver(function () {
                var text = el.textContent;
                if (text === tip.text) return; // same item, content just re-rendered by a mouse move
                tip.text = text;
                if (!tip.anim || tip.anim.playState === 'idle') return; // hidden meanwhile
                tip.anim.currentTime = 0;
                tip.anim.play();
            }).observe(el, { childList: true, characterData: true, subtree: true });
        }
        tip.text = el.textContent;
        tip.anim = el.getAnimations().find(function (a) { return a.animationName === 'bcTooltipDelay'; });
    });
})();

// AL-callable (ControlReady)
function SetTooltipDelay(delayMs) {
    document.documentElement.style.setProperty('--tooltip-delay', delayMs + 'ms');
}
window.SetTooltipDelay = SetTooltipDelay;
