local menu=dofile("services/ui/menu.lua")
local i=0
local function noop() end
local ui={drawHeader=function() return 1 end,getLayout=function() return {contentBottom=5,left=1,right=20,usableWidth=20} end,
getPalette=function() return {} end,writeAt=noop,clip=noop,fillLine=noop,resetColours=noop,drawFooter=noop}
keys={enter=1}
os.pullEvent=function()
    i=i+1
    if i<=1000 then return i%2==0 and "modem_message" or "timer" end
    return "key",1
end
menu.choose(ui,"Idle",{{label="OK"}})
assert(menu.redraws==1)
