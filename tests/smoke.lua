-- Run from repository root with Lua 5.1: lua5.1 tests/smoke.lua
local ns={}
assert(loadfile("ForeverCompass/Core.lua"))("ForeverCompass",ns)
assert(loadfile("ForeverCompass/Markers.lua"))("ForeverCompass",ns)
assert(loadfile("ForeverCompass/OpenMapMinimap.lua"))("ForeverCompass",ns)
assert(loadfile("ForeverCompass/Providers.lua"))("ForeverCompass",ns)
assert(loadfile("ForeverCompass/NavigationSources.lua"))("ForeverCompass",ns)
assert(loadfile("ForeverCompass/Navigation.lua"))("ForeverCompass",ns)
ns.loadDB()
assert(math.abs(ns.delta(2*math.pi-.1,.1)+.2)<1e-8)
assert(ns.offset(math.pi/4,0,360)<0)
assert(ns.offset(-math.pi/4,0,360)>0)
local ctx={map=1,x=0,y=0,facing=0}
local route={{map=1,kind="walk",points={{x=0,y=0},{x=2,y=0},{x=20,y=0},{x=20,y=30}}}}
local api={HasRoute=function() return true,50 end,GetRoute=function() return route end}
local target,state=ns.pathTarget(ctx,api)
assert(state=="active" and target.x==20 and target.y==0 and target.total==50)

route[1].jumps = { { x = 20, y = 0 } }
target = ns.pathTarget(ctx, api)
assert(target and target.kind == "walk" and target.cue == "jump", "display action at the chosen point")
route[1].jumps = nil

local offRoute = { map = 1, x = 0, y = 10, facing = 0 }
route[1].points = { { x = 0, y = 0 }, { x = 20, y = 0 }, { x = 20, y = 30 } }
target = ns.pathTarget(offRoute, api)
assert(target and target.x == 20 and target.y == 0, "follow the first real route point and skip the player's projection")
route[1].map=2
target,state=ns.pathTarget(ctx,api)
assert(not target and state=="transition")
route[1].map=1;route[1].kind="ride"
target,state=ns.pathTarget(ctx,api)
assert(not target and state=="transport")
api.HasRoute=function() return false end
target,state=ns.pathTarget(ctx,api)
assert(not target and state=="transport", "PathLab can retain its itinerary without an active walking line")
route=nil
target,state=ns.pathTarget(ctx,api)
assert(not target and state=="idle")

-- Forever's native user waypoint has a plain position table. Older clients
-- and API wrappers can return a vector instead.
local nativeWaypoint = { uiMapID = 42, position = { x = 0.3, y = 0.4 } }
C_Map = {
    GetUserWaypoint = function() return nativeWaypoint end,
    GetWorldPosFromMapPos = function(map, point)
        assert(map == 42)
        return 1, { GetXY = function() return point.x * 100, point.y * 100 end }
    end,
}
function CreateVector2D(x, y)
    return { x = x, y = y }
end
target = ns.navigation(ctx)
assert(target and target.kind == "waypoint" and target.distance == 50, "native waypoint must work without PathLab")
nativeWaypoint.position = { GetXY = function() return 0.3, 0.4 end }
target = ns.navigation(ctx)
assert(target and target.distance == 50, "vector waypoint must still work")
_G.PathlabAPI = {
    HasRoute = function() return true end,
    GetRoute = function() return { { map = 2, kind = "walk", points = {} } } end,
}
target, state = ns.navigation(ctx)
assert(not target and state == "transition", "a route transition must not point at the unrelated native waypoint")
_G.PathlabAPI = nil

local unavailable = {}
function canaccessvalue(value)
    return value ~= unavailable
end
function GetPlayerFacing() return math.pi end
function UnitPosition() return unavailable, unavailable, nil, unavailable end
C_Map.GetBestMapForUnit = function() return 42 end
C_Map.GetPlayerMapPosition = function(map)
    assert(map == 42)
    return { GetXY = function() return 0.3, 0.4 end }
end
local lookedUp = ns.position()
assert(lookedUp and lookedUp.x == 30 and lookedUp.y == 40 and lookedUp.map == 1 and lookedUp.facing == math.pi,
    "restricted UnitPosition should fall back to ordinary map coordinates")
C_Map.GetPlayerMapPosition = function() return unavailable end
assert(not ns.position(), "restricted fallback is also unavailable")
C_Map = nil
canaccessvalue = nil

ForeverCompassDB = { ax = 120, ay = ns.defaults.ay }
ns.loadDB()
assert(ns.db.arrowDetached, "keep a saved non-default arrow position detached")
ForeverCompassDB = {}
ns.loadDB()
assert(not ns.db.arrowDetached, "new and default positions should follow the ribbon")
local p={id="a",x=20,y=0,map=1,alpha=.5,texture="fixture-art"}
ns.register("Test",function(_,emit)
    emit(p);emit(p)
    emit({x=50,y=0,map=2})
    emit({x=3000,y=0,map=1})
    emit({x=50,y=0,map=1,alpha=0})
end)
ns.register("Broken",function() error("simulated source failure") end)
ns.collect(ctx)
assert(#ns.markers==1 and ns.markers[1].alpha==.5)
assert(p.key==nil and p.distance==nil)
assert(ns.status.Broken=="error (provider skipped)")
ns.db.sources.Test=false
ns.collect(ctx)
assert(#ns.markers==0)
assert(loadfile("tests/markers.lua"))()
assert(loadfile("tests/core.lua"))()
assert(loadfile("tests/map_sources.lua"))()
assert(loadfile("tests/navigation_sources.lua"))()
assert(loadfile("tests/display.lua"))(ns)
print("Forever Compass smoke tests passed")
