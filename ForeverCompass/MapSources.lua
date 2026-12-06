local _, ns = ...

-- OpenMap 0.8.17. Pins.lua defines the saved list, visibility setting and art.
-- OpenMapAPI exposes map coverage. The list comes from the initialized
-- worldmap module and its SavedVariables layout.
local pinColors = {
    [2] = { 1, .38, .32 },
    [3] = { .5, .95, .4 },
    [4] = { .45, .72, 1 },
    [5] = { .82, .55, 1 },
}
local points = setmetatable({}, { __mode = "k" })

local function tableValue(value)
    return ns.safe(value) and type(value) == "table" and value or nil
end

local function worldPoint(api, pin)
    local map, x, y = pin.map, pin.x, pin.y
    if not (ns.number(map) and ns.number(x) and ns.number(y) and x >= 0 and x <= 1 and y >= 0 and y <= 1) then return end
    local cached = points[pin]
    if cached and cached.map == map and cached.x == x and cached.y == y and cached.api == api then
        return cached.point
    end
    local u, v = api.WorldFromMap(map, x, y)
    if not (ns.number(u) and ns.number(v)) then return end
    local point = ns.worldPoint(map, x, y)
    if point then points[pin] = { map = map, x = x, y = y, point = point, api = api } end
    return point
end

ns.register("OpenMap", function(ctx, emit)
    local api = tableValue(OpenMapAPI)
    if not api then return "not installed" end
    if api.major ~= 1 or (api.version ~= 5 and api.version ~= 6) or type(api.WorldFromMap) ~= "function" then
        return "unsupported OpenMap API"
    end
    local addon = tableValue(OpenMap)
    local module = addon and type(addon.GetModule) == "function" and tableValue(addon:GetModule("worldmap"))
    local db = module and tableValue(module.db)
    if not db or module.enabled ~= true or db.enabled ~= true or db.pinsHidden == true then return "hidden or disabled" end
    local pins = tableValue(db.pins)
    local list = pins and tableValue(pins.list)
    if not list then return "pin list unavailable" end
    local ok, map, x, y = pcall(module.WaypointPoint)
    local hasWaypoint = ok and ns.number(map) and ns.number(x) and ns.number(y)
    local count = 0
    for _, pin in ipairs(list) do
        if tableValue(pin) and ns.number(pin.id) then
            local ok, point = pcall(worldPoint, api, pin)
            if ok and point and point.map == ctx.map
                and ns.distance(ctx.x, ctx.y, point.x, point.y) <= ns.db.radius then
                local followed = hasWaypoint and pin.map == map and math.abs(pin.x - x) < 5e-4 and math.abs(pin.y - y) < 5e-4
                local color = ns.number(pin.color) and pinColors[pin.color]
                emit({
                    id = pin.id, map = point.map, x = point.x, y = point.y,
                    uiMapID = pin.map, mapX = pin.x, mapY = pin.y, precision = "point",
                    title = ns.safe(pin.note) and type(pin.note) == "string" and pin.note or nil,
                    kind = "saved pin", atlas = followed and "Waypoint-MapPin-Tracked" or "Waypoint-MapPin-Untracked",
                    texture = "Interface\\Minimap\\Ping\\ping5",
                    r = color and color[1] or nil, g = color and color[2] or nil, b = color and color[3] or nil,
                })
                count = count + 1
            end
        end
    end
    return "visible pins: " .. count
end)
