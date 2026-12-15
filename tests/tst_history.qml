import QtQuick
import QtTest
import "../kde/contents/ui/Archive.js" as History
import "../kde/contents/ui/HistoryIds.js" as Index
import "../kde/contents/ui/Regions.js" as Regions

TestCase {
    name: "History"
    function test_catalogue() {
        const ids=Object.values(Index.ids)
        compare(ids.length,148)
        compare(new Set(ids).size,ids.length)
        compare(Regions.names.filter(r=>History.id(r)).length,26)
        compare(History.id("м. Київ"),"31")
        compare(History.id("Київська область"),"14")
        compare(History.id("Бориспільський район"),"78")
        compare(History.id("Севастополь"),"")
        compare(History.id("Чорнобильська зона відчуження"),"")
    }

    function event(id) {
        return {id:id, regionId:"78", regionName:"Бориспільський район", alertType:"AIR",
                startDate:"2025-10-15T08:01:02.234567Z", endDate:"2025-10-15T09:04:02.234567Z"}
    }
    function test_records() {
        const ongoing=event(2), other=event(3), broken=event(4)
        ongoing.isContinue=true
        ongoing.startDate="2025-10-15T13:00:00+03:00"
        ongoing.endDate="0001-01-01T00:00:00"
        other.alertType="OTHER"
        broken.endDate="2025-10-15T03:00:00Z"
        const text=JSON.stringify([{regionId:"14", alarms:[event(1),other,event(1),broken,ongoing]}])
        const rows=History.parse(text,"14")
        compare(rows.length,2)
        compare(rows[0].ongoing,true)
        compare(rows[0].start,Date.UTC(2025,9,15,10,0))
        compare(rows[1].name,"Бориспільський район")
        compare(rows[1].start,Date.UTC(2025,9,15,8,1,2,234))
        compare(History.duration(rows[1].start,rows[1].end),"1 год 3 хв")
        compare(History.parse(JSON.stringify(text),"14").length,2)
        compare(History.parse(JSON.stringify([event(1)]),"78").length,1)
        compare(History.parse("[]","14").length,0)
    }
    function test_mismatch() {
        for (let raw of ["null","{",JSON.stringify([{regionId:31,alarms:[event(1)]}])]) {
            let threw=false
            try { History.parse(raw,"14") } catch (e) { threw=true }
            verify(threw)
        }
        verify(isNaN(History.time("2025-10-15T08:01:02")))
    }
}
