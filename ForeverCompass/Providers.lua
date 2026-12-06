local _,ns=...
local function pointOK(p)
    return ns.safe(p) and type(p)=="table" and ns.number(p.x) and ns.number(p.y)
end
local actionMarks = {
    {"lifts", "lift"},
    {"falls", "fall"},
    {"jumps", "jump"},
}
local arrivalRadius = 2

local function legState(leg, map)
    if not ns.safe(leg) or type(leg) ~= "table" or not ns.number(leg.map) then
        return "waiting"
    end
    if leg.map ~= map then return "transition" end
    if not ns.safe(leg.kind) then return "waiting" end
    if leg.kind == "ride" then return "transport" end
    return leg.kind == "walk" and "walk" or "waiting"
end

local function actionAt(leg, point)
    for _, action in ipairs(actionMarks) do
        local marks = leg[action[1]]
        if ns.safe(marks) and type(marks) == "table" then
            for _, mark in ipairs(marks) do
                if pointOK(mark) and mark.x == point.x and mark.y == point.y then return action[2] end
            end
        end
    end
end

function ns.pathTarget(ctx, api)
    if not ns.safe(api) or type(api) ~= "table"
        or type(api.HasRoute) ~= "function" or type(api.GetRoute) ~= "function" then
        return nil, "missing"
    end
    local active, remaining = api.HasRoute()
    if not ns.safe(active) or type(active) ~= "boolean" then return nil, "waiting" end

    local legs = api.GetRoute()
    if not ns.safe(legs) then return nil, "waiting" end
    if legs == nil then return nil, active and "waiting" or "idle" end
    if type(legs) ~= "table" then return nil, "waiting" end
    local leg = legs[1]
    local state = legState(leg, ctx.map)
    if state ~= "walk" then return nil, state end
    -- PathLab can retain an itinerary during transport or while replacing a stale line.
    if not active then return nil, "waiting" end

    local points = leg.points
    if not ns.safe(points) or type(points) ~= "table" or #points < 2 then return nil, "waiting" end
    -- PathLab prepends the player's projection onto the line, then its already ordered points ahead.
    -- A small radius avoids bouncing on a reached point without cutting across a nearby bend.
    local valid = false
    for i = 2, #points do
        local p = points[i]
        if pointOK(p) then
            valid = true
            local distance = ns.distance(ctx.x, ctx.y, p.x, p.y)
            if distance > arrivalRadius then
                return {
                    map = ctx.map, x = p.x, y = p.y, distance = distance,
                    total = ns.number(remaining) and remaining >= 0 and remaining or nil,
                    kind = "walk", cue = actionAt(leg, p),
                }, "active"
            end
        end
    end
    if not valid then return nil, "waiting" end
    local following = legs[2]
    if not ns.safe(following) then return nil, "waiting" end
    if following == nil then return nil, "arrived" end
    local nextState = legState(following, ctx.map)
    return nil, nextState == "walk" and "waiting" or nextState
end

local function waypoint()
    if not C_Map or not C_Map.GetUserWaypoint then return end
    local p = C_Map.GetUserWaypoint()
    if not ns.safe(p) or type(p) ~= "table" then return end
    local position = p.position
    if not ns.safe(position) or not position then return end
    if type(position.GetXY) == "function" then
        local x, y = position:GetXY()
        return ns.worldPoint(p.uiMapID, x, y)
    end
    return ns.worldPoint(p.uiMapID, position.x, position.y)
end

function ns.navigation(ctx)
    if ns.sourceOn("PathLab") then
        local ok, target, state = pcall(ns.pathTarget, ctx, _G.PathlabAPI)
        ns.status.PathLab = ok and state or "error"
        if not ok then return nil, "error" end
        if target then return target, state end
        if state ~= "idle" and state ~= "missing" then return nil, state end
    else
        ns.status.PathLab = "disabled"
    end
    if not ns.sourceOn("Blizzard") then return end
    local ok, p = pcall(waypoint)
    if ok and p and p.map == ctx.map then
        p.distance = ns.distance(ctx.x, ctx.y, p.x, p.y)
        if p.distance >= arrivalRadius then
            p.kind = "waypoint"
            return p, "active"
        end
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
