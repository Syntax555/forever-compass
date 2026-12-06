local ns = {}
local env = setmetatable({}, { __index = _G })
env._G = env
setfenv(assert(loadfile("ForeverCompass/Core.lua")), env)("ForeverCompass", ns)
setfenv(assert(loadfile("ForeverCompass/Markers.lua")), env)("ForeverCompass", ns)
env.ForeverCompassDB = {}
ns.loadDB()

local api = env.ForeverCompassAPI
local context = { map = 1, x = 0, y = 0, facing = 0 }
local original = {
    id = "shared-id", x = 73.0123456789, y = 10, map = 1, title = "Quest mob", kind = "monster",
    precision = "spawn", uiMapID = 1429, mapX = .7654321098, mapY = .123456789, dedupeKey = "npc:141",
    texture = 123456, coords = { 0, .5, 0, .5 }, alpha = .5,
}
local function copy()
    local point = {}
    for key, value in pairs(original) do point[key] = value end
    return point
end
api.RegisterProvider("A", function(_, emit)
    emit(original)
    emit(original)
    local elsewhere = copy()
    elsewhere.x = elsewhere.x + .000001
    emit(elsewhere)
    local missingArt = copy()
    missingArt.texture = nil
    emit(missingArt)
    local invalidCrop = copy()
    invalidCrop.coords = { 0, "private", 0, 1 }
    emit(invalidCrop)
end)
api.RegisterProvider("B", function(_, emit)
    emit(original)
    local differentSemantics = copy()
    differentSemantics.title = "An unrelated marker"
    emit(differentSemantics)
end)
ns.collect(context)
assert(#ns.markers == 3, "dedupe only exact source or opt-in cross-source copies")
assert(ns.markers[1].distance == ns.markers[2].distance, "separate semantics at the same place are retained")
assert(ns.markers[3].x == original.x + .000001, "precision is retained for a distinct spawn with the same ID")
local quest = ns.markers[2]
assert(quest.title == "Quest mob" and quest.kind == "monster" and quest.precision == "spawn")
assert(quest.uiMapID == original.uiMapID and quest.mapX == original.mapX and quest.mapY == original.mapY)
assert(quest.coords ~= original.coords and quest.coords[2] == .5, "published artwork is snapshotted")
local snapshot = ns.markers
ns.collect(context)
assert(ns.markers == snapshot, "identical stationary scan should keep its snapshot")
local revision = ns.markerRevision
api.InvalidateProvider("A")
assert(ns.markerRevision == revision + 1 and api.version == 1, "optional invalidation keeps the v1 signature")
ns.db.sources.A = false
ns.collect(context)
assert(#ns.markers == 2 and ns.markers ~= snapshot, "each enabled source determines its own eligible output")
api.UnregisterProvider("B")
ns.collect(context)
assert(#ns.markers == 0)

ns.db.radius = 1000
api.RegisterProvider("Dense", function(_, emit)
    for x = 800, 2, -1 do emit({ id = x, x = x, y = 0, map = 1, atlas = "SourceAtlas" }) end
    emit({ id = "NoIcon", x = 2.5, y = 0, map = 1, texture = 0, atlas = "" })
end)
ns.collect(context)
assert(#ns.markers == 256 and ns.markers[1].x == 2 and ns.markers[256].x == 257,
    "keep the closest art-backed points independently of enumeration order")
print("Forever Compass aggregation tests passed")
