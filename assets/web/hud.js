// The display over the game: race, free drive, minimap, player list and results. The server calls these functions.
var $ = function(i) { return document.getElementById(i) }, n0 = 0, t0 = 0, timer = 0, hide = 0, tw = 0,
    dh = 0;

function el(t, x, c) {
    var e = document.createElement(t);
    if (x !== undefined) e.textContent = x;
    if (c) e.className = c;
    return e
}

function on() {
    var a = [].slice.call(arguments);
    ["lobby", "pos", "order", "speed", "res", "me", "keys", "turbo", "map",
        "leave"].forEach(function(i) { $(i).classList.toggle("off", a.indexOf(i) < 0) })
}

function fmt(ms, d) {
    ms = Math.max(0, ms);
    var m = Math.floor(ms / 60000), s = ms / 1000 % 60;
    return m + ":" + (s < 10 ? "0" : "") + (Math.floor(s * Math.pow(10, d)) / Math.pow(10, d)).toFixed(d)
}

function cash(n) { return "$" + String(n).replace(/\B(?=(\d{3})+$)/g, ",") }

function mid(t, small, ms, sub) {
    clearTimeout(hide);
    $("mid").textContent = t;
    $("mid").className = "a" + (small ? " small" : "");
    $("sub").textContent = sub || "";
    if (ms) hide = setTimeout(function() { $("mid").textContent = $("sub").textContent = "" }, ms)
}

function room(no) { $("kl").classList.toggle("off", !no) }
function stop() { clearInterval(timer); timer = 0 }

function clock() {
    t0 = Date.now();
    stop();
    timer = setInterval(function() { $("t").textContent = fmt(Date.now() - t0, 1) }, 100)
}

function lobby(t) {
    stop();
    mid("");
    drift(0, 1);
    if (t) { $("lobby").textContent = t; on("lobby") } else on("me", "keys", "map")
}

function board(solo) {
    stop();
    $("place").classList.toggle("off", solo);
    $("laps").classList.toggle("off", solo);
    $("t").textContent = "0:00.0";
    $("b").textContent = "-";
    $("order").textContent = "";
    speed(0);
    drift(0, 1)
}

function race(n, title, sub) {
    n0 = n;
    board(false);
    $("lt").textContent = "Leave race";
    on("pos", "order", "speed", "map", "leave");
    setLap(1);
    mid(title, 1, 0, sub)
}

function solo() {
    board(true);
    $("lt").textContent = "Leave free drive";
    on("pos", "speed", "me", "map", "leave");
    mid("Free drive", 1, 3500, "Drift for cash. Every lap counts for the rankings. Press M to go back.")
}

function soloLap() { clock() }
function count(t) { mid(t) }
function go() { clock(); mid("GO!", 0, 1200) }

function setLap(n) {
    $("l").textContent = n + "/" + n0;
    if (n === n0 && n > 1) mid("Final lap", 1, 2500)
}

function lap(ms, best) {
    $("b").textContent = fmt(best, 3);
    mid("Lap " + fmt(ms, 3), 1, 2500)
}

function finish(ms) {
    stop();
    $("t").textContent = fmt(ms, 3);
    mid("Finished", 1, 4000)
}

function banner(t) { mid(t, 1, 3500) }
function levelUp(l) { mid("Level " + l, 1, 3500, "Level up bonus paid") }

function speed(v) {
    $("s").textContent = v;
    $("arc").setAttribute("stroke-dasharray", Math.min(100, v / 2.6) + " 200")
}

function drive(p, n, s, names) {
    $("p").textContent = p;
    $("n").textContent = "/" + n;
    speed(s);
    var o = $("order");
    o.textContent = "";
    names.forEach(function(x, i) {
        var d = el("div", undefined, i === p - 1 ? "me" : "");
        d.appendChild(el("span", i + 1));
        d.appendChild(el("span", x[0]));
        d.appendChild(el("span", x[1], "x"));
        o.appendChild(d)
    })
}

function drift(c, m) {
    clearTimeout(dh);
    var d = $("drift");
    d.textContent = "";
    if (!c) return;
    d.appendChild(el("b", c));
    d.appendChild(el("span", "x" + m))
}

