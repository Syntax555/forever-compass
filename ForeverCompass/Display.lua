local addon,ns=...
local pi=math.pi
local gold={.90,.75,.47}
local pale={.85,.83,.76}
local PIXEL="Interface\\Buttons\\WHITE8X8"
local ARROW="Navigation-Tracked-Arrow"
local function color(t,c,a) t:SetVertexColor(c[1],c[2],c[3],a or 1) end
local function tex(f,layer)
    return f:CreateTexture(nil,layer or "ARTWORK")
end
local function label(f,size,c)
    local s=f:CreateFontString(nil,"OVERLAY","GameFontNormal")
    s:SetFont(STANDARD_TEXT_FONT,size,"OUTLINE")
    s:SetTextColor(c[1],c[2],c[3])
    return s
end
local ribbon=CreateFrame("Frame",nil,UIParent)
local arrow=CreateFrame("Frame",nil,UIParent)
ribbon:SetSize(360,65); arrow:SetSize(190,104)
ribbon:SetFrameStrata("MEDIUM"); arrow:SetFrameStrata("MEDIUM")
ribbon:Hide(); arrow:Hide()
local backdrop=tex(ribbon,"BACKGROUND")
backdrop:SetTexture(PIXEL)
backdrop:SetVertexColor(0,0,0,.54)
backdrop:SetPoint("TOPLEFT",ribbon,"TOPLEFT",0,-6)
backdrop:SetPoint("BOTTOMRIGHT",ribbon,"BOTTOMRIGHT",0,6)
local ticks,letters,icons={},{},{}
for i=1,27 do ticks[i]=tex(ribbon); ticks[i]:SetTexture(PIXEL) end
local dirs={"N","NW","W","SW","S","SE","E","NE"}
for i=1,8 do letters[i]=label(ribbon,11,pale); letters[i]:SetText(dirs[i]) end
for i=1,8 do icons[i]=tex(ribbon,"OVERLAY"); icons[i]:Hide() end
local center=tex(ribbon,"OVERLAY")
center:SetTexture(PIXEL);color(center,gold); center:SetSize(2,8);center:SetPoint("TOP",0,-3)
local routeMark=tex(ribbon,"OVERLAY")
local focused=label(ribbon,11,pale)
focused:SetPoint("BOTTOM",ribbon,"TOP",0,2)
local arrowLabel=label(arrow,12,gold)
arrowLabel:SetPoint("BOTTOM",0,6)
local detail=label(arrow,10,pale)
detail:SetPoint("BOTTOM",0,21)
local arrowIcon=tex(arrow)
arrowIcon:SetAtlas(ARROW)
arrowIcon:SetSize(64,64)
arrowIcon:SetPoint("TOP",arrow,"TOP",0,-2)
local lastAngle,lastArrowArt= nil,ARROW
local function aim(angle,target)
    local art=target and (target.arrowTexture or target.arrowAtlas) or ARROW
    if art~=lastArrowArt then
        if target and target.arrowTexture then arrowIcon:SetTexture(art)
        else arrowIcon:SetAtlas(art) end
        arrowIcon:SetRotation(angle)
        lastAngle,lastArrowArt=angle,art
    end
    if angle~=lastAngle then
        arrowIcon:SetRotation(angle)
        lastAngle=angle
    end
    arrowIcon:Show()
end
local function setupFrame(f,xkey,ykey,anchor)
    f:SetMovable(true);f:SetClampedToScreen(true);f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart",function(self) if not ns.db.locked then self:StartMoving() end end)
    f:SetScript("OnDragStop",function(self)
        self:StopMovingOrSizing()
        local x,y=self:GetCenter()
        local ux,uy=UIParent:GetCenter()
        if x and y and ux and uy then
            local factor=self:GetEffectiveScale()/UIParent:GetEffectiveScale()
            ns.db[xkey]=x*factor-ux
            local half=UIParent:GetHeight()/2
            ns.db[ykey]=y*factor-(uy+(anchor=="TOP" and half or -half))
            if self==arrow then ns.db.arrowDetached=true end
            ns.layout()
        end
    end)
