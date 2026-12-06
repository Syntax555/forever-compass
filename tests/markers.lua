-- These two registries store HBD world coordinates, which swap the UnitPosition axes.
-- The shared copy also maps the player's instance and shifts its world origin.
local ns = {}
local shared, quest = { activeMinimapPins = {}, minimapPinRegistry = {} }, { activeMinimapPins = {} }
local sharedX, sharedY, sharedMap = 3200, -180, 77
local questX, questY, questMap = 240, 1020, 1
local sharedGeometry = { GetPlayerWorldPosition = function() return sharedX, sharedY, sharedMap end }
local questGeometry = { GetPlayerWorldPosition = function() return questX, questY, questMap end }
local tomtom = {}
local function rareEnter() end
local libs = {
    ["HereBeDragons-Pins-2.0"] = shared,
    ["HereBeDragons-2.0"] = sharedGeometry,
}
local env = setmetatable({
    LibStub = function(name) return libs[name] end,
    QuestieLoader = {
        _modules = { HBD = questGeometry, HBDPins = quest },
        ImportModule = function() error("a read-only adapter must not create a Questie module") end,
    },
    RSMinimapPinMixin = { OnEnter = rareEnter },
    TomTom = tomtom,
}, { __index = _G })
env._G = env
for _, path in ipairs({ "ForeverCompass/Core.lua", "ForeverCompass/Providers.lua" }) do
    setfenv(assert(loadfile(path)), env)("ForeverCompass", ns)
end
ns.loadDB()

local function region(path, vertexAlpha)
    return {
        visible = true, vertexAlpha = vertexAlpha or 1,
        IsObjectType = function(_, kind) return kind == "Texture" end,
        IsVisible = function(self) return self.visible end,
        GetAlpha = function() return .8 end,
        GetVertexColor = function(self) return .6, .7, .8, self.vertexAlpha end,
        GetTexCoord = function() return .1, .9, .2, .8 end,
        GetTexture = function() return path end,
    }
end

local function pin(...)
    local regions = { ... }
    return {
        visible = true,
        IsVisible = function(self) return self.visible end,
        GetEffectiveAlpha = function() return .5 end,
        GetRegions = function() return unpack(regions) end,
    }
end

local function sharedPin(owner, frame, x, y, instance)
    local registry = shared.minimapPinRegistry
    registry[owner] = registry[owner] or {}
    registry[owner][frame] = true
    shared.activeMinimapPins[frame] = { instanceID = instance or sharedMap, x = sharedX + x, y = sharedY + y }
end

local main, glow, overlay = region("quest-main", .5), region("quest-glow"), region("quest-overlay")
local questPin = pin(glow, main, overlay)
questPin.texture = main
questPin.UiMapID,questPin.x,questPin.y=42,45.234,28.532
questPin.data={Name="Defias Cutpurse",Type="monster",Id=18,ObjectiveIndex=1,ObjectiveTargetId=94}
quest.activeMinimapPins[questPin] = { instanceID = questMap, x = questX + 16, y = questY + 40 }

local note = region("handynotes")
local notes = pin(note)
notes.texture = note
sharedPin("HandyNotesFixture", notes, -25, 30)
local farNote = pin(region("too-far"))
sharedPin("HandyNotesFixture", farNote, 300, 10)
local otherInstanceNote = pin(region("another-map"))
sharedPin("HandyNotesFixture", otherInstanceNote, 40, 30, 78)

local resource, ring = region("gatherlite-node"), region("gatherlite-ring")
local gather = pin(ring, resource)
gather.texture, gather.ring = resource, ring
sharedPin("GatherLite", gather, 20, -35)

local label, icon = region("rarescanner-overlay"), region("rarescanner-entity")
local rare = pin(label, icon)
rare.Texture, rare.IconTexture, rare.OnEnter = icon, label, rareEnter
sharedPin({}, rare, 18, 30)

local dot, pointer = region("tomtom-dot"), region("tomtom-edge")
pointer.visible = false
local waypoint = pin(dot, pointer)
waypoint.icon, waypoint.arrow = dot, pointer
sharedPin(tomtom, waypoint, -15, 45)