function note(t, c) {
    clearTimeout(dh);
    var d = $("drift"), b = el("b", t);
    d.textContent = "";
    b.style.color = c;
    d.appendChild(b);
    dh = setTimeout(function() { d.textContent = "" }, 1500)
}

function banked(p) { note("+" + p, "#4cd97b") }
function lost() { note("Drift lost", "#ff5a4d") }

function turbo(ms) {
    clearInterval(tw);
    if (ms < 0) return $("turbo").classList.add("off");
    $("turbo").classList.remove("off");
    var a = Date.now();
    tw = setInterval(function() {
        var q = Math.min(1, (Date.now() - a) / ms);
        $("tb").style.width = q * 100 + "%";
        $("tt").textContent = q < 1 ? "Turbo is charging" : "Turbo ready (N)";
        if (q >= 1) clearInterval(tw)
    }, 100)
}

function profile(l, ti, xp, m, tasks) {
    $("lv").textContent = l;
    $("ti").textContent = ti;
    $("xp").style.width = xp + "%";
    $("money").textContent = cash(m);
    var b = $("tasks");
    b.textContent = "";
    tasks.forEach(function(q) {
        var ok = q[1] >= q[2], p = el("p", undefined, ok ? "ok" : "");
        p.appendChild(el("span", q[0]));
        p.appendChild(el("span", ok ? "Done" : q[1] + "/" + q[2], "num"));
        b.appendChild(p)
    })
}

function results(r, title, me) {
    stop();
    mid("");
    drift(0, 1);
    $("rt").textContent = title;
    var b = $("rows");
    b.textContent = "";
    r.forEach(function(q, i) {
        var tr = el("tr", undefined, q[0] === me ? "me" : "");
        [i + 1].concat(q).forEach(function(v) { tr.appendChild(el("td", v)) });
        b.appendChild(tr)
    });
    on("res")
}

// ---- map: metres from the middle, x east, y north. The minimap turns with you, the big one keeps north up.
var TR = [
    [-20, -120], [-14, -120], [-8, -120], [-2, -120], [4, -120], [10, -120], [16, -120], [22, -120], [28, -120],
    [34, -120], [40, -120], [46, -120], [52, -120], [58, -120], [64, -120], [70, -120], [76, -120], [82, -120],
    [88, -120], [94, -120], [100, -120], [106, -120], [112, -120], [118, -120], [124, -120], [130, -120], [136, -120],
    [142, -120], [148, -119], [154, -117], [159, -114], [163, -110], [167, -105], [170, -100], [172, -94], [173, -88],
    [173, -82], [174, -76], [174, -70], [175, -64], [175, -58], [175, -52], [174, -47], [171, -41], [167, -37],
    [162, -33], [156, -31], [150, -30], [144, -30], [138, -31], [132, -31], [126, -32], [121, -32], [115, -32],
    [109, -30], [104, -27], [99, -23], [96, -18], [94, -12], [94, -6], [94, 0], [94, 6], [93, 12],
    [93, 18], [93, 24], [94, 30], [97, 35], [101, 40], [106, 43], [111, 46], [117, 47], [123, 47],
    [129, 47], [135, 47], [141, 47], [147, 47], [153, 47], [159, 48], [165, 49], [170, 51], [175, 55],
    [179, 60], [181, 65], [183, 71], [183, 77], [182, 83], [182, 89], [182, 95], [181, 101], [181, 107],
    [179, 113], [176, 118], [172, 122], [167, 126], [162, 129], [156, 130], [150, 131], [144, 131], [138, 131],
    [132, 131], [126, 131], [120, 131], [114, 131], [108, 131], [102, 131], [96, 131], [90, 132], [84, 132],
    [78, 131], [72, 131], [66, 129], [61, 127], [55, 125], [50, 122], [45, 118], [41, 114], [36, 110],
    [31, 107], [25, 105], [19, 103], [13, 103], [7, 103], [1, 103], [-4, 102], [-10, 99], [-14, 95],
    [-18, 90], [-20, 85], [-21, 79], [-21, 73], [-21, 67], [-21, 61], [-21, 55], [-21, 49], [-21, 43],
    [-23, 37], [-26, 32], [-30, 27], [-34, 24], [-40, 22], [-46, 21], [-52, 20], [-58, 20], [-64, 20],
    [-70, 19], [-76, 20], [-81, 22], [-86, 25], [-90, 30], [-93, 35], [-95, 41], [-95, 47], [-95, 53],
    [-96, 59], [-96, 65], [-96, 71], [-96, 77], [-97, 83], [-97, 89], [-98, 95], [-101, 100], [-105, 105],
    [-109, 109], [-115, 111], [-120, 113], [-126, 113], [-132, 113], [-138, 113], [-144, 112], [-150, 110], [-155, 107],
    [-160, 103], [-164, 99], [-166, 93], [-169, 88], [-170, 82], [-169, 76], [-168, 70], [-166, 64], [-164, 59],
    [-161, 53], [-159, 48], [-158, 42], [-157, 36], [-156, 30], [-156, 24], [-156, 18], [-157, 12], [-158, 6],
    [-160, 1], [-162, -5], [-165, -10], [-168, -16], [-171, -21], [-174, -26], [-177, -31], [-180, -36], [-183, -42],
    [-185, -47], [-187, -53], [-188, -59], [-188, -65], [-189, -71], [-189, -77], [-188, -83], [-188, -89], [-187, -95],
    [-185, -100], [-182, -105], [-178, -110], [-173, -114], [-168, -117], [-163, -119], [-157, -120], [-151, -120], [-145, -120],
    [-139, -120], [-133, -120], [-127, -120], [-121, -120], [-115, -120], [-109, -120], [-103, -120], [-97, -120], [-91, -120],
    [-85, -120], [-79, -120], [-73, -120], [-67, -120], [-61, -120], [-55, -120], [-49, -120], [-43, -120], [-37, -120],
    [-31, -120], [-25, -120],
];
var PAD = [-52, -106, 42, -58], me0 = -1, at = null, to = null, gate = [], dots = {},
    frame = 0, seen = 0;

