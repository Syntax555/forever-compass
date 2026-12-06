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
for _, path in ipairs({
    "ForeverCompass/Core.lua", "ForeverCompass/Markers.lua",
    "ForeverCompass/OpenMapMinimap.lua", "ForeverCompass/Providers.lua",
}) do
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
questPin.texture,questPin.glowTexture=main,glow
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

-- A combat-restricted texture getter must not discard an otherwise visible original Questie icon.
local function restricted() error("restricted by the client") end
env.Questie={usedIcons={[17]="exact-questie-art"}}
questPin.data.Icon=17
local getTexture,getTexCoord=main.GetTexture,main.GetTexCoord
main.GetAtlas,main.GetTexture,main.GetTexCoord=restricted,restricted,restricted
main.r,main.g,main.b,main.a=.6,.7,.8,.5
assert(collect()["exact-questie-art"], "use Questie's actual texture and cached alpha")
main.GetAtlas,main.GetTexture,main.GetTexCoord=nil,getTexture,getTexCoord
main.r,main.g,main.b,main.a=nil,nil,nil,nil

local getPlayer=questGeometry.GetPlayerWorldPosition
questGeometry.GetPlayerWorldPosition=restricted
questPin.miniMapIcon=true
local projections=0
env.CreateVector2D=function(x,y) return {x=x,y=y} end
env.C_Map={
    GetBestMapForUnit=function() return 42 end,
    GetWorldPosFromMapPos=function(map,coords)
        assert(map==42 and coords.x==questPin.x/100 and coords.y==questPin.y/100)
        projections=projections+1
        return 1,{GetXY=function() return 1060,256 end}
    end,
}
assert(collect()["quest-main"], "the native Questie pin can use its authored C_Map point when HBD cannot read the player")
questGeometry.GetPlayerWorldPosition=getPlayer

local function tree(level,...)
    local children={...}
    return {
        GetFrameLevel=function() return level end,
        GetChildren=function(self)
            self.scans=(self.scans or 0)+1
            return unpack(children)
        end,
        IsVisible=function() return true end,
    }
end
local copy=pin()
copy.isQuestie,copy.source,copy.textures=true,questPin,{glow,region("projected-main")}
local foreign=pin()
foreign.isQuestie,foreign.source,foreign.textures=true,{},copy.textures
quest.worldmapPins={[questPin]={}}
env.Minimap={IsVisible=function() return true end,GetEffectiveAlpha=function() return 0 end}
env.OpenMapMinimapFrame=tree(10,tree(12,tree(102,copy,foreign)))
marks=collect()
assert(marks["projected-main"] and not marks["quest-main"], "native and copied pins must not both draw")
assert(marks["projected-main"].x==1060 and marks["projected-main"].y==256 and marks["projected-main"].title=="Defias Cutpurse")
assert(ns.status.Questie=="OpenMap MiniMap: 1 visible pins")
local projectedOnce=projections
assert(collect()["projected-main"] and projections==projectedOnce, "unchanged projected coordinates should reuse the result")
assert(env.OpenMapMinimapFrame.scans==1, "the scoped projected layer is reused between readings")
copy.visible=false
assert(not collect()["projected-main"], "a copy hidden by OpenMap must disappear")
copy.visible=true
questPin.hidden=true
assert(not collect()["projected-main"], "a freshly hidden Questie source must disappear")
questPin.hidden=nil
env.Minimap,env.OpenMapMinimapFrame,env.C_Map,env.Questie=nil,nil,nil,nil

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
