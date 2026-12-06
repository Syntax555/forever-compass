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
-- Snapshot only currently visible minimap pins; never reparent or modify a source.
local function fileReference(region)
    if region.GetTextureFilePath then
        local path=region:GetTextureFilePath()
        if ns.safe(path) and type(path)=="string" and path~="" then return path end
    end
    if region.GetTextureFileID then
        local id=region:GetTextureFileID()
        if ns.number(id) and id>0 then return id end
    end
    return region:GetTexture()
end
local function readTexture(region,fade,questie)
    if not ns.safe(region) or not region or not region:IsObjectType("Texture") or not region:IsVisible() then
        return
    end
    local alpha=region:GetAlpha()
    if not ns.number(alpha) or alpha<=0 then return end
    if not (region.IsIgnoringParentAlpha and region:IsIgnoringParentAlpha()) then alpha=alpha*fade end
    local red,green,blue,vertex
    -- Questie's primary texture records the vertex color and fade it actually applied.
    if questie and ns.number(region.r) and ns.number(region.g) and ns.number(region.b) and ns.number(region.a) then
        red,green,blue,vertex=region.r,region.g,region.b,region.a
    else
        red,green,blue,vertex=region:GetVertexColor()
    end
    if not (ns.number(red) and ns.number(green) and ns.number(blue) and ns.number(vertex) and alpha*vertex>0) then
        return
    end
    local atlas=region.GetAtlas and region:GetAtlas()
    local texture=not atlas and fileReference(region) or nil
    if not (ns.safe(atlas) and ns.safe(texture)
        and (type(atlas)=="string" or type(texture)=="string" or ns.number(texture))) then return end
    local coords={region:GetTexCoord()}
    for _,v in ipairs(coords) do if not ns.number(v) then return end end
    return {atlas=atlas,texture=texture,coords=coords,r=red,g=green,b=blue,alpha=math.min(1,alpha*vertex)}
end
local function safeTable(value)
    return ns.safe(value) and type(value)=="table" and value or nil
end
local function safeText(value)
    return ns.safe(value) and type(value)=="string" and value~="" and value or nil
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
        local icon=readTexture(pin.texture,fade,true)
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
        local icon=readTexture(r,fade)
        if icon then
            -- Composite pins without a known primary texture are ambiguous.
            if chosen then return end
            chosen=icon
        end
    end
    return chosen
end
local function scan(pins,geometry,ctx,emit,fixed)
    if type(pins)~="table" or type(pins.activeMinimapPins)~="table" then return "unavailable" end
    if not next(pins.activeMinimapPins) then return "visible pins: 0" end
    if type(geometry)~="table" or type(geometry.GetPlayerWorldPosition)~="function" then
        return "position library unavailable"
    end
    local ok,hbdX,hbdY,hbdMap=pcall(geometry.GetPlayerWorldPosition,geometry)
    if not ok or not (ns.number(hbdX) and ns.number(hbdY) and ns.number(hbdMap)) then
        return "position unavailable"
    end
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
    local radiusSquared=ns.db.radius^2
    -- RareScanner registers with a private anonymous owner. Its minimap template supplies this method.
    local rareScannerEnter=type(RSMinimapPinMixin)=="table" and RSMinimapPinMixin.OnEnter
    for pin,data in pairs(pins.activeMinimapPins) do
        local source=fixed or owners[pin] or "HBD"
        if not fixed and type(rareScannerEnter)=="function" and ns.safe(pin) and pin.OnEnter==rareScannerEnter then
            source="RareScanner"
        end
        if ns.sourceOn(source) and pointOK(data) and ns.number(data.instanceID) and data.instanceID==hbdMap then
            -- HBD swaps the axes from UnitPosition and can translate both the coordinates and the instance.
            -- Compute a displacement in the producer's coordinates, then express it in the compass's axes.
            local dx,dy=data.y-hbdY,data.x-hbdX
            if dx*dx+dy*dy<=radiusSquared then
                local readOK,icon=pcall(readIcon,pin,source)
                if readOK and icon then
                    icon.source,icon.map,icon.x,icon.y=source,ctx.map,ctx.x+dx,ctx.y+dy
                    if not icon.uiMapID and ns.number(data.uiMapID) then icon.uiMapID=data.uiMapID end
                    icon.id=icon.id or tostring(pin)
                    emit(icon)
                    count=count+1
                end
            end
        end
    end
    return "visible pins: "..count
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
    return scan(pins,geometry,ctx,emit,"Questie")
end)
