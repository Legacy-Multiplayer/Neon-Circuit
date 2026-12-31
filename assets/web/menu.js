// The main menu: rooms, rankings and daily tasks. A click is sent to the server with the id of the button.
var $ = function(i) { return document.getElementById(i) }, tab = "races", mine = null, sayT = 0,
    F = ["mode", "level", "laps", "cars", "bots"], T = ["Race type", "Difficulty",
    "Laps (Knockout sets its own)", "Cars on the grid", "Empty places"];

function el(t, c, x) {
    var e = document.createElement(t);
    if (c) e.className = c;
    if (x !== undefined) e.textContent = x;
    return e
}

function view() {
    ["races", "inroom", "rank", "tasks"].forEach(function(s) {
        $(s).classList.toggle("off", s !== (tab === "races" && mine ? "inroom" : tab))
    });
    ["races", "rank", "tasks"].forEach(function(s) { $("tab_" + s).classList.toggle("sel", s === tab) });
    $("quick").classList.toggle("off", !!mine);
    $("drive").classList.toggle("off", !!mine)
}

["races", "rank", "tasks"].forEach(function(s) { $("tab_" + s).onclick = function() { tab = s; view() } });

function options(box, pre, lists) {
    F.forEach(function(f, i) {
        var o = el("div", "opt");
        o.appendChild(el("p", "", T[i]));
        var d = el("div");
        lists[i].forEach(function(x, j) {
            var b = el("button", "", x);
            b.id = pre + "-" + f + "-" + (j + 1);
            d.appendChild(b)
        });
        o.appendChild(d);
        $(box).appendChild(o)
    })
}

function mark(pre, v) {
    F.forEach(function(f, i) {
        [].forEach.call(document.querySelectorAll('[id^="' + pre + "-" + f + '-"]'), function(b,
            j) { b.classList.toggle("sel", j + 1 === v[i]) })
    })
}

function setup(name) {
    $("who").textContent = name;
    var l = [].slice.call(arguments, 1);
    options("new", "new", l);
    options("set", "set", l)
}

function draft(v) { mark("new", v) }

function rooms(r) {
    var b = $("rooms");
    b.textContent = "";
    if (!r.length) b.appendChild(el("p", "none",
        "No rooms yet. Make one and other players can join you, or press Quick race to race the bots right away."));
    r.forEach(function(q) {
        var d = el("div", "room"), t = el("div", "t"), n = el("div", "", q[2] + " "), s = el("small", "",
            q[1] + ", " + (q[2] === "Knockout" ? "knockout laps" : q[4] + (q[4] === 1 ? " lap" : " laps"))
            + (q[7] ? ", with bots" : ", players only"));
        n.appendChild(el("span", q[3], q[3]));
        t.appendChild(n);
        t.appendChild(s);
        d.appendChild(el("span", "no num", q[0]));
        d.appendChild(t);
        d.appendChild(el("span", "num", q[5] + "/" + q[6]));
        var w = q[8] === "Waiting", full = q[5] >= q[6], j = el("button", w && !full ? "main" : "", w
            ? (full ? "Full" : "Join") : q[8]);
        j.id = "join--" + q[0];
        j.disabled = !w || full;
        d.appendChild(j);
        b.appendChild(d)
    })
}

function room(q) {
    mine = q || null;
    view();
    if (!mine) return;
    var host = q[1], w = q[2] === "Waiting";
    $("rt").textContent = "Room " + q[0];
    mark("set", q[3]);
    $("set").classList.toggle("fixed", !host);
    var b = $("people");
    b.textContent = "";
    q[4].forEach(function(p, i) {
        var d = el("div", "room"), t = el("div", "t", p[0]);
        t.appendChild(el("small", "", i ? "" : "  Host"));
        d.appendChild(el("span", "no num", i + 1));
        d.appendChild(t);
        d.appendChild(el("span", "dim", p[2]));
        d.appendChild(el("span", "num", "Lv " + p[1]));
        b.appendChild(d)
    });
    $("start").classList.toggle("off", !host);
    $("start").disabled = !w;
    $("hint").textContent = !w ? "The race is running." : host
        ? "Start whenever you like. Everyone comes back here after the race."
        : "Waiting for the host to start the race."
}

function ranking(top, on) {
    var a = $("top"), b = $("online");
    a.textContent = b.textContent = "";
    function row(t, c) {
        var r = el("tr");
        c.forEach(function(x) { r.appendChild(el("td", "num", x)) });
        t.appendChild(r)
    }
    top.forEach(function(q, i) { row(a, [i + 1, q[0], q[1]]) });
    if (!top.length) row(a, ["", "No lap times yet.", ""]);
    on.forEach(function(q) { row(b, ["Lv " + q[1], q[0], q[3]]) })
}

function tasks(l) {
    var b = $("tl");
    b.textContent = "";
    l.forEach(function(q) {
        var d = el("div", "task"), h = el("div"), r = el("div", "bar"), i = el("i");
        h.appendChild(el("span", "", q[0]));
        h.appendChild(el("span", q[1] >= q[2] ? "Easy" : "num", q[1] >= q[2] ? "Done" : q[1] + " / " + q[2]
            + "   $" + q[3]));
        i.style.width = q[1] / q[2] * 100 + "%";
        r.appendChild(i);
        d.appendChild(h);
        d.appendChild(r);
        b.appendChild(d)
    })
}

function problem(t) {
    clearTimeout(sayT);
    $("say").textContent = t;
    sayT = setTimeout(function() { $("say").textContent = "" }, 5000)
}
