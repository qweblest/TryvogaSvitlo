import QtQuick
import QtTest
import "../kde/contents/ui/Summary.js" as S

TestCase {
    name:"Reports"
    readonly property string date:"2025-06-16"
    function interval(start,end,x,y) {
        return {startAt:date+"T"+start+":00+03:00",endAt:date+"T"+end+":00+03:00",
            startMinute:x,endMinute:y,ongoing:false}
    }
    function doc() {
        return {date:date,schema:1,timeZone:"Europe/Kyiv",generatedAt:"2025-06-16T21:01:00Z",
            states:[{regionId:"14",intervals:[interval("10:10","10:30",610,630)],districts:[
                {regionId:"78",intervals:[interval("10:00","11:00",600,660)]},
                {regionId:"79",intervals:[interval("10:45","11:30",645,690)]}
            ]}]}
    }
    function test_unionAndRank() {
        const list=S.parse(JSON.stringify(doc()),date)
        const r=list.rows["Київська область"]
        compare(r.total,90*60000)
        compare(r.count,1)
        compare(list.rows["Бориспільський район"].total,3600000)
        compare(list.rows["Броварський район"].count,2)
        compare(S.rank(list,true,"КИЇВ",1)[0].name,"Броварський район")
        compare(S.rank(list,true,"борисп",0).length,1)
        compare(S.value(r,2),"1 год 30 хв")
        compare(S.heat(null,2),"#596b81")
        compare(S.heat(r,0),S.scale[2])
        compare(S.rank(list,false,"",0).length,1)
        const recent=S.recent(list,true,"")
        compare(recent.length,3)
        compare(recent[0].period.start,"10:45")
    }
    function test_boundaryAndDate() {
        const record=interval("23:40","23:59",1420,1440)
        record.endAt="2025-06-17T00:00:00+03:00"
        const s=S.spans([record])[0]
        compare(s.end,"24:00")
        compare(s.b-s.a,1200000)
        verify(S.valid("2024-02-29",date))
        verify(!S.valid("2025-02-29",date))
        verify(!S.valid("2025-06-17",date))
        compare(S.shift("2025-01-01",-1),"2024-12-31")
        compare(S.today(Date.parse("2025-06-16T21:01:00Z")),"2025-06-17")
        compare(S.today(Date.parse("2025-12-16T21:01:00Z")),"2025-12-16")
    }
    function test_live() {
        const feed={stamp:Date.parse("2025-06-16T21:00:00Z"),states:{"Київська область":{
            enabled:true, enabled_at:"2025-06-16T19:00:00Z",alert_level:"yellow",districts:{}}}}
        compare(S.live(feed,false,"",false).length,1)
        compare(S.live(feed,false,"Борисп",true)[0].info.level,"yellow")
        compare(S.live(feed,false,"",false,"red").length,0)
        compare(S.live(feed,false,"",false,"yellow").length,1)
        compare(S.live(null,true,"",true).length,0)
        verify(S.describe(S.liveInfo(feed,"Київська область",""),feed.stamp).includes("2 год"))
    }
    function test_mismatch() {
        const invalid=doc()
        invalid.states[0].intervals[0].endAt="bad"
        for (const body of [invalid,{},Object.assign(doc(),{date:"2025-06-10"})]) {
            let rejected=false
            try {S.parse(JSON.stringify(body),date)}catch(e){rejected=true}
            verify(rejected)
        }
    }
}