function cover(c) { document.body.classList.toggle("cov", c); if (c) tab(false) }
var TM = 3;
function me(i) { me0 = i }

function map(x, y, h, g, o) {
    to = [x, y, h];
    if (!at || Math.abs(at[0] - x) + Math.abs(at[1] - y) > 60) at = to.slice();
    gate = g;
    var n = {};
    o.forEach(function(q) {
        var d = dots[q[0]];
        if (!d || Math.abs(d.x - q[1]) + Math.abs(d.y - q[2]) > 60) d = { x: q[1], y: q[2] };
        d.tx = q[1];
        d.ty = q[2];
        d.k = q[3];
        n[q[0]] = d
    });
    dots = n;
    if (!frame) { seen = Date.now(); frame = setInterval(step, 33) }
}

function step() {
    var n = Date.now(), k = 1 - Math.exp(-(n - seen) / 110), move = 0;
    seen = n;
    at[0] += (to[0] - at[0]) * k;
    at[1] += (to[1] - at[1]) * k;
    var t = ((to[2] - at[2]) % 360 + 540) % 360 - 180;
    at[2] += t * k;
    move = Math.abs(to[0] - at[0]) + Math.abs(to[1] - at[1]) + Math.abs(t);
    for (var i in dots) {
        var d = dots[i];
        d.x += (d.tx - d.x) * k;
        d.y += (d.ty - d.y) * k;
        move = Math.max(move, Math.abs(d.tx - d.x) + Math.abs(d.ty - d.y))
    }
    draw();
    if (move < .2) { clearInterval(frame); frame = 0 }
}

function draw() {
    if (!at || document.body.className === "cov") return;
    if (!$("map").classList.contains("off")) paint($("mini"), at[0], at[1], at[2] * Math.PI / 180, 85, .62);
    if (!$("tab").classList.contains("off")) paint($("big"), 0, -3, 0, 0, .5)
}

