local _,ns=...
local function pointOK(p)
    return ns.safe(p) and type(p)=="table" and ns.number(p.x) and ns.number(p.y)
end
-- The first leg starts at the player (PathLab public API contract).
-- Never replace its routing decisions with a straight line to the destination.
function ns.pathTarget(ctx,api)
    if not api or type(api.HasRoute)~="function" or type(api.GetRoute)~="function" then return nil,"missing" end
    local active,total=api.HasRoute()
    if not ns.safe(active) or not active then return nil,"idle" end
    local legs=api.GetRoute()
    if not ns.safe(legs) or type(legs)~="table" then return nil,"waiting" end
    local leg=legs[1]
    if not ns.safe(leg) or type(leg)~="table" or not ns.number(leg.map) or leg.map~=ctx.map then return nil,"transition" end
    local points=leg.points
    if not ns.safe(points) or type(points)~="table" then return nil,"waiting" end
    local chosen,kind
    if not ns.safe(leg.kind) then return nil,"waiting" end
    if leg.kind=="ride" then
        local p=points[1]
        if pointOK(p) and ns.distance(ctx.x,ctx.y,p.x,p.y)>7 then chosen,kind=p,"ride"
        else return nil,"transport" end
    else
        local last
        for i=1,math.min(#points,2048) do
            local p=points[i]
            if pointOK(p) then
                last=p
                if ns.distance(ctx.x,ctx.y,p.x,p.y)>7 then chosen=p; break end
            end
        end
        chosen=chosen or last
        kind="walk"
    end
    if not chosen then return nil,"waiting" end
    local d=ns.distance(ctx.x,ctx.y,chosen.x,chosen.y)
    if d<2 then return nil,"arrived" end
    return {map=ctx.map,x=chosen.x,y=chosen.y,distance=d,total=ns.number(total) and total or nil,kind=kind},"active"
end
local function waypoint()
    if not C_Map or not C_Map.GetUserWaypoint then return end
    local p=C_Map.GetUserWaypoint()
    if not ns.safe(p) or not p or not ns.safe(p.position) or not p.position then return end
    local x,y=p.position:GetXY()
    return ns.worldPoint(p.uiMapID,x,y)
end
function ns.navigation(ctx)
    if ns.sourceOn("PathLab") then
        local ok,target,state=pcall(ns.pathTarget,ctx,_G.PathlabAPI)
        ns.status.PathLab=ok and state or "error"
        if ok and target then return target end
        -- Do not silently substitute a direct waypoint for an active route.
        if not ok or (state~="idle" and state~="missing") then return nil,state end
    else ns.status.PathLab="disabled" end
    if not ns.sourceOn("Blizzard") then return end
    local ok,p=pcall(waypoint)
    if ok and p and p.map==ctx.map then
        p.distance=ns.distance(ctx.x,ctx.y,p.x,p.y)
        if p.distance>=2 then p.kind="waypoint";return p end
    end
end
local function ownerName(ref)
    if not ns.safe(ref) then return "HBD" end
    local name=type(ref)=="string" and ref or nil
    if type(ref)=="table" and ns.safe(ref.name) and type(ref.name)=="string" then name=ref.name end
    if not name then return "HBD" end
    local lower=name:lower()
    for _,pair in ipairs({{"handynotes","HandyNotes"},{"rarescanner","RareScanner"},{"gatherlite","GatherLite"},{"tomtom","TomTom"},{"questie","Questie"}}) do
        if lower:find(pair[1],1,true) then return pair[2] end
    end
    return "HBD:"..name
end
-- Snapshot only currently visible minimap pins; never reparent or modify a source.
local function readIcon(pin)
    if not pin:IsVisible() then return end
    local fade=pin:GetEffectiveAlpha()
    if not ns.number(fade) or fade<=0 then return end
    local chosen
    for _,r in ipairs({pin:GetRegions()}) do
        if r:IsObjectType("Texture") and r:IsVisible() then
            local a=r:GetAlpha()
            if ns.number(a) and not (r.IsIgnoringParentAlpha and r:IsIgnoringParentAlpha()) then a=a*fade end
            local red,green,blue,vertex=r:GetVertexColor()
            if ns.number(a) and ns.number(red) and ns.number(green) and ns.number(blue) and ns.number(vertex) and a*vertex>0 then
                local atlas=r.GetAtlas and r:GetAtlas()
                local texture=r:GetTexture()
                if ns.safe(atlas) and ns.safe(texture) and (type(atlas)=="string" or type(texture)=="string" or ns.number(texture)) then
                    -- Composite pins are deliberately omitted until an adapter is verified.
                    if chosen then return end
                    local coords={r:GetTexCoord()}
                    for _,v in ipairs(coords) do if not ns.number(v) then return end end
                    chosen={atlas=atlas,texture=texture,coords=coords,r=red,g=green,b=blue,alpha=math.min(1,a*vertex)}
                end
            end
        end
    end
    return chosen
end
local function scan(pins,ctx,emit,fixed)
    if not pins or type(pins.activeMinimapPins)~="table" then return "unavailable" end
    local owners={}
    if not fixed and type(pins.minimapPinRegistry)=="table" then
        for ref,frames in pairs(pins.minimapPinRegistry) do
            if type(frames)=="table" then
                local name=ownerName(ref)
                for pin in pairs(frames) do owners[pin]=name end
            end
        end
    end
    local count=0
    for pin,data in pairs(pins.activeMinimapPins) do
        local source=fixed or owners[pin] or "HBD"
        if ns.sourceOn(source) and ns.safe(data) and type(data)=="table" and ns.number(data.instanceID) and data.instanceID==ctx.map and pointOK(data)
            and ns.distance(ctx.x,ctx.y,data.x,data.y)<=ns.db.radius then
            local ok,icon=pcall(readIcon,pin)
            if ok and icon then
                icon.source,icon.map,icon.x,icon.y,icon.id=source,data.instanceID,data.x,data.y,tostring(pin)
                emit(icon)
                count=count+1
            end
        end
    end
    return "visible pins: "..count
end
ns.register("HBD",function(ctx,emit)
    if not LibStub then return "not installed" end
    local pins=LibStub("HereBeDragons-Pins-2.0",true)
    return scan(pins,ctx,emit)
end)
ns.register("Questie",function(ctx,emit)
    if not QuestieLoader or type(QuestieLoader.ImportModule)~="function" then return "not installed / no private API" end
    return scan(QuestieLoader:ImportModule("HBDPins"),ctx,emit,"Questie")
end)
