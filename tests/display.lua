-- Load through tests/smoke.lua. Use small UI spies to exercise the actual display.
local ns = ...
local frames, textures, labels = {}, {}, {}
local methods = {}
local function noop() end
for _, method in ipairs({
    "SetFrameStrata", "SetFont", "SetTextColor",
    "SetMovable", "SetClampedToScreen", "RegisterForDrag", "SetScale", "RegisterEvent",
    "SetTexCoord", "SetVertexColor",
}) do
    methods[method] = noop
end
function methods:SetPoint(...)
    self.anchorWrites=(self.anchorWrites or 0)+1
    self.anchor = { ... }
end
function methods:ClearAllPoints()
    self.anchor = nil
end
function methods:SetScript(event, listener)
    self[event] = listener
end
function methods:SetTexture(file)
    self.artWrites=(self.artWrites or 0)+1
    self.file = file
    self.atlas = nil
end
function methods:SetAtlas(atlas)
    self.artWrites=(self.artWrites or 0)+1
    self.atlas = atlas
    self.file = nil
end
function methods:SetSize(w,h)
    self.width,self.height=w,h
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
function methods:CreateTexture(_,layer)
    local texture = region(self)
    texture.layer=layer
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

local clock,ticker=0
function GetTime() return clock end
C_Timer={ NewTicker=function(_,fn)
    ticker={fn=fn, Cancel=function(self) self.cancelled=true end}
    return ticker
end }
local context = { x = 0, y = 0, map = 1, facing = 0 }
local target, state
ns.position = function() return context end
ns.navigation = function()
    if not target then return nil,state end
    local snapshot={}
    for k,v in pairs(target) do snapshot[k]=v end
    return snapshot,state
end
local empty={}
ns.collect = function() ns.markers=empty end

ForeverCompassDB = nil
assert(loadfile("ForeverCompass/Display.lua"))("ForeverCompass", ns)
assert(loadfile("ForeverCompass/Settings.lua"))("ForeverCompass", ns)
assert(loadfile("ForeverCompass/Runtime.lua"))("ForeverCompass", ns)
local driver
for _, frame in ipairs(frames) do
    if frame.OnEvent then driver = frame end
end
assert(driver, "missing event driver")
driver:OnEvent("ADDON_LOADED", "ForeverCompass")
assert(SlashCmdList.FOREVERCOMPASS)
local arrowTexture, backdrop
for _, texture in ipairs(textures) do
    if texture.atlas=="Navigation-Tracked-Arrow" then arrowTexture=texture end
    if texture.layer=="BACKGROUND" then backdrop=texture end
end
assert(arrowTexture, "must reuse the native arrow atlas")
local arrow = arrowTexture.parent
local ribbon = arrow.anchor[2]
assert(ribbon and ribbon ~= UIParent, "default arrow follows the ribbon")
assert(not arrow.mouse and not ribbon.mouse, "locked frames should be click-through")
assert(backdrop and backdrop.parent == ribbon, "background should be a separate ribbon texture")
assert(backdrop.shown == false, "background must be transparent by default")

