.pragma library
.import "Geometry.js" as Geo
.import "Status.js" as Status

var boxes = Geo.districts.map(function(d) {
    let x0=Infinity, y0=Infinity, x1=-Infinity, y1=-Infinity
    for (const ring of d[2]) {
        for (let j=0; j<ring.length; j+=2) {
            x0=Math.min(x0,ring[j]); x1=Math.max(x1,ring[j])
            y0=Math.min(y0,ring[j+1]); y1=Math.max(y1,ring[j+1])
        }
    }
    return [x0,y0,x1,y1]
})

function hit(x,y) {
    for (let i=0; i<boxes.length; ++i) {
        const b=boxes[i]
        if (x<b[0] || y<b[1] || x>b[2] || y>b[3]) continue
        let inside=false
        for (const r of Geo.districts[i][2]) {
            for (let j=0,k=r.length-2; j<r.length; k=j,j+=2) {
                if ((r[j+1]>y) !== (r[k+1]>y) && x<(r[k]-r[j])*(y-r[j+1])/(r[k+1]-r[j+1])+r[j])
                    inside=!inside
            }
        }
        if (inside) return i
    }
    return -1
}

function states(snapshot) {
    return Geo.districts.map(d => Status.lookup(snapshot,d[0],d[1]).state || "unknown")
}

function polygon(c,rings) {
    c.beginPath()
    for (const r of rings) {
        c.moveTo(r[0],r[1])
        for (let j=2; j<r.length; j+=2) c.lineTo(r[j],r[j+1])
        c.closePath()
    }
}

function paint(canvas, colors, focused, keys, byRegion) {
    const c=canvas.getContext("2d")
    c.reset()
    const ratio=canvas.width/Geo.width
    c.scale(ratio, canvas.height/Geo.height)
    c.lineJoin="round"
    c.lineCap="round"
    c.lineWidth=0.8/ratio
    for (let i=0; i<Geo.districts.length; ++i) {
        polygon(c,Geo.districts[i][2])
        c.fillStyle=colors[i]
        c.fill()
        c.strokeStyle="rgba(14,31,49,0.46)"
        c.stroke()
    }
    c.lineWidth=1.05/ratio
    c.strokeStyle="rgba(210,232,248,0.78)"
    for (const r of Geo.outlines) {
        polygon(c,r[1])
        c.stroke()
    }
    for (const key of keys) {
        const parts=key.split("|")
        const region=parts[0], sub=parts[1]
        const item=sub ? Geo.districts.find(d=>d[0]===region && d[1]===sub) : Geo.outlines.find(d=>d[0]===region)
        if (item) {
            polygon(c,sub ? item[2] : item[1])
            c.lineWidth=2.25/ratio
            c.strokeStyle="#ffe28b"
            c.stroke()
        }
    }
    if (focused>=0) {
        const f=Geo.districts[focused]
        polygon(c, byRegion ? Geo.outlines.find(d=>d[0]===f[0])[1] : f[2])
        c.fillStyle="rgba(255,255,255,0.14)"
        c.fill()
        c.lineWidth=2/ratio
        c.strokeStyle="#ffffff"
        c.stroke()
    }
}
