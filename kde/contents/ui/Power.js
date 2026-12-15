.pragma library
.import "Summary.js" as Time
.import "PowerPlaces.js" as Places

var ids = Object.keys(Places.zones)
var regions = ids.map(k => Places.zones[k].name)
var base = "https://raw.githubusercontent.com/AlexSoft132/outage-data/main/data/"
var slots = {yes:"00", no:"11", first:"10", second:"01", maybe:"22", mfirst:"20", msecond:"02"}

function cities(id) { return ids.indexOf(id)<0 ? [] : Places.zones[id].cities }
function extra(id, city) { return id==="dnipro" && city==="Дніпро" ? "dnipro-cek" : "" }
function sourceName(id) {
    if (id==="dnipro-cek") return "ЦЕК"
    if (["kyiv","kyiv-region","dnipro","odesa"].indexOf(id)>=0) return "ДТЕК"
    return ""
}
function url(id) {
    return ids.indexOf(id)>=0 || id==="dnipro-cek" ? base+id+".json" : ""
}
function readChoice(value) {
    const p=value.split("|")
    if (p.length!==4 || cities(p[0]).indexOf(p[1])<0 || !p[2] ||
        (p[2]!==p[0] && p[2]!==extra(p[0],p[1])) || !/^\d{1,3}(\.\d{1,3}){0,2}$/.test(p[3]))
        return {zone:"",city:"",source:"",group:""}
    return {zone:p[0],city:p[1],source:p[2],group:p[3]}
}
function groupLabel(source, group) {
    const name=sourceName(source)
    return (name ? name+"  ·  " : "")+group
}
function sortGroup(a,b) {
    const left=a.split("."), right=b.split(".")
    for (let i=0; i<Math.max(left.length,right.length); i++) {
        const d=Number(left[i]||0)-Number(right[i]||0)
        if (d) return d
    }
    return left.length-right.length
}
function clock(ms) {
    const d=Time.kyiv(ms)
    return d.getUTCHours()*60+d.getUTCMinutes()
}
function pad(v) { return (v<10?"0":"")+v }
function hhmm(v) { return pad(Math.floor(v/60))+":"+pad(v%60) }
function shortDate(day) { return day.slice(8)+"."+day.slice(5,7) }
function intervals(hours) {
    let bits=""
    for (let i=1;i<=24;i++) {
        const status=hours[i]
        if (typeof status!=="string" || !Object.prototype.hasOwnProperty.call(slots,status))
            throw Error("unknown half-hour status")
        bits+=slots[status]
    }
    const runs=[]
    for (let i=0;i<48;) {
        let end=i+1
        while (end<48 && bits[end]===bits[i]) end++
        if (bits[i]!=="0") runs.push({from:i*30,to:end*30,possible:bits[i]==="2"})
        i=end
    }
    return runs
}
function formatRuns(runs) {
    return runs.length ? runs.map(r=>(r.possible ? "можл. " : "")+hhmm(r.from)+"–"+hhmm(r.to)).join("   ·   ") :
        "За графіком відключень немає"
}
function parse(text,id,now) {
    if (!url(id) || !text || text.length>524288) throw Error("bad response")
    const src=JSON.parse(text)
    const stamp=Date.parse(src.lastUpdated)
    if (src.regionId!==id || !isFinite(stamp) || stamp>now+300000 ||
        !src.lastUpdateStatus || typeof src.lastUpdateStatus.ok!=="boolean") throw Error("wrong source")
    const names={}, days={}
    const data=src.fact.data
    if (!data || Object.keys(data).length>8) throw Error("bad days")
    for (const key of Object.keys(data)) {
        // Some suppliers use UTC midnight, the rest local midnight in Kyiv.
        if (!/^\d{10}$/.test(key)) throw Error("bad timestamp")
        const ms=Number(key)*1000
        const day=Time.today(ms)
        if ((ms%86400000!==0 && clock(ms)!==0) || days[day]) throw Error("ambiguous day")
        const groups=data[key], daily={}
        if (Object.keys(groups).length>200) throw Error("too many groups")
        for (const name of Object.keys(groups)) {
            if (!/^GPV\d{1,3}(\.\d{1,3}){0,2}$/.test(name)) continue
            const g=name.slice(3)
            names[g]=true
            try { daily[g]=intervals(groups[name]) } catch(e) { daily[g]=null }
        }
        days[day]=daily
    }
    if (!Object.keys(names).length) throw Error("no groups")
    const note=(src.attention && src.attention.text) || (src.emergency && src.emergency.text) || ""
    return {id:id, groups:Object.keys(names).sort(sortGroup),days:days, stamp:stamp,
            failed:!src.lastUpdateStatus.ok, emergency:src.emergency===true || !!(src.emergency && src.emergency.active),
            note:typeof note==="string" ? note.replace(/\s+/g," ").trim().slice(0,480) : ""}
}
function issue(data,now) {
    if (!data) return "Графік недоступний"
    if (data.failed) return "Джерело повідомило про помилку оновлення"
    if (now-data.stamp>36*3600000 || data.stamp>now+300000) return "Дані застаріли"
    if (data.emergency) return "Екстрені відключення. Плановий графік може не діяти"
    return ""
}
function status(label, value, description) {
    return {label:label,value:value,description:description}
}
function next(data,group,now,problem) {
    const err=problem || issue(data,now)
    if (err) return status("Графік","—",err)
    const today=Time.today(now), tomorrow=Time.shift(today,1)
    const day=data.days[today], later=data.days[tomorrow]
    if (!day || !day[group]) return status("Графік","—",day ? "Для цієї групи на сьогодні немає даних" :
                                           "Графіка на сьогодні немає")
    const minute=clock(now)
    const nextDay=later && later[group]
    const all=day[group].map(r=>({from:r.from,to:r.to,possible:r.possible}))
    for (const r of nextDay || []) {
        const last=all[all.length-1]
        if (last && last.possible===r.possible && last.to===1440 && r.from===0)
            last.to=1440+r.to
        else all.push({from:1440+r.from,to:1440+r.to,possible:r.possible})
    }
    const span=all.find(r=>!r.possible && r.to>minute)
    const maybe=all.find(r=>r.possible && r.to>minute)
    const r=span || maybe
    if (!r) return status("За планом","Немає",nextDay ?
        "До кінця завтрашнього дня відключень не заплановано" :
        "До кінця дня відключень не заплановано. На завтра даних немає")
    const running=r.from<=minute
    const point=running?r.to:r.from
    const tomorrowPoint=point>=1440
    const value=hhmm(point%1440)
    const when=(tomorrowPoint?"завтра ":"")+value
    if (running && r.to===1440 && !nextDay)
        return status(r.possible?"Можл. до":"За планом","24:00","Інтервал до кінця доби. Продовження на завтра невідоме")
    if (running) {
        const label=(r.possible?"Можл. до":"Вимк. до")+(tomorrowPoint?" завтра":"")
        const future=all.find(x=>!x.possible && x.from>=r.to)
        const suffix=future ? "   ·   Наступне "+(future.from>=1440?"завтра ":"")+"о "+hhmm(future.from%1440) : ""
        return status(label,value,(r.possible?"Можливе відключення до ":"За планом відключення до ")+when+suffix)
    }
    const label=r.possible ? (tomorrowPoint?"Можл. завтра":"Можливо") : (tomorrowPoint?"Завтра":"Вимкнення")
    return status(label,value,(r.possible?"Можливе відключення ":"Наступне відключення ")+when+"–"+hhmm(r.to>1440?r.to-1440:r.to))
}

