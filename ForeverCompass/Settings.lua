local _,ns=...
local function sourceIDs()
    local ids={ShortestPathForever=true,Polestar=true,PathLab=true,Blizzard=true,HBD=true,Questie=true,HandyNotes=true,RareScanner=true,GatherLite=true,TomTom=true}
    for id in pairs(ns.providers) do ids[id]=true end
    return ids
end
local function status()
    if ns.demo then
        ns.print("Demo mode. Use /fc demo to return to live markers.")
        return
    end
    ns.print(("Exploration %s. Radius %d yd. Found %d in range, drawing %d on the ribbon.")
        :format(ns.db.exploration and ns.db.enabled and "on" or "off",ns.db.radius,#ns.markers,ns.drawnMarkers))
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
    elseif cmd=="iconsize" and ns.number(tonumber(arg)) then ns.db.iconScale=ns.clamp(tonumber(arg),50,150)
    elseif cmd=="background" and ns.number(tonumber(arg)) then ns.db.background=ns.clamp(tonumber(arg),0,100)
    elseif cmd=="width" and tonumber(arg) then ns.db.width=ns.clamp(tonumber(arg),240,600)
    elseif cmd=="demo" then ns.demo=not ns.demo
    elseif cmd=="source" and arg~="" and (rest=="on" or rest=="off") then
        local id=arg
        for key in pairs(sourceIDs()) do if key:lower()==arg:lower() then id=key;break end end
        ns.db.sources[id]=rest=="on";ns.print(id.." "..rest)
    elseif cmd=="status" then status();return
    elseif cmd=="reset" then ForeverCompassDB=nil;ns.loadDB()
    else
        ns.print("/fc on|off, unlock|lock, arrow, arrowattach, explore, radius 250, width 360, scale 1, iconsize 100, background 0")
        ns.print("/fc demo, status, reset, units yd|m, source Questie off|on");return
    end
    ns.applyDisplay()
end

function ns.installCommands()
    SLASH_FOREVERCOMPASS1="/fc"
    SLASH_FOREVERCOMPASS2="/forevercompass"
    SlashCmdList.FOREVERCOMPASS=slash
end
