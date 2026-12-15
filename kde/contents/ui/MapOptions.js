.pragma library

// Only display preferences are eligible for the native backup. Never persist
// alerts, locations, timestamps, account information or arbitrary web storage.
var flags = ["darkMode","autoSwitchDarkMode","showDurationGradient","contrastMode",
    "interactiveMap","showOblastLabels","showRaionLabels","useOneThreatColor",
    "showAllOccupiedRegions","showNeighbourRegions","autoWatchMode","useZoom",
    "useLeaflet","showRaionBorders","useSatellite","showDnipro","watchModeDim",
    "lowPerformer","useGPUAccelerate","offlineWarning","useLocalTime","rightHandedControls",
    "trackGrouping","showMeshRange","showLongAlerts","showDuration","showWholeWorld","showHromadaLabels","showDistrictLabels"]
var fields = ["themeMode","preset","themeBackgroundColor","backgroundColor","locale",
    "settingsCategory","mapEngine","durationGradientStep","font","fontFamily",
    "fetchMode","durationFormat","trackIconSize","oblastLabels","raionLabels","hromadaLabels"]
var keys = flags.concat(fields)

function normalize(text) {
    if (typeof text!=="string" || text.length>8192) return ""
    let obj
    try { obj=JSON.parse(text) } catch (err) { return "" }
    if (!obj || typeof obj!=="object" || Array.isArray(obj)) return ""
    const result={}
    for (const k of keys) {
        const v=obj[k]
        if (typeof v!=="string" || v.length>48) continue
        if (flags.indexOf(k)!==-1) {
            if (v!=="true" && v!=="false") continue
        } else if (k==="themeMode") {
            if (!/^"(light|dark|system|auto|time)"$/.test(v)) continue
        } else if (k==="backgroundColor" || k==="themeBackgroundColor") {
            if (!/^#[0-9a-f]{6}$/i.test(v)) continue
        } else if (!/^(?:[a-z0-9_-]+|"[a-z0-9_-]+")$/i.test(v)) continue
        result[k]=v
    }
    return Object.keys(result).length ? JSON.stringify(result) : ""
}

var guard = "if(window!==window.top||location.origin!=='https://alerts.in.ua')return '';"
var readScript = "(()=>{" + guard +
    "try{if(!document.querySelector('svg .map-district,.map-track-line,.maplibregl-canvas'))return '';" +
    "const values={}; for(const k of " + JSON.stringify(keys) + "){" +
    "const v=localStorage.getItem(k); if(v!==null&&v.length<=48)values[k]=v;}" +
    "return JSON.stringify(values);}catch(e){return ''}})()"

// Existing profile data wins over an earlier snapshot, including a just-made
// change. Seed a lost/empty profile before any site scripts read defaults.
function restoreScript(text) {
    const clean=normalize(text)
    if (!clean) return ""
    return "(()=>{" + guard + "try{const opts="+clean+";"+
        "for(const [k,v] of Object.entries(opts))if(localStorage.getItem(k)===null)localStorage.setItem(k,v)"+
        "}catch(e){}})()"
}

function isDark(text) {
    const safe=normalize(text)
    if (!safe) return false
    const opts=JSON.parse(safe)
    if (opts.themeMode==='"light"') return false
    return opts.themeMode==='"dark"' || opts.darkMode==="true"
}
