import QtQuick
import QtTest
import "../kde/contents/ui/Watch.js" as Watch
import "../kde/contents/ui/Regions.js" as Regions

TestCase {
    name:"Watch"
    readonly property string region:"Київська область"
    readonly property string city:"м. Київ"
    readonly property string first:"Фастівський район"
    readonly property string second:"Бориспільський район"
    readonly property var keys:[region+"|"+first,region+"|"+second,city+"|"]
    function data(t,a,b,c) {
        const states={}
        const ds={}
        for (const d of Regions.districts[region]) ds[d]={enabled:false}
        ds[first].enabled=a
        ds[second].enabled=b
        states[region]={enabled:false,districts:ds}
        if (typeof c==="boolean") states[city]={enabled:c,districts:{}}
        return {states:states,stamp:t}
    }
    function test_legacy() {
        compare(Watch.decode(""),[])
        compare(Watch.decode(region+"|"+first),[keys[0]])
        compare(Watch.encode([keys[0]]),keys[0])
        compare(Watch.decode(Watch.encode(keys)),keys)
        compare(Watch.decode('["bad",3,"м. Київ|","м. Київ|"]'),[keys[2]])
        compare(Watch.decode("broken|text"),[])
        compare(Watch.decode("[oops"),[])
        compare(Watch.add(keys,region,first),keys)
    }
    function test_wholeRegion() {
        const whole=Watch.add(keys,region,"")
        compare(whole,[keys[2],region+"|"])
        compare(Watch.add(whole,region,first),[keys[2],keys[0]])
        const rows=Watch.scan(whole,data(1,true,false,false),[])
        compare(Watch.summary(rows).state,"partial")
        compare(Watch.message(rows,false).title,"Тривога в області")
        const next=data(2,false,false,false)
        next.states[region].enabled=true
        const all=Watch.scan(keys,next,[])
        compare(Watch.summary(all).active.length,2)
        compare(all[2].state,"clear")
        verify(Watch.message(all,false).sound)
    }
    function test_independentEvents() {
        let rows=Watch.scan(keys,data(1,false,false,false),[])
        compare(Watch.message(rows,false),null)
        rows=Watch.scan(keys,data(2,true,false,false),rows)
        verify(Watch.message(rows,false).sound)
        verify(Watch.message(rows,false).body.includes(first))
        rows=Watch.scan(keys,data(3,true,false,false),rows)
        compare(Watch.message(rows,false),null)
        rows=Watch.scan(keys,data(4,true,true,false),rows)
        verify(Watch.message(rows,false).sound)
        verify(Watch.message(rows,false).body.startsWith(second))
        rows=Watch.scan(keys,data(5,false,true,false),rows)
        const msg=Watch.message(rows,false)
        verify(msg.critical && !msg.sound)
        verify(msg.body.includes(first) && msg.body.includes(second))
        compare(Watch.summary(rows).state,"active")
        rows=Watch.scan(keys,data(6,false,false,false),rows)
        compare(Watch.message(rows,false).title,"Відбій повітряної тривоги")
        compare(Watch.summary(rows).state,"clear")
    }
    function test_simultaneous() {
        const rows=Watch.scan(keys,data(1,true,false,false),[])
        const next=Watch.scan(keys,data(2,false,true,true),rows)
        const msg=Watch.message(next,false)
        verify(msg.sound && msg.critical)
        verify(msg.body.includes(first) && msg.body.includes(city) && msg.body.includes(second))
        compare(Watch.summary(next).active.length,2)
    }
    function test_unknown_and_recovery() {
        let rows=Watch.scan(keys,data(1,false,false,true),[])
        rows=Watch.scan(keys,data(2,false,false),rows)
        compare(Watch.summary(rows).state,"unknown")
        compare(Watch.message(rows,false),null)
        rows=Watch.scan(keys,data(3,true,false),rows)
        compare(Watch.summary(rows).state,"active")
        verify(Watch.message(rows,false).body.includes("Без даних"))
        rows=Watch.scan(keys,data(4,true,false,false),rows)
        compare(rows[2].event,"ended")
        compare(Watch.summary(rows).state,"active")
        compare(Watch.summary(rows).missing.length,0)
    }
}
