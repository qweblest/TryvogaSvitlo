.pragma library
.import "HistoryIds.js" as Index

var base = "https://map.ukrainealarm.com/api/data/lastAlerts/"
function id(name) { return Index.ids[name] || "" }

function time(value) {
    if (typeof value !== "string" || !/(Z|[+-]\d\d:\d\d)$/.test(value)) return NaN
    return Date.parse(value.replace(/(\.\d{3})\d+/, "$1"))
}

function duration(from, until) {
    let m = Math.max(1, Math.floor((until-from)/60000))
    const days = Math.floor(m/1440)
    const hours = Math.floor((m%1440)/60)
    return [days ? days+" д" : "", hours ? hours+" год" : "", m%60 ? (m%60)+" хв" : ""].filter(Boolean).join(" ")
}

function parse(body, key) {
    let data = JSON.parse(body)
    if (typeof data === "string") data=JSON.parse(data)
    if (!Array.isArray(data)) throw Error("Invalid archive")
    const group=data.find(g => g && String(g.regionId)===key && Array.isArray(g.alarms))
    if (!group && data.length && !data.some(g=>g && g.startDate && String(g.regionId)===key))
        throw Error("Mismatched archive")
    const events = group ? group.alarms : data.filter(g=>g && String(g.regionId)===key)
    const seen = new Set()
    const result = []
    for (const e of events) {
        if (!e || e.alertType !== "AIR") continue
        const start=time(e.startDate)
        const ongoing=e.isContinue === true || e.isContinue === "true"
        const end=ongoing ? 0 : time(e.endDate)
        if (!isFinite(start) || (!ongoing && (!isFinite(end) || end<start))) continue
        const signature=String(e.id || [start,end,e.regionId].join("/"))
        if (seen.has(signature)) continue
        seen.add(signature)
        result.push({start:start, end:end, ongoing:ongoing,
                     name:typeof e.regionName==="string" ? e.regionName.slice(0,100) : ""})
    }
    return result.sort((a,b)=>b.start-a.start)
}
