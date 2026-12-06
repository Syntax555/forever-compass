local _, ns = ...

-- In custom mode OpenMap MiniMap hides the native minimap and draws its own
-- copies. The copy supplies visibility, while the Questie source supplies position.
local PIN_LAYER_OFFSET = 90 -- PadView.Build sets the external layer to ART_RANGE + 10 above the view.
local points = setmetatable({}, { __mode = "k" })
local lastMap, lastLayer

local function visible(frame)
    if not ns.safe(frame) or not frame or (frame.IsForbidden and frame:IsForbidden()) then return end
    local shown = frame:IsVisible()
    return ns.safe(shown) and shown == true
end

local function findLayer(map)
    if map == lastMap and visible(lastLayer) then return lastLayer end
    for _, view in ipairs({ map:GetChildren() }) do
        if visible(view) then
            local level = view:GetFrameLevel()
            if ns.number(level) then
                for _, layer in ipairs({ view:GetChildren() }) do
                    local layerLevel = layer:GetFrameLevel()
                    if ns.number(layerLevel) and layerLevel == level + PIN_LAYER_OFFSET and visible(layer) then
                        lastMap, lastLayer = map, layer
                        return layer
                    end
                end
            end
        end
    end
    lastMap, lastLayer = nil, nil
end

local function copyPoint(copy, worldPins, ctx, radiusSquared, read)
    if not visible(copy) or not ns.safe(copy.isQuestie) or copy.isQuestie ~= true then return end
    local source, textures = copy.source, copy.textures
    if not ns.safe(source) or type(source) ~= "table" or not worldPins[source]
        or not ns.safe(source.hidden) or source.hidden
        or not ns.safe(textures) or type(textures) ~= "table" then return end

    local map, x, y = source.UiMapID, source.x, source.y
    if not (ns.number(map) and ns.number(x) and ns.number(y)) then return end
    local cached = points[source]
    if not cached or cached.map ~= map or cached.x ~= x or cached.y ~= y then
        local point = ns.worldPoint(map, x / 100, y / 100)
        if not point then return end
        cached = { map = map, x = x, y = y, point = point }
        points[source] = cached
    end
    local point = cached.point
    if point.map ~= ctx.map or (point.x - ctx.x)^2 + (point.y - ctx.y)^2 > radiusSquared then return end

    -- ExternalPins.lua places a glow, if supplied, before the primary texture.
    return read(source, copy, textures[source.glowTexture and 2 or 1], point)
end

-- Return nil when the native reader should handle this view. A projected
-- view can legitimately have zero visible pins after source filters.
function ns.readOpenMapMinimapQuestie(pins, ctx, read)
    local map = OpenMapMinimapFrame
    if not (Minimap and type(pins.worldmapPins) == "table" and visible(map)) then return end
    if visible(Minimap) then
        local alpha = Minimap:GetEffectiveAlpha()
        if not ns.number(alpha) or alpha > 0 then return end
    end
    local layer = findLayer(map)
    if not layer then return end

    local count, radiusSquared = 0, ns.db.radius^2
    for _, copy in ipairs({ layer:GetChildren() }) do
        local ok, accepted = pcall(copyPoint, copy, pins.worldmapPins, ctx, radiusSquared, read)
        if ok and accepted then count = count + 1 end
    end
    return ("OpenMap MiniMap: %d visible pins"):format(count)
end
