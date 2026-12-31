// Short messages in a corner of the page. A page may set TM, the most it shows at once.
function toast(t, c) {
    var b = document.getElementById("toasts"), p = document.createElement("p");
    p.textContent = t;
    p.style.borderColor = c;
    b.appendChild(p);
    while (b.children.length > (window.TM || 5)) b.removeChild(b.firstChild);
    setTimeout(function() { p.style.opacity = 0; setTimeout(function() { p.remove() }, 400) }, 5500)
}
