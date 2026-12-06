local _,ns=...
ns.providers, ns.status, ns.markers = {}, {}, {}
ns.markerRevision = 0
local providerIDs

local function invalidate()
    ns.markerRevision = ns.markerRevision + 1
end
function ns.register(id,read)
    assert(type(id)=="string" and id~="" and type(read)=="function","Invalid marker provider")
    ns.providers[id] = read
    providerIDs = nil
    invalidate()
end
-- External providers own their filtering. No saved marker database.
ForeverCompassAPI = {
    version=1,
    RegisterProvider=function(id,read) ns.register(id,read) end,
    UnregisterProvider=function(id)
        if not ns.providers[id] then return end
        ns.providers[id], ns.status[id] = nil, nil
        providerIDs = nil
        ns.markers = {}
        invalidate()
    end,
    InvalidateProvider=function(id)
        if ns.providers[id] then invalidate() end
    end,
    IsSourceEnabled=function(id) return ns.sourceOn(id) end,
}

local function nonempty(value)
    if ns.safe(value) and type(value) == "string" and value ~= "" then return value end
end

local function numberKey(value)
    return string.format("%.17g", value == 0 and 0 or value)
end

local function mapFields(point)
    local id, x, y = point.uiMapID, point.mapX, point.mapY
    if not (ns.number(id) and id > 0 and id % 1 == 0) then return end
    if ns.number(x) and x >= 0 and x <= 1 and ns.number(y) and y >= 0 and y <= 1 then return id, x, y end
    return id
end

local function floorMap(map)
    if C_Map.GetMapGroupID then
        local group=C_Map.GetMapGroupID(map)
        if ns.number(group) and group>0 then return true end
    end
    local info=C_Map.GetMapInfo and C_Map.GetMapInfo(map)
    local types=Enum and Enum.UIMapType
    if ns.safe(info) and info and types and ns.number(info.mapType) then
        return info.mapType==types.Dungeon or info.mapType==types.Micro
    end
    return false
end

