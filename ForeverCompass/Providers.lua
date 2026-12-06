local _,ns=...
local function pointOK(p)
    return ns.safe(p) and type(p)=="table" and ns.number(p.x) and ns.number(p.y)
end
local knownOwners={{"handynotes","HandyNotes"},{"rarescanner","RareScanner"},{"gatherlite","GatherLite"},{"tomtom","TomTom"},{"questie","Questie"}}
local function ownerName(ref)
    if not ns.safe(ref) then return "HBD" end
    if ref==TomTom then return "TomTom" end
    local name=type(ref)=="string" and ref or nil
    if type(ref)=="table" and ns.safe(ref.name) and type(ref.name)=="string" then name=ref.name end
    if not name then return "HBD" end
    local lower=name:lower()
    for _,pair in ipairs(knownOwners) do
        if lower:find(pair[1],1,true) then return pair[2] end
    end
    return "HBD:"..name
end
local function safeTable(value)
    return ns.safe(value) and type(value)=="table" and value or nil
end
local function safeText(value)
    return ns.safe(value) and type(value)=="string" and value~="" and value or nil
end
local function textureRef(value)
    return safeText(value) or (ns.number(value) and value>0 and value or nil)
end
local function tryMethod(object,name)
    local method=object[name]
    if type(method)=="function" then
        local ok,value=pcall(method,object)
        if ok and ns.safe(value) then return value end
    end
end
local function fileReference(region)
    return textureRef(tryMethod(region,"GetTextureFilePath"))
        or textureRef(tryMethod(region,"GetTextureFileID"))
        or textureRef(tryMethod(region,"GetTexture"))
end
local function questieTexture(pin)
    local addon,data=safeTable(Questie),safeTable(pin.data)
    if not (addon and data and ns.safe(data.StarterType)) then return end
    local icons=safeTable(addon.icons)
    if data.StarterType=="Object" then return icons and textureRef(icons.object) end
    if data.StarterType=="itemFromMonster" or data.StarterType=="itemFromObject" then
        return icons and textureRef(icons.loot)
    end
    local active=safeTable(addon.usedIcons)
    if data.StarterType==nil and active and ns.number(data.Icon) then return textureRef(active[data.Icon]) end
end

