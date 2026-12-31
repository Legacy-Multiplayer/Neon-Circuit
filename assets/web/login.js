// The login page. The password goes to the server as hex in the id of the button.
var $ = function(i) { return document.getElementById(i) }, go = $("wait"), known = true, lo = 4, hi = 24;

function check() {
    var v = $("p1").value, bytes = new TextEncoder().encode(v), ok = bytes.length >= lo && v.length <= hi
        && bytes.length <= hi * 4, why = "";
    if (v && bytes.length < lo) why = "At least " + lo + " characters.";
    else if (v.length > hi) why = "At most " + hi + " characters.";
    else if (!known && v !== $("p2").value) {
        ok = false;
        if ($("p2").value) why = "The two passwords are different."
    }
    $("say").textContent = why;
    go.disabled = !ok;
    go.id = ok ? "pw-" + [].map.call(bytes, function(b) { return ("0"
        + b.toString(16)).slice(-2) }).join("") : "wait"
}

function setup(name, exists, a, b) {
    known = exists;
    lo = a;
    hi = b;
    $("again").classList.toggle("off", exists);
    $("hello").textContent = exists ? "Welcome back, " + name + "." : "Hi " + name
        + ". Choose a password to keep your cars and money safe.";
    go.textContent = exists ? "Log in" : "Create account";
    check();
    $("p1").focus()
}

var seen = false, lift = 0;

function reveal() {
    seen = true;
    $("load").textContent = "";
    $("cover").className = "up"
}

function dip() {
    if (!seen) return;
    clearTimeout(lift);
    $("cover").className = "";
    lift = setTimeout(function() { $("cover").className = "up" }, 650)
}

function problem(t) {
    $("p1").value = $("p2").value = "";
    check();
    $("say").textContent = t;
    $("p1").focus()
}

["p1", "p2"].forEach(function(i) {
    $(i).addEventListener("input", check);
    $(i).addEventListener("keydown", function(e) {
        if (e.key === "Enter") {
            if (!known && i === "p1") $("p2").focus();
            else if (!go.disabled) go.click()
        }
    })
});
check()
