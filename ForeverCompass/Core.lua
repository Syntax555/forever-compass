local _, ns = ...
local pi = math.pi
ns.defaults = { enabled=true, exploration=true, arrow=true, locked=true, radius=250,
    width=360, scale=1, background=0, x=0, y=-95, ax=0, ay=175, arrowDetached=false, units="yd", sources={} }
ns.providers, ns.status, ns.markers = {}, {}, {}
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
function ns.register(id,read)
    assert(type(id)=="string" and id~="" and type(read)=="function","Invalid marker provider")
    ns.providers[id]=read
end
-- External providers own their filtering. No saved marker database.
ForeverCompassAPI = {
    version=1,
    RegisterProvider=function(id,read) ns.register(id,read) end,
    UnregisterProvider=function(id) ns.providers[id]=nil; ns.status[id]=nil; ns.markers={} end,
    IsSourceEnabled=function(id) return ns.sourceOn(id) end,
}
function ns.collect(ctx)
    local result,seen={},{}
    local function add(id,p)
        if not ns.safe(p) or type(p)~="table" then return end
        local x,y,map=p.x,p.y,p.map
        if not (ns.number(x) and ns.number(y) and ns.number(map)) or map~=ctx.map then return end
        if not ns.safe(p.alpha) or (p.alpha~=nil and not ns.number(p.alpha)) then return end
        local alpha=p.alpha or 1
        if alpha<=0 or #result>=256 then return end
        local d=ns.distance(ctx.x,ctx.y,x,y)
        if d<2 or d>ns.db.radius then return end
        if not ns.safe(p.source) or not ns.safe(p.id) then return end
        local source=type(p.source)=="string" and p.source or id
        if not ns.sourceOn(source) then return end
        local key=source..":"..tostring(p.id or (x..":"..y))
        if seen[key] then return end
        seen[key]=true
        local copy={x=x,y=y,map=map,key=key,distance=d,alpha=ns.clamp(alpha,0,1)}
        for _,k in ipairs({"atlas","texture","r","g","b"}) do
            if ns.safe(p[k]) then copy[k]=p[k] end
        end
        if ns.safe(p.coords) and type(p.coords)=="table" and (#p.coords==4 or #p.coords==8) then
            local coords={}
            for i=1,#p.coords do
                if not ns.number(p.coords[i]) then coords=nil;break end
                coords[i]=p.coords[i]
            end
            copy.coords=coords
        end
        result[#result+1]=copy
    end
    for id,read in pairs(ns.providers) do
        if ns.sourceOn(id) then
            local ok,state=pcall(read,ctx,function(p) add(id,p) end)
            ns.status[id]=ok and (state or "ready") or "error (provider skipped)"
        else ns.status[id]="disabled" end
    end
    table.sort(result,function(a,b)
        if a.distance==b.distance then return a.key<b.key end
        return a.distance<b.distance
    end)
    ns.markers=result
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
    db.background=ns.number(db.background) and ns.clamp(db.background,0,100) or ns.defaults.background
    ForeverCompassDB=db
    ns.db=db
end
function ns.print(s) print("|cffe5c78bForever Compass:|r "..s) end
