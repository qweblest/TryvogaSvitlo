import QtQuick
import QtTest
import "../kde/contents/ui" as App
import "../kde/contents/ui/Atlas.js" as Atlas
import "../kde/contents/ui/Geometry.js" as Geo
import "../kde/contents/ui/Regions.js" as Regions
import "../kde/contents/ui/Status.js" as Status
TestCase {
    name: "Map"
    App.Monitor { id: feed; area: ""; notifications: false }
    function allQuiet() {
        const data={states:{}, stamp: Date.now()}
        for (const name of Regions.names) {
            const districts={}
            for (const sub of Regions.districts[name])
                districts[sub]={enabled:false}
            data.states[name]={enabled:false,districts:districts}
        }
        return data
    }
    function test_boundaries() {
        compare(Geo.outlines.length,27)
        compare(Geo.districts.length,130)
        for (const reg of Regions.names) {
            compare(Geo.outlines.filter(o => o[0]===reg).length,1)
            for (const sub of Regions.districts[reg])
                compare(Geo.districts.filter(o=>o[0]===reg && o[1]===sub).length,1)
        }
        compare(Atlas.hit(-10,600),-1)
        compare(Geo.districts[Atlas.hit(600,210)][0],"м. Київ")
        compare(Geo.districts[Atlas.hit(827,837)][0],"Севастополь")
        compare(Geo.districts[Atlas.hit(870,799)][0],"АР Крим")
        compare(Geo.districts[Atlas.hit(149,254)][1],"Львівський район")
    }
    function test_mapStates() {
        const data=allQuiet()
        let colors=Atlas.states(data)
        compare(colors.filter(c=>c==="clear").length,129)
        compare(colors.filter(c=>c==="unknown").length,1)
        const r=data.states["Вінницька область"]
        r.districts["Вінницький район"].enabled=true
        colors=Atlas.states(data)
        compare(colors.filter(c=>c==="active").length,1)
        r.enabled=true
        compare(Atlas.states(data).filter(c=>c==="active").length,6)
        r.enabled=false
        delete r.districts["Вінницький район"]
        compare(Atlas.states(data).filter(c=>c==="unknown").length,2)
        compare(Atlas.states(null).filter(c=>c==="unknown").length,130)
    }
    function test_regionChange() {
        const data=allQuiet()
        data.states["м. Київ"].enabled=true
        feed.requestedAt=Date.now()
        feed.accept(data)
        compare(feed.condition,"setup")
        feed.area="м. Київ|"
        tryCompare(feed,"condition","active",400)
        feed.area="Київська область|Бориспільський район"
        tryCompare(feed,"condition","clear",400)
        compare(feed.busy,false)
        feed.offline("З’єднання відсутнє")
        compare(feed.snapshot,null)
        compare(feed.condition,"unknown")
        feed.accept(data)
        compare(feed.condition,"clear")
        feed.area=""
        tryCompare(feed,"condition","setup",400)
    }
}
