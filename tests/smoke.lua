-- Run from repository root with Lua 5.1: lua5.1 tests/smoke.lua
local ns={}
assert(loadfile("ForeverCompass/Core.lua"))("ForeverCompass",ns)
assert(loadfile("ForeverCompass/Providers.lua"))("ForeverCompass",ns)
ns.loadDB()
assert(math.abs(ns.delta(2*math.pi-.1,.1)+.2)<1e-8)
assert(ns.offset(math.pi/4,0,360)<0)
assert(ns.offset(-math.pi/4,0,360)>0)
local ctx={map=1,x=0,y=0,facing=0}
local route={{map=1,kind="walk",points={{x=0,y=0},{x=2,y=0},{x=20,y=0},{x=20,y=30}}}}
local api={HasRoute=function() return true,50 end,GetRoute=function() return route end}
local target,state=ns.pathTarget(ctx,api)
assert(state=="active" and target.x==20 and target.y==0 and target.total==50)
route[1].map=2
target,state=ns.pathTarget(ctx,api)
assert(not target and state=="transition")
route[1].map=1;route[1].kind="ride"
target,state=ns.pathTarget(ctx,api)
assert(not target and state=="transport")
api.HasRoute=function() return false end
target,state=ns.pathTarget(ctx,api)
assert(not target and state=="idle")
local p={id="a",x=20,y=0,map=1,alpha=.5}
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
assert(loadfile("ForeverCompass/Display.lua")) -- syntax only, requires game UI to run
print("Forever Compass smoke tests passed")
