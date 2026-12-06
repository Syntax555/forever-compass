local _, ns = ...
local pi = math.pi
ns.defaults = { enabled=true, exploration=true, arrow=true, locked=true, radius=250,
    width=360, scale=1, iconScale=100, background=0, x=0, y=-95, ax=0, ay=175, arrowDetached=false, units="yd", sources={} }
function ns.safe(v)
    if canaccessvalue then return canaccessvalue(v) end
    return not issecretvalue or not issecretvalue(v)
end
function ns.number(v)
    return ns.safe(v) and type(v)=="number" and v==v and math.abs(v)<math.huge
end
function ns.clamp(v,lo,hi) return math.max(lo,math.min(hi,v)) end
function ns.delta(a,b) return (a-b+pi)%(2*pi)-pi end
function ns.offset(a,b,width) return -ns.delta(a,b)*width/pi end
function ns.distance(x,y,a,b) return math.sqrt((x-a)^2+(y-b)^2) end
function ns.bearing(x,y,a,b) return math.atan2(b-y,a-x) end
function ns.position()
    local facing=GetPlayerFacing()
    if not ns.number(facing) then return end
    local x,y,_,map=UnitPosition("player")
    if ns.number(x) and ns.number(y) and ns.number(map) then
        return {x=x,y=y,map=map,facing=facing}
    end
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return end
    local uiMapID=C_Map.GetBestMapForUnit("player")
    if not ns.number(uiMapID) then return end
    local pos=C_Map.GetPlayerMapPosition(uiMapID,"player")
    if not ns.safe(pos) or not pos then return end
    local mapX,mapY=pos:GetXY()
    local player=ns.worldPoint(uiMapID,mapX,mapY)
    if player then player.facing=facing;return player end
end
function ns.worldPoint(map,x,y)
    if not (ns.number(map) and ns.number(x) and ns.number(y) and x>=0 and x<=1 and y>=0 and y<=1) then return end
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return end
    local ok,world,vec=pcall(C_Map.GetWorldPosFromMapPos,map,CreateVector2D(x,y))
    if not ok or not ns.number(world) or not ns.safe(vec) or not vec then return end
    local wx,wy=vec:GetXY()
    if ns.number(wx) and ns.number(wy) then return {map=world,x=wx,y=wy} end
end
function ns.sourceOn(id)
    return ns.db and ns.db.sources[id]~=false
end
function ns.loadDB()
    local db=type(ForeverCompassDB)=="table" and ForeverCompassDB or {}
    if db.arrowDetached==nil then
        db.arrowDetached=(ns.number(db.ax) and db.ax~=ns.defaults.ax)
            or (ns.number(db.ay) and db.ay~=ns.defaults.ay)
    end
    for k,v in pairs(ns.defaults) do
        if k~="sources" and type(db[k])~=type(v) then db[k]=v end
    end
    if type(db.sources)~="table" then db.sources={} end
    if db.units~="m" then db.units="yd" end
    db.radius=ns.clamp(db.radius,25,1000)
    db.width=ns.clamp(db.width,240,600)
    db.scale=ns.clamp(db.scale,0.6,1.8)
    db.iconScale=ns.number(db.iconScale) and ns.clamp(db.iconScale,50,150) or ns.defaults.iconScale
    db.background=ns.number(db.background) and ns.clamp(db.background,0,100) or ns.defaults.background
    ForeverCompassDB=db
    ns.db=db
end
function ns.print(s) print("|cffe5c78bForever Compass:|r "..s) end