local function tick(elapsed)
    elapsed=elapsed or .3
    clock=clock+elapsed
    if driver.OnUpdate then driver:OnUpdate(elapsed)
    elseif ticker and not ticker.cancelled then ticker.fn() end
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
local iconFile,iconOpacity="Nearby",1
ns.collect=function()
    ns.markers={
        {x=260,y=0,distance=260,alpha=1,texture="Outside"},
        {x=238,y=0,distance=238,alpha=1,texture="Overlapping"},
        {x=234,y=43,distance=238,alpha=iconOpacity,texture=iconFile,artKey=iconFile,
            title="Defias Cutpurse",precision="questie",mapX=.45234,mapY=.28532},
        {x=150,y=-70,distance=165,alpha=1,title="No artwork"},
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
assert(ns.drawnMarkers==1, "markers with no source icon must not gain a placeholder")
local foundExact=false
for _, label in ipairs(labels) do
    if label.parent==ribbon and label.shown and label.text=="Defias Cutpurse · 218 m · Questie point · 45.23, 28.53" then
        foundExact=true
    end
end
assert(foundExact, "the focused label must show the exact source name, declared coordinates and distance")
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

ns.collect=function()
    ns.markers={{x=35,y=0,distance=35,alpha=1,texture="QuestUnderRoute",
        title="Defias Cutpurse",precision="questie"}}
end
tick()
assert(arrow.shown and drawn("QuestUnderRoute"), "the exact quest point and detached direction cue can share a bearing")
assert(drawn("QuestUnderRoute").anchor[4]==0, "avoid moving the quest marker off its true bearing")
target=nil
ns.collect=function()
    ns.markers={{x=234,y=43,alpha=iconOpacity,texture=iconFile,artKey=iconFile}}
end
tick()
local nearby=drawn("Nearby")
local oldSize=nearby.width
local oldArt=nearby.artWrites
local function tickWrites()
    local writes=0
    for _, texture in ipairs(textures) do
        if texture.parent==ribbon and texture.layer=="ARTWORK" and texture.file=="Interface\\Buttons\\WHITE8X8" then
            writes=writes+(texture.anchorWrites or 0)
        end
    end
    return writes
end
local oldTicks=tickWrites()
context.x,context.y=117,21.5
tick()
assert(drawn("Nearby") and drawn("Nearby").width>oldSize, "approaching a point enlarges its original icon")
assert(drawn("Nearby")==nearby and nearby.artWrites==oldArt, "forward motion must retain the pooled source art")
assert(tickWrites()==oldTicks, "moving without turning must not redraw the compass scale")
local oldAlpha=nearby.alpha
iconOpacity=.5
tick()
assert(nearby.alpha<oldAlpha and nearby.artWrites==oldArt, "source fades update alpha without reassigning the icon")
iconFile="Updated icon"
tick()
assert(drawn(iconFile)==nearby and nearby.artWrites==oldArt+1, "changed source art must be applied once")
context.facing=.05
tick()
assert(tickWrites()>oldTicks, "turning must update the compass scale")
for _=1,3 do tick() end
assert(not driver.OnUpdate, "stationary UI sleeps and uses the bounded source checks")

local reads=0
local turnMarkers={{x=180,y=80,alpha=1,texture="Turn marker",artKey="Turn marker"}}
ns.collect=function()
    reads=reads+1
    ns.markers=turnMarkers
end
context.x,context.y,context.map,context.facing=0,0,2,math.rad(359)
target={x=100,y=0,map=2,kind="walk"}
tick()
local start,finish=math.rad(1),-math.rad(1)
assert(math.abs(arrowTexture.angle-start)<1e-8, "entering a new map takes its heading immediately")
local marker=drawn("Turn marker")
local left=marker.anchor[4]
local before=reads
context.facing=math.rad(1)
driver:OnEvent("PLAYER_STARTED_TURNING")
tick(1/60)
local first=arrowTexture.angle
assert(first<start and first>finish and marker.anchor[4]>left, "ease the arrow and markers across north")
tick(1/60)
assert(arrowTexture.angle<first and arrowTexture.angle>finish, "paint consecutive movement frames at 60 Hz")
for _=1,15 do tick(1/60) end
assert(math.abs(arrowTexture.angle-finish)<1e-8, "settle on the exact new bearing")
assert(reads==before+1, "smooth paints must keep the original source refresh rate")
for _=1,12 do tick(1/60) end
assert(not driver.OnUpdate, "the turn should settle and detach the frame update")

SlashCmdList.FOREVERCOMPASS("off")
assert(not ribbon.shown and not arrow.shown and not driver.OnUpdate and ticker.cancelled,
    "disable should detach visual and source updates")
print("Forever Compass ribbon and arrow tests passed")
