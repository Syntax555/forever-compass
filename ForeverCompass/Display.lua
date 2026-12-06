local addon,ns=...
local pi=math.pi
local gold={.90,.75,.47}
local pale={.85,.83,.76}
local media="Interface\\AddOns\\"..addon.."\\Media\\"
local function color(t,c,a) t:SetColorTexture(c[1],c[2],c[3],a or 1) end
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
backdrop:SetTexture(media.."RibbonFade")
backdrop:SetPoint("TOPLEFT",ribbon,"TOPLEFT",0,-6)
backdrop:SetPoint("BOTTOMRIGHT",ribbon,"BOTTOMRIGHT",0,6)
local ticks,letters,icons={},{},{}
for i=1,27 do ticks[i]=tex(ribbon) end
for i=1,8 do letters[i]=label(ribbon,11,pale) end
for i=1,8 do icons[i]=tex(ribbon,"OVERLAY"); icons[i]:Hide() end
local center=tex(ribbon,"OVERLAY")
color(center,gold); center:SetSize(2,8);center:SetPoint("TOP",0,-3)
local routeMark=tex(ribbon,"OVERLAY")
color(routeMark,gold);routeMark:SetSize(7,12)
local arrowLabel=label(arrow,12,gold)
arrowLabel:SetPoint("BOTTOM",0,6)
local detail=label(arrow,10,pale)
detail:SetPoint("BOTTOM",0,21)
local arrowIcon=tex(arrow)
arrowIcon:SetTexture(media.."NavigationArrow")
arrowIcon:SetSize(64,64)
arrowIcon:SetPoint("TOP",arrow,"TOP",0,-2)
local lastAngle
local function aim(angle)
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
local dirs={"N","NW","W","SW","S","SE","E","NE"}
local occupiedX,occupiedWidth={},{}
local drawnMarkers=0
local function place(t,offset,y)
    t:ClearAllPoints();t:SetPoint("CENTER",ribbon,"CENTER",offset,y)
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
        l:SetText(dirs[i]);l:SetAlpha(ns.clamp((1-math.abs(x)/(w/2))*3,0,1))
        place(l,x,15);l:SetShown(math.abs(x)<w/2)
    end
    local occupied=0
    if target then
        local x=ns.clamp(ns.offset(ns.bearing(ctx.x,ctx.y,target.x,target.y),ctx.facing,projection),-w/2+8,w/2-8)
        place(routeMark,x,-18);routeMark:Show()
        occupied=1
        occupiedX[1],occupiedWidth[1]=x,7
    else routeMark:Hide() end
    local n=0
    for _,m in ipairs(ns.markers) do
        if n==#icons then break end
        local x=ns.offset(ns.bearing(ctx.x,ctx.y,m.x,m.y),ctx.facing,projection)
        local near=1-ns.clamp(m.distance/ns.db.radius,0,1)
        local size=11+10*near
        if near>0 and math.abs(x)+size/2<w/2 then
            local free=true
            for i=1,occupied do
                if math.abs(x-occupiedX[i])<(size+occupiedWidth[i])/2+3 then free=false;break end
            end
            if free then
                n=n+1
                occupied=occupied+1
                occupiedX[occupied],occupiedWidth[occupied]=x,size
                local t=icons[n]
                t:SetTexture(nil);t:SetTexCoord(0,1,0,1);t:SetVertexColor(1,1,1,1)
                local ok=false
                if type(m.atlas)=="string" then ok=pcall(t.SetAtlas,t,m.atlas,false) end
                if not ok and (type(m.texture)=="string" or ns.number(m.texture)) then
                    ok=pcall(t.SetTexture,t,m.texture)
                end
                if not ok then t:SetColorTexture(.9,.76,.44,1) end
                if type(m.coords)=="table" and (#m.coords==4 or #m.coords==8) then
                    pcall(t.SetTexCoord,t,unpack(m.coords))
                end
                t:SetVertexColor(ns.number(m.r) and m.r or 1,ns.number(m.g) and m.g or 1,ns.number(m.b) and m.b or 1,1)
                local fade=(.35+.65*near)*ns.clamp(near*20,0,1)
                t:SetSize(size,size);t:SetAlpha(m.alpha*fade*ns.clamp((w/2-math.abs(x))/25,0,1))
                place(t,x,-18);t:Show()
            end
        end
    end
    for i=n+1,#icons do icons[i]:Hide() end
    drawnMarkers=n
end
local de=GetLocale()=="deDE"
local function text(en,ger) return de and ger or en end
local cues={
    jump=text("Jump ahead","Sprung voraus"),
    fall=text("Drop ahead","Abstieg voraus"),
    lift=text("Lift ahead","Aufzug voraus"),
}
local function routeLabel(t)
    if t.kind=="waypoint" then return text("Direct waypoint","Direkter Wegpunkt") end
    if t.kind=="ride" then return text("Board transport","Zum Transport") end
    return cues[t.cue] or text("Next route point","Nächster Routenpunkt")
end
local function distanceLabel(t)
    local units=ns.db.units
    local factor=units=="m" and .9144 or 1
    local distance=("%d %s"):format(math.floor(t.distance*factor+.5),units)
    if t.total then
        return distance..(" / %d %s"):format(math.floor(t.total*factor+.5),units)
    end
    return distance
end
local function drawArrow(ctx,t,state)
    if not ns.db.arrow then arrow:Hide();return end
    if t then
        aim(ns.delta(ns.bearing(ctx.x,ctx.y,t.x,t.y),ctx.facing))
        detail:SetText(routeLabel(t))
        arrowLabel:SetText(distanceLabel(t))
        arrow:Show()
    elseif state=="transport" or state=="transition" then
        arrowIcon:Hide()
        detail:SetText("PathLab");arrowLabel:SetText(text("Travel / transition","Transport / Übergang"));arrow:Show()
    elseif not ns.db.locked then
        aim(0);detail:SetText(text("Drag to move","Zum Verschieben ziehen"));arrowLabel:SetText("");arrow:Show()
    else arrow:Hide() end
end
local refresh,render=0,0
local target,state,lastMap
local demo=false
local driver=CreateFrame("Frame")
local function update(_,elapsed)
    if not ns.db or not ns.db.enabled then ribbon:Hide();arrow:Hide();return end
    render=render+elapsed;refresh=refresh+elapsed
    if render<.05 then return end
    render=0
    local ctx=ns.position()
    if demo then
        ctx={x=0,y=0,map=0,facing=0}
        target={map=0,x=84,y=-68,distance=108,total=480,kind="walk"}
        ns.markers={{x=110,y=110,distance=155,alpha=1,atlas="QuestNormal"},{x=150,y=-150,distance=212,alpha=1,atlas="TaxiNode_Neutral"}}
    elseif not ctx then
        ribbon:Hide();arrow:Hide();ns.markers={};drawnMarkers=0;target=nil;lastMap=nil;refresh=1;return
    elseif refresh>=.25 or ctx.map~=lastMap then
        refresh=0;lastMap=ctx.map
        target,state=ns.navigation(ctx)
        if ns.db.exploration then ns.collect(ctx) else ns.markers={} end
    end
    if target and target.map==ctx.map then
        target.distance=ns.distance(ctx.x,ctx.y,target.x,target.y)
    else target=nil end
    ribbon:Show();drawRibbon(ctx,target);drawArrow(ctx,target,state)
end
local function apply()
    ns.layout();refresh=1;render=1;ns.markers={};drawnMarkers=0
    driver:SetScript("OnUpdate",ns.db.enabled and update or nil)
    if not ns.db.enabled then ribbon:Hide();arrow:Hide() end
end
local function sourceIDs()
    local ids={PathLab=true,Blizzard=true,HBD=true,Questie=true,HandyNotes=true,RareScanner=true,GatherLite=true,TomTom=true}
    for id in pairs(ns.providers) do ids[id]=true end
    return ids
end
local function status()
    if demo then
        ns.print("Demo mode. Use /fc demo to return to live markers.")
        return
    end
    ns.print(("Exploration %s. Radius %d yd. Found %d in range, drawing %d on the ribbon.")
        :format(ns.db.exploration and ns.db.enabled and "on" or "off",ns.db.radius,#ns.markers,drawnMarkers))
    for id in pairs(sourceIDs()) do
        ns.print(id..": "..(ns.sourceOn(id) and (ns.status[id] or "enabled") or "off"))
    end
end
local function slash(msg)
    local cmd,arg,rest=msg:match("^%s*(%S*)%s*(%S*)%s*(.-)%s*$")
    cmd=cmd:lower()
    if cmd=="on" then ns.db.enabled=true
    elseif cmd=="off" then ns.db.enabled=false
    elseif cmd=="lock" then ns.db.locked=true
    elseif cmd=="unlock" then ns.db.locked=false
    elseif cmd=="arrow" then ns.db.arrow=not ns.db.arrow
    elseif cmd=="arrowattach" then ns.db.arrowDetached=false
    elseif cmd=="units" and (arg=="yd" or arg=="m") then ns.db.units=arg
    elseif cmd=="explore" then
        if arg=="on" or arg=="off" then ns.db.exploration=arg=="on"
        else ns.db.exploration=not ns.db.exploration end
    elseif cmd=="radius" and tonumber(arg) then ns.db.radius=ns.clamp(tonumber(arg),25,1000)
    elseif cmd=="scale" and tonumber(arg) then ns.db.scale=ns.clamp(tonumber(arg),.6,1.8)
    elseif cmd=="background" and ns.number(tonumber(arg)) then ns.db.background=ns.clamp(tonumber(arg),0,100)
    elseif cmd=="width" and tonumber(arg) then ns.db.width=ns.clamp(tonumber(arg),240,600)
    elseif cmd=="demo" then demo=not demo;target=nil;state=nil
    elseif cmd=="source" and arg~="" and (rest=="on" or rest=="off") then
        local id=arg
        for key in pairs(sourceIDs()) do if key:lower()==arg:lower() then id=key;break end end
        ns.db.sources[id]=rest=="on";ns.print(id.." "..rest)
    elseif cmd=="status" then status();return
    elseif cmd=="reset" then ForeverCompassDB=nil;ns.loadDB()
    else
        ns.print("/fc on|off, unlock|lock, arrow, arrowattach, explore, radius 250, width 360, scale 1, background 0")
        ns.print("/fc demo, status, reset, units yd|m, source Questie off|on");return
    end
    apply()
end
driver:RegisterEvent("ADDON_LOADED")
driver:RegisterEvent("PLAYER_ENTERING_WORLD")
driver:RegisterEvent("ZONE_CHANGED_NEW_AREA")
driver:SetScript("OnEvent",function(_,event,name)
    if event=="ADDON_LOADED" and name==addon then
        ns.loadDB();apply()
        SLASH_FOREVERCOMPASS1="/fc";SLASH_FOREVERCOMPASS2="/forevercompass"
        SlashCmdList.FOREVERCOMPASS=slash
    elseif ns.db then refresh=1;ns.markers={};target=nil;lastMap=nil end
end)
