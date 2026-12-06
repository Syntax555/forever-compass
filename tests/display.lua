-- Load through tests/smoke.lua. Use small UI spies to exercise the actual display.
local ns = ...
local frames, textures, labels = {}, {}, {}
local methods = {}
local function noop() end
for _, method in ipairs({
    "SetSize", "SetFrameStrata", "SetColorTexture", "SetFont", "SetTextColor",
    "SetMovable", "SetClampedToScreen", "RegisterForDrag", "SetScale", "RegisterEvent",
    "SetTexCoord", "SetVertexColor", "SetAtlas",
}) do
    methods[method] = noop
end
function methods:SetPoint(...)
    self.anchor = { ... }
end
function methods:ClearAllPoints()
    self.anchor = nil
end
function methods:SetScript(event, listener)
    self[event] = listener
end
function methods:SetTexture(file)
    self.file = file
end
function methods:SetRotation(angle)
    self.angle = angle
end
function methods:SetAlpha(alpha)
    self.alpha = alpha
end
function methods:SetText(text)
    self.text = text
end
function methods:EnableMouse(enabled)
    self.mouse = enabled
end
function methods:SetShown(shown)
    self.shown = shown
end
function methods:Show()
    self.shown = true
end
function methods:Hide()
    self.shown = false
end

local function region(parent)
    return setmetatable({ parent = parent }, { __index = methods })
end
function methods:CreateTexture()
    local texture = region(self)
    textures[#textures + 1] = texture
    return texture
end
function methods:CreateFontString()
    local fontString = region(self)
    labels[#labels + 1] = fontString
    return fontString
end
function CreateFrame(_, _, parent)
    local frame = region(parent)
    frames[#frames + 1] = frame
    return frame
end
function GetLocale()
    return "enUS"
end
UIParent, SlashCmdList = region(), {}

ForeverCompassDB = nil
assert(loadfile("ForeverCompass/Display.lua"))("ForeverCompass", ns)
local driver
for _, frame in ipairs(frames) do
    if frame.OnEvent then driver = frame end
end
assert(driver, "missing event driver")
driver:OnEvent("ADDON_LOADED", "ForeverCompass")
assert(SlashCmdList.FOREVERCOMPASS)
local arrowTexture, backdrop
for _, texture in ipairs(textures) do
    if type(texture.file) == "string" then
        if texture.file:lower():find("arrow", 1, true) then
            arrowTexture = texture
        elseif texture.file:find("RibbonFade", 1, true) then
            backdrop = texture
        end
    end
end
assert(arrowTexture, "missing original arrow texture")
local arrow = arrowTexture.parent
local ribbon = arrow.anchor[2]
assert(ribbon and ribbon ~= UIParent, "default arrow follows the ribbon")
assert(not arrow.mouse and not ribbon.mouse, "locked frames should be click-through")
assert(backdrop and backdrop.parent == ribbon, "background should be a separate ribbon texture")
assert(backdrop.shown == false, "background must be transparent by default")

local context = { x = 0, y = 0, map = 1, facing = 0 }
local target, state
ns.position = function() return context end
ns.navigation = function() return target, state end
ns.collect = function() ns.markers = {} end

local function tick()
    driver:OnUpdate(0.3)
end

tick()
assert(ribbon.shown and not arrow.shown, "ribbon should remain visible without a route")
target = { x = 20, y = 20, map = 1, kind = "walk" }
tick()
assert(arrow.shown and arrowTexture.shown ~= false)
assert(math.abs(arrowTexture.angle - math.pi / 4) < 1e-8, "west should turn left")
target.y = -20
tick()
assert(math.abs(arrowTexture.angle + math.pi / 4) < 1e-8, "east should turn right")
context.facing = -math.pi / 4
tick()
assert(math.abs(arrowTexture.angle) < 1e-8, "straight ahead should point up")

local function arrowHasLabel(expected)
    for _, label in ipairs(labels) do
        if label.parent == arrow and label.text == expected then return true end
    end
    return false
end

target = { x = 100, y = 0, map = 1, total = 400, kind = "walk", cue = "lift" }
SlashCmdList.FOREVERCOMPASS("units m")
tick()
assert(arrowHasLabel("Lift ahead") and arrowHasLabel("91 m / 366 m"), "show route action and both converted distances")

-- A transition can keep its status label, but must remove the stale directional cue.
target, state = nil, "transition"
tick()
assert(not arrowTexture.shown or not arrow.shown, "transition must hide the arrow texture")
state = nil
tick()
assert(not arrow.shown)
target = { x = 20, y = 20, map = 1, kind = "walk" }
SlashCmdList.FOREVERCOMPASS("arrow")
tick()
assert(ribbon.shown and not arrow.shown, "arrow toggle should keep the ribbon")
SlashCmdList.FOREVERCOMPASS("arrow")
tick()
assert(arrow.shown)

context.facing=0
target={x=100,y=0,map=1,kind="walk"}
ns.collect=function()
    ns.markers={
        {x=260,y=0,distance=260,alpha=1,texture="Outside"},
        {x=238,y=0,distance=238,alpha=1,texture="Overlapping"},
        {x=234,y=43,distance=238,alpha=1,texture="Nearby"},
    }
end
local function drawn(file)
    for _, texture in ipairs(textures) do
        if texture.parent==ribbon and texture.file==file and texture.shown then return texture end
    end
end
tick()
assert(not drawn("Outside"), "markers beyond the range should be omitted")
assert(not drawn("Overlapping"), "the active route should win an actual overlap")
assert(drawn("Nearby") and drawn("Nearby").alpha>.3, "a nearby non-overlapping marker should stay readable")
local markerAlpha, arrowAlpha, ribbonAlpha = drawn("Nearby").alpha, arrowTexture.alpha, ribbon.alpha
SlashCmdList.FOREVERCOMPASS("background 40")
tick()
assert(backdrop.shown and math.abs(backdrop.alpha - .4) < 1e-8, "background accepts a percentage")
assert(ForeverCompassDB.background == 40, "background percentage should persist in the existing settings")
assert(arrow.shown and arrowTexture.alpha == arrowAlpha and ribbon.alpha == ribbonAlpha
    and drawn("Nearby").alpha == markerAlpha, "background opacity must not dim the ribbon, arrow or markers")
SlashCmdList.FOREVERCOMPASS("background 0")
tick()
assert(backdrop.shown == false and arrow.shown and drawn("Nearby"), "zero hides only the background")
SlashCmdList.FOREVERCOMPASS("explore off")
tick()
assert(not drawn("Nearby"), "turning exploration off removes its markers")
SlashCmdList.FOREVERCOMPASS("explore on")
tick()
assert(drawn("Nearby"), "turning exploration on restores eligible markers")

SlashCmdList.FOREVERCOMPASS("off")
assert(not ribbon.shown and not arrow.shown and not driver.OnUpdate, "disable should detach updates")
print("Forever Compass ribbon and arrow tests passed")
