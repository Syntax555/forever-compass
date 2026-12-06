local _, ns = ...

-- Both navigation APIs publish a UI map and fractions. Only compare world
-- instances after projecting the source's exact point.
local function worldTarget(ctx, point)
    if not ns.safe(point) or type(point) ~= "table" then return nil, "unavailable" end
    local world = ns.worldPoint(point.map, point.x, point.y)
    if not world then return nil, "unavailable" end
    if world.map ~= ctx.map then return nil, "transition" end
    world.distance = ns.distance(ctx.x, ctx.y, world.x, world.y)
    if ns.number(point.z) then world.z = point.z end
    if ns.safe(point.title) and type(point.title) == "string" then world.title = point.title end
    return world, "active"
end

local observedAPI, unsubscribe, subscribed, dirty, guidancePoint, guidanceReason

function ns.releaseSPF()
    if unsubscribe then pcall(unsubscribe) end
    observedAPI,unsubscribe,subscribed,dirty,guidancePoint,guidanceReason=nil,nil,nil,nil,nil,nil
end

local function readGuidance(api)
    -- Guidance makes fresh copies of the walk's bends. Source notifications
    -- let us reread only when its active guidance changes.
    if observedAPI ~= api then
        ns.releaseSPF()
        observedAPI, unsubscribe, subscribed, dirty = api, nil, false, true
        if type(api.Subscribe) == "function" then
            local ok, stop = pcall(api.Subscribe, function(changes)
                if changes.guidance or changes.active or changes.started or changes.ended then dirty = true end
            end)
            if ok and type(stop) == "function" then unsubscribe, subscribed = stop, true end
        end
    end
    if not subscribed or dirty or guidanceReason == "loading" then
        local guide, reason = api.Guidance()
        guidancePoint = ns.safe(guide) and type(guide) == "table" and guide.point or nil
        guidanceReason = ns.safe(reason) and type(reason) == "string" and reason or "unavailable"
        dirty = false
    end
    return guidancePoint, guidanceReason
end

function ns.spfTarget(ctx, api)
    if not ns.safe(api) or type(api) ~= "table" or api.version ~= 2 or type(api.Guidance) ~= "function" then
        if observedAPI then ns.releaseSPF() end
        return nil, "missing"
    end
    local point, reason = readGuidance(api)
    if not ns.safe(point) or not point then
        if reason == "none" or reason == "disabled" then return nil, "idle" end
        return nil, reason
    end
    local target, state = worldTarget(ctx, point)
    if target then
        target.kind = "spf"
        -- This is the client atlas Shortest Path uses on its own guidance arrow.
        target.arrowAtlas = "Navigation-Tracked-Arrow"
    end
    return target, state
end

function ns.polestarTarget(ctx, api)
    if not ns.safe(api) or type(api) ~= "table" or api.version ~= 1 or type(api.Target) ~= "function" then
        return nil, "missing"
    end
    local point = api.Target()
    if not ns.safe(point) then return nil, "unavailable" end
    if point == nil then return nil, "idle" end
    if type(point) ~= "table" or not ns.safe(point.handedOff) or not ns.safe(point.next) then
        return nil, "unavailable"
    end
    if point.handedOff then return nil, "idle" end

    -- Polestar publishes a transport stop or destination, not a walk bend.
    local target, state = worldTarget(ctx, point.next or point)
    if target then
        target.kind = "polestar"
        target.arrowTexture = "Interface\\AddOns\\Polestar\\Media\\Nav\\arrow"
    end
    return target, state
end
