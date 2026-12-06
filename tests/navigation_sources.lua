local ns = {}
assert(loadfile("ForeverCompass/Core.lua"))("ForeverCompass", ns)
assert(loadfile("ForeverCompass/NavigationSources.lua"))("ForeverCompass", ns)

ns.worldPoint = function(map, x, y)
    if not (ns.number(map) and ns.number(x) and ns.number(y)) or x > 1 or y > 1 then return nil end
    return {map=map-100, x=1000+x*100, y=-300+y*100}
end
local ctx = {map=7, x=1000, y=-300}

local point = {map=107, x=.3, y=.4, z=28}
local guide = {point=point, waypoints={{map=107, x=.9, y=.9}}, index=1}
local reason
local reads = 0
local changed
local unsubscribed = false
local spf = {
    version=2,
    Guidance=function()
        reads = reads + 1
        return guide, reason
    end,
    Subscribe=function(callback)
        changed = callback
        return function() unsubscribed = true end
    end,
}

local target, state = ns.spfTarget(ctx, spf)
assert(state=="active" and target.x==1030 and target.y==-260 and target.map==7 and target.z==28)
assert(target.distance==50 and target.kind=="spf" and target.arrowAtlas=="Navigation-Tracked-Arrow")
assert(point.map==107 and point.x==.3 and point.distance==nil, "read-only guidance")
ctx.x=1030
target = ns.spfTarget(ctx, spf)
assert(target.distance==40 and reads==1, "moving player must not copy SPF's unchanged path again")
guide = {point={map=108, x=.1, y=.2}}
changed({guidance=true})
target, state = ns.spfTarget(ctx, spf)
assert(not target and state=="transition" and reads==2)

guide, reason = nil, "paused"
changed({active=true})
target, state = ns.spfTarget(ctx, spf)
assert(not target and state=="paused")
guide, reason = nil, "none"
changed({ended=true})
target, state = ns.spfTarget(ctx, spf)
assert(not target and state=="idle")
target, state = ns.spfTarget(ctx, {version=2, Guidance=function() return nil, "none" end})
assert(not target and state=="idle" and unsubscribed)

local destination = {
    map=107, x=.5, y=.6, title="Quest objective",
    next={map=107, x=.12, y=.21, title="Flight master", kind="walk"},
}
local polestar = {version=1, Target=function() return destination end}
target, state = ns.polestarTarget(ctx, polestar)
assert(state=="active" and target.x==1012 and target.y==-279 and target.title=="Flight master")
assert(target.kind=="polestar" and target.arrowTexture:find("Polestar",1,true))
destination.next.map = 108
target, state = ns.polestarTarget(ctx, polestar)
assert(not target and state=="transition", "don't point at the final destination on another leg")
destination.next = nil
target, state = ns.polestarTarget(ctx, polestar)
assert(state=="active" and target.title=="Quest objective" and target.x==1050 and target.y==-240)
destination.handedOff = true
target, state = ns.polestarTarget(ctx, polestar)
assert(not target and state=="idle")
target, state = ns.polestarTarget(ctx, {})
assert(not target and state=="missing")

print("Forever Compass optional navigation source tests passed")