function paint(c, cx, cy, rot, radius, drop) {
    var W = c.clientWidth, H = c.clientHeight;
    if (!W) return;
    if (c.width !== W || c.height !== H) { c.width = W; c.height = H }
    var g = c.getContext("2d"), s = radius ? W / 2 / radius : Math.min(W / 420, H / 308), u = W / (radius
        ? 170 : 420) * (radius ? 1 : 1.5), ox = W / 2, oy = H * drop;
    g.setTransform(1, 0, 0, 1, 0, 0);
    g.clearRect(0, 0, W, H);
    if (radius) { g.fillStyle = "#121316cc"; g.fillRect(0, 0, W, H) }
    g.translate(ox, oy);
    g.rotate(rot);
    g.scale(s, -s);
    g.translate(-cx, -cy);
    g.fillStyle = "#4cd97b55";
    g.fillRect(PAD[0], PAD[1], PAD[2] - PAD[0], PAD[3] - PAD[1]);
    g.beginPath();
    TR.forEach(function(p, i) { i ? g.lineTo(p[0], p[1]) : g.moveTo(p[0], p[1]) });
    g.closePath();
    g.lineJoin = "round";
    g.strokeStyle = "#0b0c0e";
    g.lineWidth = 24;
    g.stroke();
    g.strokeStyle = "#8d92a0";
    g.lineWidth = 17;
    g.stroke();
    g.fillStyle = "#fff";
    g.fillRect(-22, -129, 4, 18);
    function px(x, y) {
        var a = x - cx, b = -(y - cy), q = Math.cos(rot), r = Math.sin(rot), X = (a * q - b * r) * s,
            Y = (a * r + b * q) * s;
        if (radius) {
            var ax = X + ox - W / 2, ay = Y + oy - H / 2, l = Math.hypot(ax, ay), m = W / 2 - 5 * u;
            if (l > m) { ax *= m / l; ay *= m / l }
            return [ax + W / 2, ay + H / 2]
        }
        return [X + ox, Y + oy]
    }
    g.setTransform(1, 0, 0, 1, 0, 0);
    function dot(x, y, r, f) {
        var p = px(x, y);
        g.beginPath();
        g.arc(p[0], p[1], r * u, 0, 7);
        g.fillStyle = f;
        g.fill();
        g.lineWidth = 1.4 * u;
        g.strokeStyle = "#121316";
        g.stroke()
    }
    if (gate.length) {
        var p = px(gate[0], gate[1]);
        g.beginPath();
        g.arc(p[0], p[1], 5 * u, 0, 7);
        g.lineWidth = 2.4 * u;
        g.strokeStyle = "#ffd21f";
        g.stroke()
    }
    for (var i in dots) dot(dots[i].x, dots[i].y, 3.6, dots[i].k === 2 ? "#ff5a4d" : "#fff");
    var q = px(at[0], at[1]);
    g.translate(q[0], q[1]);
    g.rotate(rot - at[2] * Math.PI / 180);
    g.beginPath();
    g.moveTo(0, -7 * u);
    g.lineTo(5 * u, 6 * u);
    g.lineTo(0, 3 * u);
    g.lineTo(-5 * u, 6 * u);
    g.closePath();
    g.fillStyle = "#ffd21f";
    g.strokeStyle = "#121316";
    g.lineWidth = 1.4 * u;
    g.fill();
    g.stroke()
}

function tab(o) { $("tab").classList.toggle("off", !o); if (o) draw() }

function players(l) {
    var b = $("plist");
    b.textContent = "";
    var MAX = 20, more = l.length - MAX;
    b.parentNode.style.fontSize = l.length > 14 ? ".9em" : "";
    if (more > 0) {
        var i = l.findIndex(function(q) { return q[0] === me0 }), mine = l[i];
        l = l.slice(0, MAX);
        if (i >= MAX) l[MAX - 1] = mine
    }
    l.forEach(function(q) {
        var r = el("tr", undefined, q[0] === me0 ? "me" : "");
        ["Lv " + q[2], q[1], q[4], q[5], q[6], q[7]].forEach(function(x,
            i) { r.appendChild(el("td", x, i === 1 ? "" : "num")) });
        b.appendChild(r)
    });
    if (more > 0) {
        var m = el("tr");
        m.appendChild(el("td", ""));
        m.appendChild(el("td", "and " + more + " more"));
        b.appendChild(m)
    }
}
