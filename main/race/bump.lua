-- Do two cars touch, and which way do they push each other? Seen from above, every car is a box. Headings in degrees, 0
-- = north.
local Bump = {}
local HALF_W, HALF_L = 1.0, 2.25

-- forward, right
local function axes(h) h = math.rad(h) return -math.sin(h), math.cos(h), math.cos(h), math.sin(h) end

-- How deep the boxes overlap (nil = not at all) and the direction from a to b. grow makes both boxes a bit bigger.
function Bump.touch(ax, ay, ah, bx, by, bh, grow)
    local dx, dy = bx - ax, by - ay
    local w, l = HALF_W + (grow or 0) / 2, HALF_L + (grow or 0) / 2
    if dx * dx + dy * dy > 4 * (w * w + l * l) then return nil end
    local afx, afy, arx, ary = axes(ah)
    local bfx, bfy, brx, bry = axes(bh)
    local depth, nx, ny = math.huge, 0, 0
    for _, n in ipairs({ { afx, afy }, { arx, ary }, { bfx, bfy }, { brx, bry } }) do
        local x, y = n[1], n[2]
        local far = dx * x + dy * y
        local a = l * math.abs(afx * x + afy * y) + w * math.abs(arx * x + ary * y)
        local b = l * math.abs(bfx * x + bfy * y) + w * math.abs(brx * x + bry * y)
        local d = a + b - math.abs(far)
        if d <= 0 then return nil end
        if d < depth then depth = d if far < 0 then nx, ny = -x, -y else nx, ny = x, y end end
    end
    return depth, nx, ny
end

-- How a push (metres per second) at the side of a car that faces (tx, ty) turns it, in degrees per second. tx, ty =
-- from the car to the other one.
function Bump.spin(h, tx, ty, jx, jy)
    local fx, fy, rx, ry = axes(h)
    local along = math.max(-HALF_L, math.min(HALF_L, tx * fx + ty * fy))
    local side = math.max(-HALF_W, math.min(HALF_W, tx * rx + ty * ry))
    local px, py = fx * along + rx * side, fy * along + ry * side
    return math.deg((px * jy - py * jx) / 2.1)
end
return Bump
