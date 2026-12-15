import QtQuick
import QtTest
import "../kde/contents/ui" as App
import "../kde/contents/ui/Status.js" as Status
import "../kde/contents/ui/Regions.js" as Regions

TestCase {
    name: "AirWatch"
    readonly property string region: "Київська область"
    readonly property string district: "Фастівський район"
    readonly property string city: "м. Київ"
    readonly property double stamp: Date.parse("Sun, 13 Dec 2026 12:10:00 GMT")
    readonly property string date: new Date(stamp).toUTCString()
    App.Monitor { id: m; area: ""; notifications: false }

    function sample(place) {
        let records = {}
        let districts = {}
        for (const name of Regions.districts[place]) districts[name] = {enabled:false}
        records[place] = {enabled:false,districts:districts}
        return {version:10, states:records}
    }
    function parse(data, d, place) {
        return Status.read(JSON.stringify(data), date, stamp, place || region, d || "", 0)
    }
    function test_catalog() {
        compare(Regions.names.length, 27)
        let n=0
        for (const name of Regions.names) {
            let data=sample(name)
            compare(parse(data,"",name).state,"clear")
            for (const key of Regions.districts[name]) {
                n++
                data.states[name].districts[key].enabled=true
                compare(parse(data,key,name).state,"active")
                compare(parse(data,"",name).state,"partial")
                data.states[name].districts[key].enabled=false
                compare(parse(data,key,name).state,"clear")
            }
        }
        compare(n,126)
    }
    function test_cityAndRegion() {
        let data = sample(region)
        data.states[region].enabled=true
        verify(!!parse(data,"",city).error)
        compare(parse(sample(city),"",city).state,"clear")
        compare(parse(data,district).state,"active")
        data.states[region].enabled=false
        data.states[region].districts["Бориспільський район"].enabled=true
        compare(parse(data,district).state,"clear")
        compare(parse(data).count,1)
        compare(parse(data).state,"partial")
        data.states[region].districts[district].enabled=true
        compare(parse(data).count,2)
        compare(parse(data,district).state,"active")
    }
    function test_badFeed() {
        let data=sample(region)
        for (const bad of [null, 0, 1, "false", {}, []]) {
            data.states[region].districts[district].enabled=bad
            verify(!!parse(data).error)
            verify(!!parse(data,district).error)
        }
        delete data.states[region].districts[district]
        verify(!!parse(data).error)
        verify(!!parse(data,district).error)
        verify(!!parse(sample(region),"інший район").error)
        data.states[region].districts={}
        verify(!!parse(data).error)
        data.states[region].districts=null
        verify(!!parse(data).error)
        delete data.states[region].enabled
        verify(!!parse(data).error)
        verify(!!parse(null).error)
        verify(!!parse({version:10}).error)
        let changed=sample(region)
        changed.version=11
        verify(!!parse(changed).error)
        verify(!!Status.read("bad json",date,stamp,region,district,0).error)
    }
    function test_freshness() {
        const raw=JSON.stringify(sample(region))
        verify(!!Status.read(raw,"",stamp,region,district,0).error)
        verify(!!Status.read(raw,date,stamp+90001,region,district,0).error)
        verify(!!Status.read(raw,date,stamp-60000,region,district,0).error)
        verify(!!Status.read(raw,date,stamp,region,district,stamp+1).error)
        compare(Status.read(raw,date,stamp+1000,region,district,stamp).state,"clear")
    }
    function test_transitions() {
        compare(Status.transition("","clear"),"")
        compare(Status.transition("","active"),"active")
        compare(Status.transition("active","active"),"")
        compare(Status.transition("clear","active"),"active")
        compare(Status.transition("clear","partial"),"partial")
        compare(Status.transition("partial","active"),"active")
        compare(Status.transition("active","partial"),"")
        compare(Status.transition("partial","clear"),"ended")
        compare(Status.transition("active","clear"),"ended")
        compare(Status.transition("active","unknown"),"")
        compare(Status.transition("clear","clear"),"")
    }
    function snapshot(enabled,t) {
        const data=sample(city)
        data.stamp=t
        data.states[city].enabled=enabled
        return data
    }
    function startCity() {
        const now=Date.now()
        m.requestedAt=now
        m.accept(snapshot(true,now))
        m.area=city+"|"
        tryCompare(m,"condition","active",500)
        return now
    }
    function cleanup() {
        m.area=""
        m.restart()
    }
    function test_retry() {
        const now=startCity()
        m.transientFailure("timeout")
        verify(m.retrying && m.snapshot!==null)
        compare(m.condition,"active")
        compare(m.lastStamp,now)
        verify(m.displayedHeading.includes("Останні дані"))
        m.accept(snapshot(true,now))
        verify(!m.retrying && m.snapshot!==null)
        m.transientFailure("first")
        m.transientFailure("second")
        compare(m.snapshot,null)
        verify(!m.retrying)
        compare(m.readings[0].lastKnown,"active")
        verify(!Status.reusable({stamp:now-45000},now))
        verify(Status.reusable({stamp:now-44999},now))
    }
    function test_disconnect() {
        const now=startCity()
        m.offline("offline")
        compare(m.condition,"unknown")
        compare(m.readings[0].lastKnown,"active")
        m.accept(snapshot(false,now))
        compare(m.snapshot,null)
        compare(m.condition,"unknown")
        compare(m.readings[0].lastKnown,"active")
        m.accept(snapshot(false,now+10000))
        compare(m.condition,"clear")
        compare(m.failures,0)
        m.area=""
        tryCompare(m,"condition","setup",400)
        compare(m.readings.length,0)
    }
    function test_list_edits_retain_alerts() {
        const now=startCity()
        m.area=JSON.stringify([city+"|",region+"|"+district])
        tryCompare(m,"multiple",true,400)
        tryVerify(()=>m.readings.length===2,500)
        compare(m.condition,"active")
        compare(m.readings[0].event,"")
        compare(m.summary.missing.length,1)
        m.accept(snapshot(false,now))
        compare(m.snapshot,null)
        compare(m.condition,"unknown")
        compare(m.readings[0].lastKnown,"active")
        m.accept(snapshot(false,now+1000))
        compare(m.condition,"unknown")
        compare(m.readings[0].event,"ended")
        compare(m.readings[1].state,"unknown")
        compare(m.busy,false)
    }
}
