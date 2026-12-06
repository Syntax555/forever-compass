local addon,ns=...

local READ_EVERY,IDLE_POLL=.25,.10
local driver=CreateFrame("Frame")
local ticker,updating
local elapsedSincePaint,still=0,0
local nextRead,changed=0,true
local target,state,routeSource,lastRevision
local px,py,pmap,facing,lastMarkers
local empty={}
local preview={x=0,y=0,map=0,facing=0}

local function sameTarget(a,b)
    if a==b then return true end
    if not a or not b then return false end
    return a.x==b.x and a.y==b.y and a.map==b.map and a.kind==b.kind and a.cue==b.cue
        and a.title==b.title and a.total==b.total and a.atlas==b.atlas and a.texture==b.texture
        and a.arrowAtlas==b.arrowAtlas and a.arrowTexture==b.arrowTexture
end

local function sample()
    local ctx=ns.demo and preview or ns.position()
    if not ctx then
        if pmap~=nil or changed then
            ns.hideDisplay()
            ns.markers=empty
            changed=false
        end
        pmap,target,state,routeSource=nil,nil,nil,nil
        nextRead=0
        return false
    end
    local now=GetTime()
    local moved=ctx.x~=px or ctx.y~=py or ctx.map~=pmap or ctx.facing~=facing
    if ns.demo then
        target,state,routeSource,ns.markers=nil,nil,nil,empty
    elseif now>=nextRead or pmap~=ctx.map or lastRevision~=ns.markerRevision then
        nextRead,lastRevision=now+READ_EVERY,ns.markerRevision
        local nextTarget,nextState,nextSource=ns.navigation(ctx)
        changed=changed or not sameTarget(target,nextTarget) or state~=nextState or routeSource~=nextSource
        target,state,routeSource=nextTarget,nextState,nextSource
        if ns.db.exploration then ns.collect(ctx) else ns.markers=empty end
    end
    if moved or changed or lastMarkers~=ns.markers then
        px,py,pmap,facing=ctx.x,ctx.y,ctx.map,ctx.facing
        lastMarkers,changed=ns.markers,false
        if target then target.distance=ns.distance(ctx.x,ctx.y,target.x,target.y) end
        ns.paint(ctx,target,state,routeSource)
    end
    return moved
end

local function sleep()
    updating=false
    driver:SetScript("OnUpdate",nil)
end

local function update(_,elapsed)
    elapsedSincePaint=elapsedSincePaint+elapsed
    if elapsedSincePaint<.05 then return end
    still=sample() and 0 or still+elapsedSincePaint
    elapsedSincePaint=0
    if still>=.15 then sleep() end
end

local function wake()
    if not ns.db or not ns.db.enabled or ns.demo then return end
    still=0
    if not updating then
        updating=true
        elapsedSincePaint=0
        driver:SetScript("OnUpdate",update)
    end
end

local function poll()
    if not updating and sample() then wake() end
end

function ns.applyDisplay()
    ns.layout()
    changed,nextRead=true,0
    if ticker then ticker:Cancel();ticker=nil end
    sleep()
    if ns.demo or not ns.db.enabled then ns.releaseSPF() end
    if ns.db.enabled then
        sample()
        if not ns.demo then ticker=C_Timer.NewTicker(IDLE_POLL,poll) end
    else
        ns.hideDisplay()
        ns.markers=empty
    end
end

driver:RegisterEvent("ADDON_LOADED")
driver:RegisterEvent("PLAYER_ENTERING_WORLD")
driver:RegisterEvent("ZONE_CHANGED_NEW_AREA")
driver:RegisterEvent("ZONE_CHANGED_INDOORS")
driver:RegisterEvent("PLAYER_STARTED_MOVING")
driver:RegisterEvent("PLAYER_STARTED_TURNING")
driver:RegisterEvent("USER_WAYPOINT_UPDATED")
driver:SetScript("OnEvent",function(_,event,name)
    if event=="ADDON_LOADED" and name==addon then
        ns.loadDB()
        ns.installCommands()
        ns.applyDisplay()
    elseif ns.db then
        if event~="PLAYER_STARTED_MOVING" and event~="PLAYER_STARTED_TURNING" then nextRead=0 end
        wake()
    end
end)
