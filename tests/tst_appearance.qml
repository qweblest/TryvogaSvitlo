import QtQuick
import QtTest
import "../kde/contents/ui/Colors.js" as Colors
import "../kde/contents/ui/MapOptions.js" as Options

TestCase {
    name: "Appearance"
    function test_selectiveBackup() {
        const prefs={darkMode:"true",themeMode:'"dark"',autoSwitchDarkMode:"false",
                     showNeighbourRegions:"true",autoWatchMode:"false",preset:'"st"'}
        const raw=Object.assign({},prefs,{position:"private",alerts:"private",userId:"private",
                            themeBackgroundColor:"<script>",font:"window.open()",useZoom:1})
        compare(JSON.parse(Options.normalize(JSON.stringify(raw))),prefs)
        const js=Options.restoreScript(JSON.stringify(raw))
        verify(!js.includes("private") && !js.includes("<script>") && !js.includes("window.open"))
        verify(js.includes("https://alerts.in.ua"))
    }
    function test_invalid() {
        for(const value of ["",null,"false","[]","{",Array(8200).join("a"),'{"darkMode":true}'])
            compare(Options.restoreScript(value),"")
        for(const v of ["red","",null,"#000","ff0055","#faceb00k","#eeeeeeff"])
            verify(!Colors.valid(v))
    }
    function test_customOverridesMap() {
        const night=JSON.stringify({themeMode:'"dark"',darkMode:"true"})
        const day=JSON.stringify({themeMode:'"light"',darkMode:"true"})
        verify(Colors.palette("map","","",night).dark)
        verify(!Colors.palette("map","","",day).dark)
        verify(!Colors.palette("light","","",night).dark)
        verify(Colors.palette("dark","","",day).dark)
        const custom=Colors.palette("custom","#112233","#fedcba",day)
        compare(custom,Colors.palette("custom","#112233","#fedcba",night))
        compare(custom.bg,"#112233")
        compare(custom.accent,"#fedcba")
        compare(custom.text,"#ffffff")
        compare(custom.onAccent,"#000000")
    }
    function test_contrast() {
        for (const bg of Colors.surfaces.concat(Colors.accents)) {
            verify(Colors.valid(bg))
            const a=Colors.luminance(bg)+0.05
            const b=Colors.luminance(Colors.ink(bg))+0.05
            verify(Math.max(a,b)/Math.min(a,b)>=4.5)
        }
    }
}