-- Read the actual source texture or Questie's exact primary file when the client cannot expose it.
local function readTexture(region,fade,questiePin)
    if not ns.safe(region) or not region or tryMethod(region,"IsVisible")~=true then return end
    local alpha=tryMethod(region,"GetAlpha")
    if not ns.number(alpha) or alpha<=0 then return end
    if tryMethod(region,"IsIgnoringParentAlpha")~=true then alpha=alpha*fade end
    local red,green,blue,vertex
    if questiePin and ns.number(region.r) and ns.number(region.g) and ns.number(region.b) and ns.number(region.a) then
        red,green,blue,vertex=region.r,region.g,region.b,region.a
    else
        local ok
        ok,red,green,blue,vertex=pcall(region.GetVertexColor,region)
        if not ok then return end
    end
    if not (ns.number(red) and ns.number(green) and ns.number(blue) and ns.number(vertex) and alpha*vertex>0) then
        return
    end
    local atlas=safeText(tryMethod(region,"GetAtlas"))
    local texture=not atlas and fileReference(region) or nil
    local coords={pcall(region.GetTexCoord,region)}
    local valid=coords[1] and (#coords==5 or #coords==9)
    if valid then
        for i=2,#coords do if not ns.number(coords[i]) then valid=false;break end end
    end
    local questieFile=questiePin and not atlas and (not texture or not valid) and questieTexture(questiePin)
    if not (atlas or texture or questieFile) then return end
    if valid then
        table.remove(coords,1)
        texture=texture or questieFile
    elseif questieFile then
        -- Questie crops the separate badge, not the primary file set in QuestieFrame.UpdateTexture.
        texture,coords=questieFile,nil
    else
        return
    end
    return {atlas=atlas,texture=texture,coords=coords,r=red,g=green,b=blue,alpha=math.min(1,alpha*vertex)}
end
local function questDetails(icon,pin)
    local data=safeTable(pin.data)
    if data then
        icon.title=safeText(data.Name)
        icon.kind=safeText(data.Type)
        -- Some dungeon objectives are published at their entrance. Use Questie's point, not a live-NPC claim.
        icon.precision="questie"
    end
    local map,x,y=pin.UiMapID,pin.x,pin.y
    if ns.number(map) and ns.number(x) and ns.number(y) and x>=0 and x<=100 and y>=0 and y<=100 then
        icon.uiMapID,icon.mapX,icon.mapY=map,x/100,y/100
        if data and ns.number(data.Id) then
            icon.id=("quest:%d:%d:%d:%d:%.17g:%.17g"):format(data.Id,
                ns.number(data.ObjectiveIndex) and data.ObjectiveIndex or 0,
                ns.number(data.ObjectiveTargetId) and data.ObjectiveTargetId or 0,map,x,y)
        end
    end
end
local function readIcon(pin,source)
    if not ns.safe(pin) or (pin.IsForbidden and pin:IsForbidden()) or not pin:IsVisible() then return end
    local fade=pin:GetEffectiveAlpha()
    if not ns.number(fade) or fade<=0 then return end
    if source=="Questie" then
        -- Questie can show a glow or quest badge over the main icon and keeps fake-hidden frames registered.
        if not ns.safe(pin.hidden) or pin.hidden then return end
        local icon=readTexture(pin.texture,fade,pin)
        if icon then questDetails(icon,pin) end
        return icon
    elseif source=="HandyNotes" then
        return readTexture(pin.texture,fade)
    elseif source=="GatherLite" then
        return readTexture(pin.texture,fade) or readTexture(pin.ring,fade)
    elseif source=="RareScanner" then
        local icon=readTexture(pin.Texture,fade)
        local poi=safeTable(pin.POI)
        if icon and poi then icon.title=safeText(poi.name) end
        return icon
    elseif source=="TomTom" then
        local icon=readTexture(pin.icon,fade) or readTexture(pin.arrow,fade)
        local waypoint=safeTable(pin.waypoint)
        if icon and waypoint then icon.title=safeText(waypoint.title) end
        return icon
    end
    local chosen
    for _,r in ipairs({pin:GetRegions()}) do
        local icon=r.IsObjectType and r:IsObjectType("Texture") and readTexture(r,fade)
        if icon then
            -- Composite pins without a known primary texture are ambiguous.
            if chosen then return end
            chosen=icon
        end
    end
    return chosen
end

local projectedPoints=setmetatable({},{__mode="k"})
local function projectedPin(copy,worldPins,ctx)
    if copy.isQuestie~=true or tryMethod(copy,"IsVisible")~=true then return end
    local source=safeTable(copy.source)
    if not source or not worldPins[source] or not ns.safe(source.hidden) or source.hidden then return end
    local iconMap,x,y=source.UiMapID,source.x,source.y
    if not (ns.number(iconMap) and ns.number(x) and ns.number(y)) then return end
    local cached=projectedPoints[source]
    if not cached or cached.map~=iconMap or cached.x~=x or cached.y~=y then
        cached={map=iconMap,x=x,y=y,point=ns.worldPoint(iconMap,x/100,y/100)}
        if cached.point then projectedPoints[source]=cached end
    end
    local point=cached.point
    if not point or point.map~=ctx.map or (point.x-ctx.x)^2+(point.y-ctx.y)^2>ns.db.radius^2 then return end
    local fade=tryMethod(copy,"GetEffectiveAlpha")
    local textures=safeTable(copy.textures)
    if not textures or not ns.number(fade) or fade<=0 then return end
    -- OpenMap MiniMap copies the glow before the primary Questie texture (ExternalPins.lua).
    local icon=readTexture(textures[source.glowTexture and 2 or 1],fade,source)
    if not icon then return end
    questDetails(icon,source)
    icon.source,icon.map,icon.x,icon.y="Questie",point.map,point.x,point.y
    icon.id=icon.id or tostring(source)
    return icon
end

local function projectedQuestie(pins,ctx,emit)
    local map=OpenMapMinimapFrame
    if not (map and Minimap and type(pins.worldmapPins)=="table"
        and tryMethod(map,"IsVisible")==true) then return end
    local nativeAlpha=tryMethod(Minimap,"GetEffectiveAlpha")
    if tryMethod(Minimap,"IsVisible")==true and (not ns.number(nativeAlpha) or nativeAlpha>0) then return end
    -- PadView.Build creates the external pin layer directly under its view, at ART_RANGE + 10.
    -- Only inspect matching direct layers of this named minimap. Pins must belong to Questie's own registry.
    local count,found=0,false
    for _,view in ipairs({map:GetChildren()}) do
        local level=tryMethod(view,"GetFrameLevel")
        if ns.number(level) and tryMethod(view,"IsVisible")==true then
            for _,layer in ipairs({view:GetChildren()}) do
                if tryMethod(layer,"GetFrameLevel")==level+90 and tryMethod(layer,"IsVisible")==true then
                    found=true
                    for _,copy in ipairs({layer:GetChildren()}) do
                        local ok,icon=pcall(projectedPin,copy,pins.worldmapPins,ctx)
                        if ok and icon then emit(icon);count=count+1 end
                    end
                end
            end
        end
    end
    if found then return ("OpenMap MiniMap: %d visible pins"):format(count) end
end
local function hbdPosition(geometry)
    if type(geometry)~="table" then return end
    local ok,x,y,map=pcall(geometry.GetPlayerWorldPosition,geometry)
    if ok and ns.number(x) and ns.number(y) and ns.number(map) then return x,y,map end
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition
        and type(geometry.GetWorldCoordinatesFromZone)=="function") then return end
    local uiMap=C_Map.GetBestMapForUnit("player")
    if not ns.number(uiMap) then return end
    local pos=C_Map.GetPlayerMapPosition(uiMap,"player")
    if not ns.safe(pos) or not pos then return end
    local mapX,mapY=pos:GetXY()
    if not (ns.number(mapX) and ns.number(mapY)) then return end
    ok,x,y,map=pcall(geometry.GetWorldCoordinatesFromZone,geometry,mapX,mapY,uiMap)
    if ok and ns.number(x) and ns.number(y) and ns.number(map) then return x,y,map end
