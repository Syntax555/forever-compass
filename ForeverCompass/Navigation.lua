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

local sources={
    {"ShortestPathForever", function(ctx)
        local spf=_G.ShortestPathForever
        return ns.spfTarget(ctx,type(spf)=="table" and spf.API)
    end},
    {"PathLab", function(ctx) return ns.pathTarget(ctx,_G.PathlabAPI) end},
    {"Polestar", function(ctx)
        local polestar=_G.Polestar
        local nav=type(polestar)=="table" and polestar.Nav
        return ns.polestarTarget(ctx,type(nav)=="table" and nav.API)
    end},
}
local blocking={waiting=true,transition=true,transport=true,cast=true,loading=true}

function ns.navigation(ctx)
    for _,source in ipairs(sources) do
        local id,read=source[1],source[2]
        if ns.sourceOn(id) then
            local ok,target,state=pcall(read,ctx)
            ns.status[id]=ok and state or "unavailable"
            if ok and target then return target,state,id end
            if ok and blocking[state] then return nil,state,id end
        else
            ns.status[id]="disabled"
            if id=="ShortestPathForever" then ns.releaseSPF() end
        end
    end
    if not ns.sourceOn("Blizzard") then return end
    local ok, p = pcall(waypoint)
    if ok and p and p.map == ctx.map then
        p.distance = ns.distance(ctx.x, ctx.y, p.x, p.y)
        if p.distance >= arrivalRadius then
            p.kind = "waypoint"
            p.atlas = "Waypoint-MapPin-Tracked"
            return p, "active", "Blizzard"
        end
    end
end
