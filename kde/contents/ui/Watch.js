.pragma library
.import "Regions.js" as Regions
.import "Status.js" as Status

// A single selection keeps the original "region|district" representation.
// Multiple selections use a JSON array of those same keys.
function encode(keys) {
    return keys.length > 1 ? JSON.stringify(keys) : keys[0] || ""
}

function decode(text) {
    if (!text) return []
    let values
    try { values = text.startsWith("[") ? JSON.parse(text) : [text] }
    catch (err) { return [] }
    if (!Array.isArray(values)) return []
    let keys = []
    for (const value of values) {
        if (typeof value !== "string") continue
        const parts = value.split("|")
        if (parts.length <= 2) keys = add(keys, parts[0], parts[1] || "")
    }
    return keys
}

function add(keys, region, district) {
    if (!Regions.names.includes(region) || (district && !Regions.districts[region].includes(district)))
        return keys
    const prefix = region + "|"
    const key = prefix + district
    if (keys.includes(key)) return keys
    // Whole-region and district modes are mutually exclusive within one region.
    return keys.filter(k => district ? k !== prefix : !k.startsWith(prefix)).concat(key)
}

function label(key) {
    const parts = key.split("|")
    return parts[1] ? parts[1] + ", " + parts[0] : parts[0]
}

function names(rows, limit) {
    const first = rows.slice(0, limit).map(r => label(r.key)).join(" · ")
    return first + (rows.length > limit ? "  +" + (rows.length - limit) : "")
}

function scan(keys, snapshot, previous) {
    const prior = {}
    for (const row of previous) prior[row.key] = row
    return keys.map(key => {
        const old = prior[key] || {lastKnown:"", stamp:0, failures:0}
        const parts = key.split("|")
        const item = Status.lookup(snapshot, parts[0], parts[1])
        let error = item.error
        const conflict = !error && Status.alerting(old.lastKnown) && item.state === "clear" && item.stamp <= old.stamp
        if (conflict)
            error = "Суперечливі дані. Перевірте офіційні сповіщення."
        if (error) {
            const n = old.failures + 1
            return {key:key, state:"unknown", conflict:conflict, error:error, failures:n, count:0,
                    stamp:old.stamp, lastKnown:old.lastKnown, event:n===2 ? "unknown" : ""}
        }
        const event = Status.transition(old.lastKnown, item.state)
        return {key:key, state:item.state, count:item.count, stamp:item.stamp, error:"",
                failures:0, lastKnown:item.state, event:event || (old.failures>=2 ? "restored" : "")}
    })
}

function summary(rows) {
    const active = rows.filter(r => Status.alerting(r.state))
    const missing = rows.filter(r => r.state === "unknown")
    const focus = active.length ? active : missing.length ? missing : rows
    const state = active.length ? (active.some(r => r.state === "active") ? "active" : "partial")
                                : missing.length ? "unknown" : rows.length ? "clear" : "setup"
    let heading = Status.heading(state)
    if (rows.length > 1) {
        if (active.length) heading = "Тривога · " + active.length + " з " + rows.length
        else if (!missing.length) heading += " · " + rows.length
        if (missing.length) heading = (active.length ? heading + " · без даних " : "Немає даних · ") +
            missing.length + (active.length ? "" : " з " + rows.length)
    }
    return {state:state, heading:heading, place:names(focus, 2), active:active, missing:missing}
}

// At most one sound and one notification per national update. A local end
// never implies that the remaining places are clear.
function message(rows, enabledNow) {
    const starts = rows.filter(r => enabledNow ? Status.alerting(r.state) : Status.alerting(r.event))
    const ends = enabledNow ? [] : rows.filter(r => r.event === "ended")
    const lost = enabledNow ? [] : rows.filter(r => r.event === "unknown")
    const back = enabledNow ? [] : rows.filter(r => r.event === "restored")
    if (!starts.length && !ends.length && !lost.length && !back.length) return null
    const active = rows.filter(r => Status.alerting(r.state))
    const other = active.filter(r => !starts.includes(r))
    const missing = rows.filter(r => r.state === "unknown")
    const lines = []
    let title
    if (starts.length) {
        title = starts.every(r => r.state === "partial") ? "Тривога в області" : "Повітряна тривога"
        lines.push(names(starts,3) + ". Прямуйте до укриття.")
    } else if (active.length) {
        title = "Повітряна тривога триває"
    } else if (ends.length) {
        title = missing.length ? "Місцевий відбій · є території без даних" : "Відбій повітряної тривоги"
    } else title = lost.length ? "Немає даних про тривогу" : "Дані знову доступні"
    if (ends.length) lines.push((active.length ? "Відбій — " : "") + names(ends,3))
    if (other.length) lines.push("Тривога триває — " + names(other,3))
    if (missing.length) lines.push("Без даних — " + names(missing,2) + ". Перевірте офіційні сповіщення.")
    const quiet = back.filter(r => r.state === "clear")
    if (quiet.length) lines.push("За даними мапи без тривоги — " + names(quiet,2))
    return {title:title, body:lines.join("\n"), critical:active.length>0, sound:starts.length>0}
}