end
setupFrame(ribbon,"x","y","TOP")
setupFrame(arrow,"ax","ay","BOTTOM")
function ns.layout()
    local d=ns.db
    ribbon:SetScale(d.scale);arrow:SetScale(d.scale)
    ribbon:SetSize(d.width,65)
    backdrop:SetAlpha(d.background/100)
    backdrop:SetShown(d.background>0)
    ribbon:ClearAllPoints();ribbon:SetPoint("CENTER",UIParent,"TOP",d.x/d.scale,d.y/d.scale)
    arrow:ClearAllPoints()
    if d.arrowDetached then
        arrow:SetPoint("CENTER",UIParent,"BOTTOM",d.ax/d.scale,d.ay/d.scale)
    else
        arrow:SetPoint("TOP",ribbon,"BOTTOM",0,0)
    end
    ribbon:EnableMouse(not d.locked)
    arrow:EnableMouse(not d.locked)
end
local occupiedX,occupiedWidth={},{}
ns.drawnMarkers=0
local de=GetLocale()=="deDE"
local function text(en,ger) return de and ger or en end
local function distanceValue(distance)
    local units=ns.db.units
    return ("%d %s"):format(math.floor(distance*(units=="m" and .9144 or 1)+.5),units)
end
local function place(t,offset,y)
    t:ClearAllPoints();t:SetPoint("CENTER",ribbon,"CENTER",offset,y)
end
local atlases={}
local function applyArt(texture,source)
    if type(source.atlas)=="string" then
        local valid=atlases[source.atlas]
        if valid==nil then
            local ok,info=pcall(function()
                return not C_Texture or not C_Texture.GetAtlasInfo or C_Texture.GetAtlasInfo(source.atlas)
            end)
            valid=ok and info~=nil and info~=false
            atlases[source.atlas]=valid
        end
        if valid then
            local ok,applied=pcall(texture.SetAtlas,texture,source.atlas,false)
            if ok and applied~=false then return true end
        end
    end
    if (type(source.texture)=="string" and source.texture~="") or
        (ns.number(source.texture) and source.texture>0) then
        local ok,applied=pcall(texture.SetTexture,texture,source.texture)
        return ok and applied~=false
    end
    return false
end

