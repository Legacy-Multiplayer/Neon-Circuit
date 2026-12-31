// The garage. The id of a button says what it changes, for example neon-4.
var F = ["car", "paint", "size", "body", "color1", "color2", "neon", "setup", "steer"], P = ["car", "paint",
    "size", "body", "neon"], U = [["engine", "Engine", "Pulls harder"], ["tires", "Tires", "More grip"],
    ["brakes", "Brakes", "Stops sooner"], ["turbo", "Turbo", "Boost with N"]], G = [["cars", "Cars"],
    ["up", "Upgrades"], ["colour", "Paint"], ["look", "Body"], ["glow", "Neon"], ["feel",
    "Handling"]], cars = [];
function $(i) { return document.getElementById(i) }
function cash(n) { return "$" + String(n).replace(/\B(?=(\d{3})+$)/g, ",") }

function el(t, x) {
    var e = document.createElement(t);
    if (x !== undefined) e.textContent = x;
    return e
}

function tab(k) {
    G.forEach(function(g) {
        $(g[0]).classList.toggle("off", g[0] !== k);
        $("tab_" + g[0]).classList.toggle("sel", g[0] === k)
    })
}

G.forEach(function(g) {
    var b = el("button", g[1]);
    b.id = "tab_" + g[0];
    b.onclick = function() { tab(g[0]) };
    $("nav").appendChild(b);
    var d = el("div");
    d.id = g[0];
    d.className = "page";
    $("pages").appendChild(d)
});
$("nav").appendChild(el("i"));
var c = el("button", "Save and leave (G)");
c.id = "close";
$("nav").appendChild(c);
U.forEach(function(u) {
    var b = el("button");
    b.id = "up-" + u[0];
    $("up").appendChild(b)
});
tab("cars");

function row(page, title, field, items, dot) {
    if (title) $(page).appendChild(el("p", title));
    items.forEach(function(x, i) {
        var b = el("button");
        b.id = field + "-" + (i + 1);
        if (dot) {
            b.className = "dot";
            b.style.background = x;
            b.title = title + " " + (i + 1)
        } else {
            b.appendChild(document.createTextNode(x));
            b.appendChild(el("small"))
        }
        $(page).appendChild(b)
    })
}

function setup(c, colors, neons, setups, sizes, bodies) {
    cars = c;
    ["cars", "colour", "look", "glow", "feel"].forEach(function(p) { $(p).textContent = "" });
    row("cars", "", "car", c.map(function(x) { return x[0] }));
    row("colour", "Main colour, free", "color1", colors, 1);
    row("colour", "Second colour, free", "color2", colors, 1);
    row("colour", "Paintjob", "paint", ["None", "Design 1", "Design 2", "Design 3"]);
    row("look", "Wheel size", "size", sizes);
    row("look", "Body", "body", bodies);
    row("glow", "Light under the car", "neon", neons, 1);
    row("feel", "Balance, free", "setup", setups);
    row("feel", "Steering, free", "steer", ["Calm", "2", "3", "4", "Sharp"])
}

function each(f, fn) {
    [].forEach.call(document.querySelectorAll('.page [id^="' + f + '-"]'), fn)
}

function show(v, prices, ups, money, price, note) {
    $("cash").textContent = cash(money);
    $("name").textContent = cars[v[0] - 1][0];
    F.forEach(function(f, i) {
        each(f, function(b) { b.classList.toggle("sel", b.id === f + "-" + v[i]) })
    });
    P.forEach(function(f, i) {
        each(f, function(b, j) {
            var s = b.querySelector("small"), p = prices[i][j];
            if (s) s.textContent = p ? cash(p) : "Yours";
            else b.title = p ? cash(p) : "Yours"
        })
    });
    ["setup", "steer"].forEach(function(f) {
        each(f, function(b) { var s = b.querySelector("small"); if (s) s.remove() })
    });
    each("paint", function(b) { b.disabled = !cars[v[0] - 1][1] });
    U.forEach(function(u, i) {
        var b = $("up-" + u[0]), l = ups[i][0];
        b.textContent = "";
        b.appendChild(el("b", u[1]));
        b.appendChild(document.createTextNode(u[2]));
        b.appendChild(el("br"));
        for (var k = 0; k < 4; k++) {
            var m = el("i");
            if (k < l) m.className = "f";
            b.appendChild(m)
        }
        b.appendChild(el("small", l >= 4 ? "Highest level" : "Level " + (l + 1) + " for " + cash(ups[i][1])))
    });
    $("buy").classList.toggle("off", !price);
    $("buy").textContent = "Buy for " + cash(price);
    $("buy").style.opacity = money < price ? .45 : 1;
    $("note").textContent = note || (price ? "You are only trying this on." : "")
}