local unknown = pin(region("unknown-1"), region("unknown-2"))
sharedPin("UnverifiedComposite", unknown, -15, -20)
local broken = pin(region("broken"))
broken.GetRegions = function() error("one pin can become unavailable between scans") end
sharedPin("UnverifiedPin", broken, -11, 12)

local function collect()
    local byTexture = {}
    ns.collect({ x = 1020, y = 240, map = 1, facing = 0 })
    for _, marker in ipairs(ns.markers) do
        assert(not byTexture[marker.texture], "each fixture must publish at most one marker")
        byTexture[marker.texture] = marker
    end
    return byTexture
end

local marks = collect()
assert(marks["quest-main"] and marks["quest-main"].x == 1060 and marks["quest-main"].y == 256,
    "Questie main art must survive glow/overlay and its point must use UnitPosition axes")
local questMarker=marks["quest-main"]
assert(questMarker.title=="Defias Cutpurse" and questMarker.precision=="questie" and questMarker.kind=="monster"
    and questMarker.uiMapID==42 and math.abs(questMarker.mapX-.45234)<1e-8 and math.abs(questMarker.mapY-.28532)<1e-8,
    "Questie NPC name, type and individual authored map coordinates must be preserved")
assert(math.abs(marks["quest-main"].alpha - .2) < 1e-8, "preserve Questie's faded vertex alpha")
local noteMarker = assert(marks.handynotes, "shared HBD positions must keep relative offsets despite a distinct instance and origin")
assert(noteMarker.map == 1 and noteMarker.x == 1050 and noteMarker.y == 215)
assert(noteMarker.coords[1] == .1 and noteMarker.g == .7, "crop and tint must be retained")
assert(marks["gatherlite-node"], "GatherLite resource art must survive the accessory ring")
assert(marks["rarescanner-entity"], "RareScanner uses the base art rather than its state overlay")
assert(marks["tomtom-dot"], "TomTom visible waypoint dot should be shown")
assert(#ns.markers == 5, "skip distant and other-instance pins, unknown composites and broken frames")

main.vertexAlpha = 0
resource.visible = false
dot.visible, pointer.visible = false, true
marks = collect()
assert(not marks["quest-main"] and not marks["quest-glow"] and not marks["quest-overlay"],
    "a fully faded primary icon must stay hidden even when its accessories are visible")
assert(marks["gatherlite-ring"] and not marks["gatherlite-node"], "respect GatherLite's ring-only mode")
assert(marks["tomtom-edge"] and not marks["tomtom-dot"], "respect TomTom's minimap edge mode")

main.vertexAlpha = 1
questPin.visible = false
assert(not collect()["quest-main"], "registered but hidden Questie pins must stay hidden")
questPin.visible = true
env.C_Map={
    GetBestMapForUnit=function() return 41 end,
    GetMapGroupID=function(map) return map==41 and 3 or nil end,
}
assert(next(collect())==nil, "markers on unconfirmed or other floors must not be shown")
env.C_Map.GetBestMapForUnit=function() return 42 end
assert(collect()["quest-main"], "the same exact point should show on the player's floor")
env.C_Map=nil
ns.db.sources.Questie, ns.db.sources.HandyNotes, ns.db.sources.RareScanner, ns.db.sources.TomTom = false, false, false, false
marks = collect()
assert(marks["gatherlite-ring"] and #ns.markers == 1, "per-addon switches work for private and shared registries")
ns.db.sources.HBD = false
assert(next(collect()) == nil, "shared HBD master switch must remove shared pins")

ns.db.sources.Questie = true
env.QuestieLoader = nil
libs["HereBeDragonsQuestie-Pins-2.0"], libs["HereBeDragonsQuestie-2.0"] = quest, questGeometry
assert(collect()["quest-main"], "legacy separately registered Questie library should remain readable")
libs["HereBeDragonsQuestie-Pins-2.0"], libs["HereBeDragonsQuestie-2.0"] = nil, nil
assert(next(collect()) == nil, "optional sources can be absent")
print("Forever Compass marker provider tests passed")
