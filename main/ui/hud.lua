-- The race display: one see-through web page over the game.
local Hud = { VIEW = 20 }

local function quote(v)
    if type(v) == "number" then return v == math.floor(v) and string.format("%d", v) or string.format("%.3f", v) end
    if type(v) == "boolean" then return tostring(v) end
    if type(v) == "table" then
        local out = {}
        for i, item in ipairs(v) do out[i] = quote(item) end
        return "[" .. table.concat(out, ",") .. "]"
    end
    -- player names end up here, so everything unusual is escaped; the page also shows them as plain text only
    return '"' .. tostring(v):gsub('[%c"\\<>&\'\128-\255]', function(c)
        return string.format("\\u%04x", c:byte())
    end) .. '"'
end
Hud.quote = quote

function Hud.js(id, view, name, ...)
    if isPlayerNPC(id) then return end
    local args = {}
    for i, v in ipairs({ ... }) do args[i] = quote(v) end
    executeWebViewJS(id, view, name .. "(" .. table.concat(args, ",") .. ")")
end

function Hud.call(id, name, ...) Hud.js(id, Hud.VIEW, name, ...) end

function Hud.open(id)
    if isPlayerNPC(id) then return end
    createWebView(id, Hud.VIEW, "asset://web/hud.html", 0, 0, 1, 1, true, 5)
    setWebViewFocus(id, Hud.VIEW, false, false, true)
end

-- Another page (menu, garage) lies over the race display: hide the display and show messages on that page.
local cover, waiting = {}, {}
function Hud.cover(id, view) cover[id] = view Hud.call(id, "cover", view ~= nil) end
function Hud.covered(id) return cover[id] ~= nil end
function Hud.leave(id) cover[id], waiting[id] = nil, nil end

-- Short messages on the screen; the chat is off. Colour is 0xRRGGBBAA. They wait a moment, so they land on a page that
-- is just opening.
function Hud.toast(id, text, color)
    if isPlayerNPC(id) then return end
    local list = waiting[id]
    if not list then
        list = {}
        waiting[id] = list
        createTimer(function()
            if waiting[id] ~= list then return end
            waiting[id] = nil
            for _, m in ipairs(list) do Hud.js(id, cover[id] or Hud.VIEW, "toast", m[1], m[2]) end
        end, 150, false)
    end
    list[#list + 1] = { text, string.format("#%06x", (color or 0xFFFFFFFF) >> 8) }
end

function Hud.time(ms)
    ms = math.floor(ms + 0.5)
    return string.format("%d:%02d.%03d", ms // 60000, ms // 1000 % 60, ms % 1000)
end
return Hud