local function readArt(point)
    local atlas, texture = nonempty(point.atlas), nonempty(point.texture)
    if not texture and ns.number(point.texture) and point.texture > 0 and point.texture % 1 == 0 then
        texture = point.texture
    end
    if not (atlas or texture) or not ns.safe(point.coords) then return end
    local coords, crop = nil, ""
    if point.coords ~= nil then
        if type(point.coords) ~= "table" or (#point.coords ~= 4 and #point.coords ~= 8) then return end
        coords = {}
        for i = 1, #point.coords do
            local value = point.coords[i]
            if not ns.number(value) then return end
            coords[i] = value
            crop = crop .. "/" .. numberKey(value)
        end
    end
    local red = ns.number(point.r) and ns.clamp(point.r,0,1) or 1
    local green = ns.number(point.g) and ns.clamp(point.g,0,1) or 1
    local blue = ns.number(point.b) and ns.clamp(point.b,0,1) or 1
    local file = type(texture) == "number" and numberKey(texture) or (texture or "")
    local key = string.format("%q:%s:%q:%s/%s/%s%s", atlas or "", type(texture), file,
        numberKey(red), numberKey(green), numberKey(blue), crop)
    return key, atlas, texture, coords, red, green, blue
end

local MAX_MARKERS = 256
local function nearer(a, b)
    if a.distance == b.distance then return a.key < b.key end
    return a.distance < b.distance
end

-- A small max heap keeps the nearest markers even when a provider emits in arbitrary order.
local function insertNearest(entries, marker)
    if #entries < MAX_MARKERS then
        local index = #entries + 1
        while index > 1 do
            local parent = math.floor(index / 2)
            if not nearer(entries[parent], marker) then break end
            entries[index], index = entries[parent], parent
        end
        entries[index] = marker
        return true
    end
    if not nearer(marker, entries[1]) then return false end
    local removed, index = entries[1], 1
    while index * 2 <= #entries do
        local child = index * 2
        if child < #entries and nearer(entries[child], entries[child + 1]) then child = child + 1 end
        if not nearer(marker, entries[child]) then break end
        entries[index], index = entries[child], child
    end
    entries[index] = marker
    return true, removed
end

function ns.collect(ctx)
    local result, seen = {}, {}
    local playerMap=C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local playerFloor=ns.number(playerMap) and floorMap(playerMap)
    local floors={}
    local function add(provider, point)
        if not ns.safe(point) or type(point) ~= "table" then return end
        local x, y, map = point.x, point.y, point.map
        if not (ns.number(x) and ns.number(y) and ns.number(map)) or map ~= ctx.map then return end
        if not ns.safe(point.alpha) or (point.alpha ~= nil and not ns.number(point.alpha)) then return end
        local alpha = ns.clamp(point.alpha or 1,0,1)
        if alpha == 0 then return end
        local distance = ns.distance(ctx.x, ctx.y, x, y)
        if distance < 2 or distance > ns.db.radius or (#result == MAX_MARKERS and distance > result[1].distance) then
            return
        end
        local source = nonempty(point.source) or provider
        if not ns.sourceOn(source) then return end
        local uiMapID, mapX, mapY = mapFields(point)
        if ns.number(playerMap) and uiMapID~=playerMap then
            if playerFloor then return end
            if uiMapID then
                if floors[uiMapID]==nil then floors[uiMapID]=floorMap(uiMapID) end
                if floors[uiMapID] then return end
            end
        end
        local artKey, atlas, texture, coords, red, green, blue = readArt(point)
        if not artKey then return end
        local title, kind, precision = nonempty(point.title), nonempty(point.kind), nonempty(point.precision)
        local id = nonempty(point.id) or (ns.number(point.id) and point.id) or nil
        local shared = nonempty(point.dedupeKey)
        local idText = type(id) == "number" and numberKey(id) or (id or "")
        local identity = shared and ("shared:" .. string.format("%q", shared))
            or string.format("local:%q:%s:%q", source, type(id), idText)
        local mapKey = uiMapID and numberKey(uiMapID) or ""
        if mapX then mapKey=mapKey..":"..numberKey(mapX)..":"..numberKey(mapY) end
        local key = string.format("%s:%s:%s:%s:%q:%q:%q:%s:%s:%s", identity, numberKey(map), numberKey(x), numberKey(y),
            title or "", kind or "", precision or "", artKey, numberKey(alpha), mapKey)
        if seen[key] then return end
        local admitted, removed = insertNearest(result, {
            x=x, y=y, map=map, key=key, id=id, distance=distance, alpha=alpha,
            source=source, title=title, kind=kind, precision=precision,
            uiMapID=uiMapID, mapX=mapX, mapY=mapY,
            atlas=atlas, texture=texture, coords=coords, r=red, g=green, b=blue, artKey=artKey,
        })
        if admitted then
            if removed then seen[removed.key] = nil end
            seen[key] = true
        end
    end
    if not providerIDs then
        providerIDs = {}
        for id in pairs(ns.providers) do providerIDs[#providerIDs + 1] = id end
        table.sort(providerIDs)
    end
    for _, id in ipairs(providerIDs) do
        local read = ns.providers[id]
        if read then
            if ns.sourceOn(id) then
                local ok, state = pcall(read, ctx, function(point) add(id, point) end)
                ns.status[id] = ok and (nonempty(state) or "ready") or "error (provider skipped)"
            else
                ns.status[id] = "disabled"
            end
        end
    end
    table.sort(result, nearer)
    if #result == #ns.markers then
        local same = true
        for i, marker in ipairs(result) do
            local previous = ns.markers[i]
            if marker.key ~= previous.key or marker.distance ~= previous.distance
                or marker.source ~= previous.source or marker.id ~= previous.id
            then
                same = false
                break
            end
        end
        if same then return end
    end
    ns.markers = result
end
