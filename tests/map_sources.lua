local providers = {}
local ns = {
    db = { radius = 250 },
    safe = function() return true end,
    number = function(value) return type(value) == "number" and value == value and math.abs(value) < math.huge end,
    register = function(id, read) providers[id] = read end,
    distance = function(x, y, a, b) return math.sqrt((x - a)^2 + (y - b)^2) end,
}
local conversions = 0
ns.worldPoint = function(map, x, y)
    conversions = conversions + 1
    return { map = map == 45 and 0 or 1, x = x * 100, y = y * 100 }
end
local original = { id = 17, map = 42, x = .1234, y = .5678, note = "Scout", color = 4 }
local db = {
    enabled = true, pinsHidden = false,
    pins = { list = {
        original,
        { id = 18, map = 43, x = .25, y = .5, note = "outside OpenMap" },
        { id = 19, map = 45, x = .25, y = .5, note = "other instance" },
        { id = 20, map = 42, x = -1, y = .5, note = "malformed" },
    } },
}
local current = { 42, .1234, .5678 }
local module = {
    enabled = true, db = db,
    WaypointPoint = function()
        if current then return unpack(current) end
    end,
}
local api = {
    major = 1, version = 6,
    WorldFromMap = function(map, x, y)
        if map == 42 or map == 45 then return x, y end
    end,
}
local env = setmetatable({
    OpenMapAPI = api,
    OpenMap = { GetModule = function(_, name) if name == "worldmap" then return module end end },
    WorldMapFrame = setmetatable({}, { __index = function() error("world map was touched") end }),
}, { __index = _G })
setfenv(assert(loadfile("ForeverCompass/MapSources.lua")), env)("ForeverCompass", ns)

local function collect()
    local results = {}
    local state = assert(providers.OpenMap)({ map = 1, x = 0, y = 0 }, function(point)
        results[#results + 1] = point
    end)
    return results, state
end
local pins = collect()
assert(#pins == 1 and pins[1].title == "Scout" and pins[1].id == 17)
assert(pins[1].uiMapID == 42 and pins[1].mapX == .1234 and pins[1].mapY == .5678 and pins[1].precision == "point")
assert(math.abs(pins[1].x - 12.34) < 1e-8 and math.abs(pins[1].y - 56.78) < 1e-8)
assert(pins[1].atlas == "Waypoint-MapPin-Tracked" and pins[1].b == 1 and pins[1].r == .45)
local before = conversions
assert(collect()[1].atlas == "Waypoint-MapPin-Tracked" and conversions == before,
    "use OpenMap's own waypoint reader and reuse geometry")
current = nil
original.x = .55
pins = collect()
assert(pins[1].atlas == "Waypoint-MapPin-Untracked" and pins[1].mapX == .55 and conversions > before,
    "reflect edited pins")
db.pinsHidden = true
assert(#collect() == 0, "source visibility changes are read on the next scan")
db.pinsHidden, db.enabled = false, false
assert(#collect() == 0)
db.enabled = true
module.enabled = false
assert(#collect() == 0, "inactive module must be skipped despite its saved enabled setting")
module.enabled = true
api.version = 7
assert(#collect() == 0, "unknown layout must fail closed")