local function drawRibbon(ctx,target)
    local w=ns.db.width
    local projection=w*.9
    local step=pi/24
    local index=math.floor(ctx.facing/step)
    for i,t in ipairs(ticks) do
        local n=index+i-14
        local x=ns.offset(n*step,ctx.facing,projection)
        local a=ns.clamp((1-math.abs(x)/(w/2))*3,0,1)
        local major=n%6==0
        t:SetSize(major and 1.5 or 1,major and 10 or 5)
        color(t,pale,a*.8);place(t,x,-2)
        t:SetShown(math.abs(x)<=w/2)
    end
    for i,l in ipairs(letters) do
        local x=ns.offset((i-1)*pi/4,ctx.facing,projection)
        l:SetAlpha(ns.clamp((1-math.abs(x)/(w/2))*3,0,1))
        place(l,x,15);l:SetShown(math.abs(x)<w/2)
    end
    local occupied=0
    routeMark:Hide()
    if target then
        local angle=ns.delta(ns.bearing(ctx.x,ctx.y,target.x,target.y),ctx.facing)
        local x=ns.clamp(-angle*projection/pi,-w/2+10,w/2-10)
        routeMark:SetTexCoord(0,1,0,1)
        if not applyArt(routeMark,target) then routeMark:SetAtlas(ARROW) end
        routeMark:SetRotation(target.atlas and 0 or angle)
        routeMark:SetSize(18,18)
        place(routeMark,x,-18)
        routeMark:Show()
        occupied=1
        occupiedX[1],occupiedWidth[1]=x,18
    end

    local n,best,bestAngle,bestDistance=0,nil,14*pi/180,nil
    for _,m in ipairs(ns.markers) do
        if n==#icons then break end
        local distance=ns.distance(ctx.x,ctx.y,m.x,m.y)
        local angle=ns.delta(ns.bearing(ctx.x,ctx.y,m.x,m.y),ctx.facing)
        local x=-angle*projection/pi
        local near=1-ns.clamp(distance/ns.db.radius,0,1)
        local size=(11+10*near)*ns.db.iconScale/100
        if distance>=2 and near>0 and math.abs(x)+size/2<w/2 then
            local free,hideRouteMark=true,false
            for i=1,occupied do
                if math.abs(x-occupiedX[i])<(size+occupiedWidth[i])/2+3 then
                    if i==1 and target and ns.db.arrow and m.precision=="questie" then
                        -- The larger navigation arrow still guides. Keep the quest point at its true bearing.
                        hideRouteMark=true
                    else
                        free=false
                        break
                    end
                end
            end
            if free then
                local t=icons[n+1]
                t:SetTexCoord(0,1,0,1)
                if applyArt(t,m) then
                    if hideRouteMark then routeMark:Hide() end
                    n=n+1
                    occupied=occupied+1
                    occupiedX[occupied],occupiedWidth[occupied]=x,size
                    if m.coords then t:SetTexCoord(unpack(m.coords)) end
                    t:SetVertexColor(m.r or 1,m.g or 1,m.b or 1,1)
                    local fade=(.35+.65*near)*ns.clamp(near*20,0,1)
                    t:SetSize(size,size)
                    t:SetAlpha(m.alpha*fade*ns.clamp((w/2-math.abs(x))/25,0,1))
                    place(t,x,-18)
                    t:Show()
                    if m.title and math.abs(angle)<bestAngle then
                        best,bestAngle,bestDistance=m,math.abs(angle),distance
                    end
                end
            end
        end
    end
    for i=n+1,#icons do icons[i]:Hide() end
    ns.drawnMarkers=n
    focused:SetShown(best~=nil)
    if best then
        local where=best.precision=="questie" and (" · "..text("Questie point","Questie-Punkt")) or ""
        if best.mapX and best.mapY then where=where..(" · %.2f, %.2f"):format(best.mapX*100,best.mapY*100) end
        focused:SetText(best.title.." · "..distanceValue(bestDistance)..where)
    end
end
local cues={
    jump=text("Jump ahead","Sprung voraus"),
    fall=text("Drop ahead","Abstieg voraus"),
    lift=text("Lift ahead","Aufzug voraus"),
}
local function routeLabel(t)
    if t.kind=="waypoint" then return text("Direct waypoint","Direkter Wegpunkt") end
    if t.kind=="ride" then return text("Board transport","Zum Transport") end
    return t.title or cues[t.cue] or text("Next route point","Nächster Routenpunkt")
end
local function distanceLabel(t)
    local distance=distanceValue(t.distance)
    return t.total and (distance.." / "..distanceValue(t.total)) or distance
end
local function drawArrow(ctx,t,state,source)
    if not ns.db.arrow then arrow:Hide();return end
    if t then
        aim(ns.delta(ns.bearing(ctx.x,ctx.y,t.x,t.y),ctx.facing),t)
        detail:SetText(routeLabel(t))
        arrowLabel:SetText(distanceLabel(t))
        arrow:Show()
    elseif state=="transport" or state=="transition" then
        arrowIcon:Hide()
        detail:SetText(source or text("Navigation","Navigation"));arrowLabel:SetText(text("Travel / transition","Transport / Übergang"));arrow:Show()
    elseif ns.demo or not ns.db.locked then
        aim(0);detail:SetText(ns.demo and text("Preview","Vorschau") or text("Drag to move","Zum Verschieben ziehen"));arrowLabel:SetText("");arrow:Show()
    else arrow:Hide() end
end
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
            ribbon:Hide()
            arrow:Hide()
            ns.drawnMarkers=0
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
        ribbon:Show()
        drawRibbon(ctx,target)
        drawArrow(ctx,target,state,routeSource)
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
        ribbon:Hide()
        arrow:Hide()
        ns.markers=empty
        ns.drawnMarkers=0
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
