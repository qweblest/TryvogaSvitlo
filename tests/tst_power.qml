import QtQuick
import QtTest
import "../kde/contents/ui/Power.js" as P
import "../kde/contents/ui/Summary.js" as Civil

TestCase {
    name: "Power"
    readonly property double midnight: Date.parse("2026-01-14T22:00:00Z")
    function hours() {
        let day={}
        for (let n=1; n<=24; n++) day[n]="yes"
        return day
    }
    function sample(day,later) {
        const rows={}
        rows[String(midnight/1000)]={"GPV10.1":hours(),"GPV1.1":day,"GPV2.1":hours()}
        if (later) rows[String(midnight/1000+86400)]={"GPV1.1":later}
        const body={regionId:"lviv", lastUpdated:new Date(midnight).toISOString(),
                    lastUpdateStatus:{ok:true},fact:{data:rows}}
        return P.parse(JSON.stringify(body),"lviv",midnight)
    }
    function test_choices() {
        compare(P.ids.length,22)
        compare(P.ids.reduce((n,k)=>n+P.cities(k).length,0),347)
        compare(P.readChoice("lviv|Львів|lviv|1.1").city,"Львів")
        compare(P.readChoice("dnipro|Дніпро|dnipro-cek|1.1").source,"dnipro-cek")
        compare(P.readChoice("kyiv|Київ|kyiv|60.1").group,"60.1")
        for (const invalid of ["", "kyiv|Київ|lviv|1.1", "lviv|Київ|lviv|1.1",
                              "lviv|Львів|lviv|__proto__", "lviv|Львів|dnipro-cek|1.1"])
            compare(P.readChoice(invalid).group,"")
        compare(P.url("../file"),"")
        compare(P.url("constructor"),"")
    }
    function test_slots() {
        const h=hours()
        h[2]="second"; h[3]="no"; h[4]="first"; h[5]="mfirst"; h[6]="msecond"; h[7]="maybe"
        const d=sample(h)
        compare(d.groups.join(","),"1.1,2.1,10.1")
        compare(P.formatRuns(d.days["2026-01-15"]["1.1"]),
                "01:30–03:30   ·   можл. 04:00–04:30   ·   можл. 05:30–07:00")
        compare(P.next(d,"1.1",midnight).value,"01:30")
        compare(P.next(d,"1.1",midnight+90*60000).value,"03:30")
        compare(P.next(d,"1.1",midnight+210*60000).label,"Можливо")
        compare(P.next(d,"1.1",midnight+420*60000).value,"Немає")
    }
    function test_midnight() {
        const h=hours(), later=hours()
        later[1]="no"; later[2]="first"
        const late=midnight+22*3600000
        compare(P.next(sample(h,later),"1.1",late).label,"Завтра")
        compare(P.reminder(sample(h,later),"1.1",late,120).key,"2026-01-16-0")
        h[24]="no"
        compare(P.next(sample(h,later),"1.1",late+3600000).value,"01:30")
        compare(P.next(sample(h),"1.1",late+3600000).value,"24:00")
        compare(P.reminder(sample(h,later),"1.1",late,120),null)
    }
    function test_validity() {
        const h=hours()
        h[6]="other"
        const data=sample(h)
        compare(P.next(data,"1.1",midnight).value,"—")
        compare(P.next(data,"7.1",midnight).value,"—")
        compare(P.next(data,"2.1",midnight+86400000).value,"—")
        verify(!!P.issue(data,midnight+37*3600000))
        data.failed=true
        compare(P.next(data,"2.1",midnight).value,"—")
        let rejected=false
        try { P.parse('{"regionId":"unknown"}',"lviv",midnight) } catch (err) { rejected=true }
        verify(rejected)
    }
    function test_reminders() {
        const h=hours()
        h[10]="second";h[11]="first";h[13]="maybe"
        const data=sample(h)
        const start=midnight+570*60000
        compare(P.leads.length,P.leadLabels.length)
        for (const lead of P.leads.slice(1)) {
            const at=start-lead*60000
            compare(P.reminder(data,"1.1",at-1,lead),null)
            compare(P.reminder(data,"1.1",at,lead).key,"2026-01-15-570")
            compare(P.reminder(data,"1.1",at+119999,lead).key,"2026-01-15-570")
            compare(P.reminder(data,"1.1",at+120000,lead),null)
        }
        compare(P.reminder(data,"1.1",start-3600000,0),null)
        compare(P.reminder(data,"1.1",midnight+11*3600000,60),null)
        data.emergency=true
        compare(P.reminder(data,"1.1",start-3600000,60),null)
    }
    function test_kyivClock() {
        compare(Civil.today(midnight),"2026-01-15")
        compare(P.clock(Date.parse("2026-07-01T21:00:00Z")),0)
        const before=Date.parse("2026-03-29T00:00:00Z")
        const data={days:{"2026-03-29":{"1":[{from:180,to:210},{from:240,to:300}]}},stamp:before}
        compare(P.reminder(data,"1",before,60).key,"2026-03-29-240")
        compare(P.clock(before+3600000),240)
        const repeated=Date.parse("2026-10-24T23:00:00Z")
        const fall={days:{"2026-10-25":{"1":[{from:180,to:210}]}},stamp:repeated}
        compare(P.reminder(fall,"1",repeated,60).key,"2026-10-25-180")
        compare(P.reminder(fall,"1",repeated+3600000,60),null)
    }
}
