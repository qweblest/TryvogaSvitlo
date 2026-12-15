.pragma library
.import "Archive.js" as Archive
.import "Regions.js" as Regions
.import "Status.js" as Status

var endpoint = "https://map.ukrainealarm.com/api/data/alertHistory?date="
var first = "2022-02-24"
function iso(d) { return d.toISOString().slice(0,10) }
function shift(day,delta) { return iso(new Date(Date.parse(day+"T12:00:00Z")+delta*86400000)) }
function valid(day, limit) {
    return /^\d{4}-\d\d-\d\d$/.test(day) && day>=first && day<=limit &&
           isFinite(Date.parse(day+"T12:00:00Z")) && shift(day,0)===day
}
// Kyiv civil time for the schedule and archive, independent of the desktop time zone.
function kyiv(ms) {
    const year=new Date(ms).getUTCFullYear()
    function change(month) {
        const end=Date.UTC(year,month,31,1)
        return end-new Date(end).getUTCDay()*86400000
    }
    return new Date(ms+3600000*(ms>=change(2) && ms<change(9) ? 3 : 2))
}
function today(ms) { return iso(kyiv(ms)) }
function elapsed(ms) {
    if (!isFinite(ms) || ms<0) return "—"
    if (ms<60000) return Math.floor(ms/1000)+" с"
    return Archive.duration(0,ms)
}
function find(text, query) {
    function normal(s) {return s.toLowerCase().replace(/[’ʼ']/g,"").trim()}
    return normal(text).includes(normal(query))
}

function liveInfo(snapshot,r,d) {
    if (!snapshot) return {state:"unknown",since:0,level:""}
    const state=Status.lookup(snapshot,r,d).state || "unknown"
    const ob=snapshot.states[r]
    const item=ob && (ob.enabled || !d ? ob : (ob.districts||{})[d])
    if (state!=="active" || !item) return {state:state,since:0,level:""}
    const start=Archive.time(item.enabled_at)
    return {state:state,since:start>0 && start<=snapshot.stamp+20000 ? start : 0,
            level:item.alert_level==="yellow" ? "yellow" : item.alert_level==="red" ? "red" : ""}
}
function describe(info,now) {
    let s=info.level==="yellow" ? "Тривога · жовтий рівень" :
          info.level==="red" ? "Тривога · червоний рівень" : Status.heading(info.state)
    if (info.since && now>=info.since) s+=" · "+elapsed(now-info.since)
    return s
}
function live(snapshot, all, query, alpha, level) {
    const out=[]
    if (!snapshot) return out
    for (const r of Regions.names) {
        for (const d of [""].concat(Regions.districts[r])) {
            if (!find(r+" "+d,query)) continue
            const info=liveInfo(snapshot,r,d)
            if (level && info.level!==level) continue
            // A region-wide alert is listed once in the active list.
            if (!all && (info.state!=="active" || (d && snapshot.states[r].enabled && !query.trim()))) continue
            out.push({region:r,district:d,name:d||r,info:info})
        }
    }
    return out.sort((a,b)=>(!alpha && b.info.since-a.info.since) || a.region.localeCompare(b.region) || a.district.localeCompare(b.district))
}

function spans(raw) {
    if (!Array.isArray(raw)) throw Error("Missing intervals")
    return raw.map(i=>{
        const a=Archive.time(i.startAt), b=Archive.time(i.endAt)
        if (!isFinite(a) || !isFinite(b) || b<a || b-a>90001000 ||
            !(i.startMinute>=0 && i.endMinute<=1440 && i.endMinute>=i.startMinute) ||
            typeof i.ongoing!=="boolean") throw Error("Bad interval")
        return {a:a,b:b,x:i.startMinute,y:i.endMinute,start:i.startAt.slice(11,16),
                end:i.endMinute===1440 && i.endAt.slice(11,16)==="00:00" ? "24:00" : i.endAt.slice(11,16),
                ongoing:i.ongoing}
    })
}
// Union in absolute time. Two neighbouring districts may overlap for hours.
function periods(events) {
    const merged=[]
    for (const s of events.slice().sort((a,b)=>a.a-b.a)) {
        let last=merged[merged.length-1]
        if (!last || s.a>last.b) merged.push(Object.assign({},s))
        else {
            last.ongoing=last.ongoing||s.ongoing
            if (s.b>last.b) {last.b=s.b;last.y=s.y;last.end=s.end}
        }
    }
    return merged
}
function row(r,d,events) {
    const list=periods(events)
    const total=list.reduce((sum,s)=>sum+s.b-s.a,0)
    return {region:r,district:d,name:d||r,spans:list,count:list.length,total:total,
            mean:list.length ? total/list.length : 0}
}
function parse(body,date) {
    const doc=JSON.parse(body)
    if (!doc || doc.schema!==1 || doc.date!==date || doc.timeZone!=="Europe/Kyiv" ||
        !Array.isArray(doc.states) || !doc.states.length || !isFinite(Archive.time(doc.generatedAt)))
        throw Error("Archive schema")
    const rows={}, raw={}
    for (const ob of doc.states) {
        if (!Array.isArray(ob.districts)) throw Error("Invalid district list")
        for (const item of [ob].concat(ob.districts)) {
            if (!item.regionId || raw[item.regionId]) throw Error("Bad ID")
            raw[item.regionId]=spans(item.intervals)
        }
    }
    for (const r of Regions.names) {
        const parent=raw[Archive.id(r)]
        if (!parent) continue
        let all=parent.slice()
        for (const d of Regions.districts[r]) {
            const sub=raw[Archive.id(d)]
            if (!sub) continue
            rows[d]=row(r,d,sub.concat(parent))
            all=all.concat(sub)
        }
        rows[r]=row(r,"",all)
    }
    if (!Object.keys(rows).length) throw Error("No recognised places")
    return {rows:rows,generated:Archive.time(doc.generatedAt)}
}
function metric(row,index) {return index===1 ? row.count : index===2 ? row.mean : row.total}
function value(row,index) {return index===1 ? String(row.count) : elapsed(metric(row,index))}
function recent(data,sub,query) {
    if (!data) return []
    const result=[]
    for (const r of rank(data,sub,query,0)) {
        for (const s of r.spans)
            result.push({name:r.name,region:r.region,district:r.district,spans:[s],total:s.b-s.a,period:s})
    }
    return result.sort((a,b)=>b.period.a-a.period.a || a.name.localeCompare(b.name))
}
function rank(data,sub,query,index) {
    return !data ? [] : Object.values(data.rows)
        .filter(r=>(sub ? !!r.district : !r.district) && find(r.region+" "+r.district,query))
        .sort((a,b)=>metric(b,index)-metric(a,index)||a.name.localeCompare(b.name))
}
var scale=["#26384d","#f9c866","#f68b49","#e74457","#ac254f"]
function heat(row,index) {
    if (!row) return "#596b81"
    const v=metric(row,index)
    const cuts=index===1 ? [2,4,8] : [1800000,7200000,21600000]
    return scale[v===0 ? 0 : v<cuts[0] ? 1 : v<cuts[1] ? 2 : v<cuts[2] ? 3 : 4]
}
