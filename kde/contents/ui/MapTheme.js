// Keep the site's quick switch consistent with its own appearance picker.
function rememberQuickTheme(storage, before) {
    const after = storage.getItem("darkMode")
    if (before === after || (after !== "true" && after !== "false")) return
    storage.setItem("themeMode", JSON.stringify(after === "true" ? "dark" : "light"))
    storage.setItem("autoSwitchDarkMode", "false")
}

// Run in the top document's isolated application world. A quick click followed
// by an immediate tab change can hide the page before a timer gets a turn.
if (typeof window !== "undefined" && window === window.top && location.origin === "https://alerts.in.ua") {
    let pending = null
    function finishSwitch() {
        if (!pending) return
        const before=pending.before
        if (before!==localStorage.getItem("darkMode")) {
            rememberQuickTheme(localStorage, before)
            pending=null
        }
    }
    document.addEventListener("click", event => {
        if (!event.isTrusted) return
        if (event.target.closest?.(".theme-mode, .theme-settings")) pending=null
        if (!event.target.closest?.(".modes-button")) return
        const change={before:localStorage.getItem("darkMode")}
        pending=change
        queueMicrotask(finishSwitch)
        for (const delay of [0,80,320,800])
            setTimeout(()=>{ if (pending===change) finishSwitch() },delay)
        setTimeout(()=>{ if (pending===change) pending=null },1000)
    }, true)
    window.addEventListener("pagehide", finishSwitch)
    document.addEventListener("visibilitychange", finishSwitch)

    // Preserve native fills, borders, status dots and markers at every scale.
    const style=document.createElement("style")
    style.id="tryvoha-neighbour-labels"
    style.textContent=`
      svg .neighbour-regions text.neighbour-region {
        opacity:1!important;fill:#c3d1e3!important;paint-order:stroke fill;stroke:#101821!important;
        stroke-width:10px!important;stroke-linejoin:round;font-size:77px!important
      }
      .light svg .neighbour-regions text.neighbour-region {fill:#33485c!important;stroke:#f7f9fc!important}
      svg .neighbour-regions text.neighbour-alerted {font-weight:700!important;font-size:83px!important;fill:#fff!important}
      .light svg .neighbour-regions text.neighbour-alerted {fill:#14253c!important}
      svg .neighbour-regions .neighbour-alert-dot {font-size:1.42em!important;stroke-width:8px!important}
    `
    document.head.appendChild(style)
}