end

local function scan(pins,geometry,ctx,emit,fixed)
    if type(pins)~="table" or type(pins.activeMinimapPins)~="table" then return "unavailable" end
    if not next(pins.activeMinimapPins) then return "visible pins: 0" end
    local hbdX,hbdY,hbdMap=hbdPosition(geometry)
    if not hbdMap and fixed~="Questie" then return "position unavailable" end
    local owners={}
    if not fixed and type(pins.minimapPinRegistry)=="table" then
        for ref,frames in pairs(pins.minimapPinRegistry) do
            if type(frames)=="table" then
                local name=ownerName(ref)
                for pin in pairs(frames) do owners[pin]=name end
            end
        end
    end
    local count,inRange=0,0
    local radiusSquared=ns.db.radius^2
    -- RareScanner registers with a private anonymous owner. Its minimap template supplies this method.
    local rareScannerEnter=type(RSMinimapPinMixin)=="table" and RSMinimapPinMixin.OnEnter
    for pin,data in pairs(pins.activeMinimapPins) do
        local source=fixed or owners[pin] or "HBD"
        if not fixed and type(rareScannerEnter)=="function" and ns.safe(pin) and pin.OnEnter==rareScannerEnter then
            source="RareScanner"
        end
        if ns.sourceOn(source) then
            local x,y
            if hbdMap and pointOK(data) and ns.number(data.instanceID) and data.instanceID==hbdMap then
                -- Convert the source library's displacement from its swapped axes to the compass axes.
                x,y=ctx.x+(data.y-hbdY),ctx.y+(data.x-hbdX)
            elseif not hbdMap and fixed=="Questie" and ns.safe(pin) and pin.miniMapIcon==true
                and ns.number(pin.x) and ns.number(pin.y) then
                local ok,point=pcall(ns.worldPoint,pin.UiMapID,pin.x/100,pin.y/100)
                if ok and point and point.map==ctx.map then x,y=point.x,point.y end
            end
            if x and (x-ctx.x)^2+(y-ctx.y)^2<=radiusSquared then
                inRange=inRange+1
                local readOK,icon=pcall(readIcon,pin,source)
                if readOK and icon then
                    icon.source,icon.map,icon.x,icon.y=source,ctx.map,x,y
                    if not icon.uiMapID and safeTable(data) and ns.number(data.uiMapID) then icon.uiMapID=data.uiMapID end
                    icon.id=icon.id or tostring(pin)
                    emit(icon)
                    count=count+1
                end
            end
        end
    end
    return ("visible pins: %d / %d candidates in range"):format(count,inRange)
end
ns.register("HBD",function(ctx,emit)
    if not LibStub then return "not installed" end
    local pins=LibStub("HereBeDragons-Pins-2.0",true)
    local geometry=LibStub("HereBeDragons-2.0",true)
    return scan(pins,geometry,ctx,emit)
end)
ns.register("Questie",function(ctx,emit)
    local loader=QuestieLoader
    local modules=type(loader)=="table" and rawget(loader,"_modules")
    local pins=type(modules)=="table" and rawget(modules,"HBDPins")
    local geometry=type(modules)=="table" and rawget(modules,"HBD")
    if type(pins)~="table" or type(pins.activeMinimapPins)~="table" then
        pins=LibStub and LibStub("HereBeDragonsQuestie-Pins-2.0",true)
        geometry=LibStub and LibStub("HereBeDragonsQuestie-2.0",true)
    end
    if not pins then return "not installed / no private API" end
    local ok,projected=pcall(projectedQuestie,pins,ctx,emit)
    if ok and projected then return projected end
    return scan(pins,geometry,ctx,emit,"Questie")
end)