var leads=[0,5,10,15,30,45,60,90,120,180]
var leadLabels=["Вимкнено","За 5 хвилин","За 10 хвилин","За 15 хвилин","За 30 хвилин",
                "За 45 хвилин","За годину","За півтори години","За 2 години","За 3 години"]

// Check elapsed time, including the Kyiv daylight-saving transition. Never
// invent an occurrence in the spring gap or fire twice in the repeated hour.
function reminder(data,group,now,lead) {
    if (leads.indexOf(lead)<=0 || issue(data,now)) return null
    const today=Time.today(now)
    const current=data.days[today] && data.days[today][group]
    if (!current) return null
    for (const day of [today,Time.shift(today,1)]) {
        const spans=data.days[day] && data.days[day][group]
        if (!spans) continue
        for (const r of spans) {
            if (r.possible || (day!==today && r.from===0 && current.some(s=>!s.possible && s.to===1440))) continue
            const local=Date.parse(day+"T00:00:00Z")+60000*r.from
            let at=local-10800000
            if (Time.kyiv(at).getTime()!==local) at=local-7200000
            if (Time.kyiv(at).getTime()!==local) continue
            const elapsed=now-(at-lead*60000)
            if (at>now && elapsed>=0 && elapsed<120000)
                return {key:day+"-"+r.from,message:(day===today?"сьогодні":"завтра")+" о "+hhmm(r.from)}
        }
    }
    return null
}
