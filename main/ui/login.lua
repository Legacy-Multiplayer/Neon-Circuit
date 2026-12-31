-- Accounts: every player name has a password. Only a bcrypt hash is stored, in the table players of the database.
-- Forgotten password: stop the server and set that player's password to NULL there; the next one to join with the name
-- picks a new one.
local Store, Hud = require("core.store"), require("ui.hud")
local Login = { VIEW = 23 }
local pending, using = {}, {}
local TRIES, MIN, MAX = 5, 4, 24

function Login.open(id, done)
    local name = getPlayerName(id)
    local key = name:lower()
    if using[key] and using[key] ~= id then
        Hud.toast(id, "This name is already playing. Change your name and join again.", 0xFF4B3EFF)
        createTimer(function()
            if pending[id] == nil and using[key] ~= id and getPlayerName(id) == name then
                kickPlayer(id)
            end
        end, 4000, false)
        return false
    end
    using[key] = id
    local p = { name = name, key = key, tries = 0, done = done }
    pending[id] = p
    -- the page opens as soon as the account is loaded
    Store.prepare(name, function(ok)
        if pending[id] ~= p then if not using[key] then Store.release(key) end return end
        if not ok then
            pending[id] = nil
            Hud.toast(id, "Accounts are not available right now. Join again in a moment.", 0xFF4B3EFF)
            createTimer(function()
                if using[key] == id and getPlayerName(id) == name then kickPlayer(id) end
            end, 4000, false)
            return
        end
        p.hash, p.ready = Store.password(name), true
        createWebView(id, Login.VIEW, "asset://web/login.html", 0, 0, 1, 1, true, 30)
        setWebViewFocus(id, Login.VIEW, true, true, false)
        togglePlayerCursor(id, true)
        Hud.js(id, Login.VIEW, "setup", name, p.hash ~= nil, MIN, MAX)
        if p.reveal then Hud.js(id, Login.VIEW, "reveal") end
    end)
    return true
end
function Login.page(id, name)
    local p = pending[id]
    if not p then return end
    if name == "reveal" then p.reveal = true end
    if p.ready then Hud.js(id, Login.VIEW, name) end
end
function Login.ready(id) return pending[id] ~= nil and pending[id].ready == true end
function Login.waiting(id) return pending[id] ~= nil end

function Login.leave(id)
    pending[id] = nil
    for key, who in pairs(using) do if who == id then using[key] = nil Store.release(key) break end end
end

local function enter(id, p)
    pending[id] = nil
    setWebViewFocus(id, Login.VIEW, false, false, true)
    togglePlayerCursor(id, false)
    destroyWebView(id, Login.VIEW)
    p.done(id)
end

-- The page puts the typed password, as hex, in the id of its button; the click brings it here. It is never printed or
-- saved.
function Login.click(id, element)
    local p = pending[id]
    local hex = p and tostring(element):match("^pw%-(%x+)$")
    if not hex or not p.ready or p.saving or #hex % 2 ~= 0 or #hex > MAX * 8 then return end
    local password = hex:gsub("%x%x", function(h) return string.char(tonumber(h, 16)) end)
    if #password < MIN then return Hud.js(id, Login.VIEW, "problem", "Use at least " .. MIN .. " characters.") end
    if p.hash then
        if not verifyPasswordBcrypt(password, p.hash) then
            p.tries = p.tries + 1
            if p.tries >= TRIES then
                Hud.js(id, Login.VIEW, "problem", "Too many wrong passwords. Join again to retry.")
                pending[id] = nil
                createTimer(function()
                    if using[p.key] == id and getPlayerName(id) == p.name then kickPlayer(id) end
                end, 2500, false)
                return
            end
            return Hud.js(id, Login.VIEW, "problem", "Wrong password. Tries left: " .. TRIES - p.tries)
        end
    else
        local hash = hashPasswordBcrypt(password, 10)
        if type(hash) ~= "string" or hash == "" then
            return Hud.js(id, Login.VIEW, "problem", "Could not save the account. Try again.")
        end
        p.saving = true
        return Store.setPassword(p.name, hash, function(ok)
            if pending[id] ~= p then return end
            p.saving = nil
            if ok then enter(id, p) else Hud.js(id, Login.VIEW, "problem", "Could not save the account. Try again.") end
        end)
    end
    enter(id, p)
end
addEventHandler("onPlayerInterfaceClick", function(id, view, element)
    if view == Login.VIEW then Login.click(id, element) end
end)
return Login
