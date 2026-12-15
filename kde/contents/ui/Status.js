.pragma library
.import "Regions.js" as Regions

var url = "https://vadimklimenko.com/map/statuses.json"
var pollMs = 15000
var maxAge = 90000

function fresh(timestamp, now) {
    return isFinite(timestamp) && timestamp > 0 && now - timestamp < maxAge && timestamp <= now + 20000
}

function validRecord(r) {
    return r && typeof r.enabled === "boolean"
}

// Only a complete, fresh, explicitly negative observation may clear an alert.
function parse(body, modified, now, latest) {
    const stamp = Date.parse(modified)
    if (!fresh(stamp, now) || stamp < latest)
        return {error: "Дані застаріли. Перевірте годинник і офіційні сповіщення."}
    const missing = {error: "Неповні дані для регіону. Перевірте офіційні сповіщення."}
    let map
    try { map = JSON.parse(body) } catch (err) { return missing }
    if (!map || map.version !== 10 || !map.states || typeof map.states !== "object"
            || Array.isArray(map.states) || !Regions.names.some(n => validRecord(map.states[n])))
        return missing
    return {stamp:stamp, states:map.states}
}

function read(body, modified, now, region, district, latest) {
    return lookup(parse(body, modified, now, latest), region, district)
}

function lookup(snapshot, region, district) {
    const missing = {error: "Неповні дані для регіону. Перевірте офіційні сповіщення."}
    if (!snapshot) return missing
    if (snapshot.error) return snapshot
    if (Regions.names.indexOf(region) < 0) return missing
    const stamp = snapshot.stamp
    const r = snapshot.states[region]
    if (!validRecord(r)) return missing
    const known = Regions.districts[region]
    if (district === "Чорнобильська зона відчуження" && region === "Київська область") {
        // The map provides no separate status for this zone.
        return r.enabled ? {stamp:stamp, state:"active", count:0} : missing
    }
    if (district && known.indexOf(district) < 0) return missing
    if (r.enabled) return {stamp: stamp, state: "active", count: 0}
    const ds = r.districts
    if (!ds || typeof ds !== "object" || Array.isArray(ds)) return missing
    if (district) {
        if (!validRecord(ds[district])) return missing
        return {stamp: stamp, state: ds[district].enabled ? "active" : "clear", count: 0}
    }
    const keys = Object.keys(ds)
    let count = 0
    let incomplete = known.some(d => !validRecord(ds[d]))
    for (const key of keys) {
        if (!validRecord(ds[key])) incomplete = true
        else if (ds[key].enabled) count++
    }
    if (count > 0)
        return {stamp: stamp, state: "partial", count: count}
    if (incomplete) return missing
    return {stamp: stamp, state: "clear", count: 0}
}

function alerting(state) {
    return state === "active" || state === "partial"
}

function transition(previous, current) {
    if (alerting(current) && (!alerting(previous) || (previous === "partial" && current === "active")))
        return current
    if (current === "clear" && alerting(previous)) return "ended"
    return ""
}

function heading(state) {
    switch (state) {
        case "active": return "Повітряна тривога"
        case "partial": return "Тривога в області"
        case "clear": return "Тривоги немає"
        case "waiting": return "Перевіряємо…"
        case "setup": return "Виберіть регіон"
        default: return "Немає даних"
    }
}

function reusable(snapshot,now) {
    return !!snapshot && fresh(snapshot.stamp,now) && now-snapshot.stamp<45000
}
