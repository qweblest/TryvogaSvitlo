.pragma library
.import "MapOptions.js" as Options

var modes=["map","light","dark","custom"]
var surfaces=["#f5f7fa","#ffffff","#f5eee5","#e2f1ef","#e7ebfd","#30384a","#202d34","#161d29","#111317","#07090e"]
var accents=["#168dd5","#10b8a1","#659c36","#cd812d","#d44d64","#9367db","#729ef9","#58d8cd","#edb85d","#df8bb0"]
function valid(value) {return typeof value==="string" && /^#[0-9a-f]{6}$/i.test(value)}
function luminance(value) {
    function channel(index) {
        const x=parseInt(value.slice(index,index+2),16)/255
        return x<=0.04045 ? x/12.92 : Math.pow((x+0.055)/1.055,2.4)
    }
    return .2126*channel(1)+.7152*channel(3)+.0722*channel(5)
}
function ink(bg) {return luminance(bg)>.179 ? "#000000":"#ffffff"}
function palette(mode,background,accent,mapOptions) {
    const custom=mode==="custom"
    const night=mode==="dark" || (mode==="map" && Options.isDark(mapOptions))
    const bg=custom && valid(background) ? background : night ? "#181d25" : "#f1f3f6"
    const mark=custom && valid(accent) ? accent : night?"#66bbf4":"#168dd5"
    const dark=ink(bg)==="#ffffff"
    const text=custom ? ink(bg) : dark?"#e2eaf1":"#203245"
    return {bg:bg,face:dark?"#29323f":"#ffffff",text:text,button:dark?"#eaf1fb":"#203245",
            edge:dark?"#4a5768":"#cdd4dd",accent:mark,onAccent:ink(mark),dark:dark,
            link:custom?text:dark?"#8fd4ff":"#005aa0"}
}
