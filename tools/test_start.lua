term={clear=function() end,setCursorPos=function() end,setBackgroundColor=function() end,setTextColor=function() end}
local calls=0
os.startTimer=function() return 42 end
os.run=function() calls=calls+1 return false end
os.pullEventRaw=function() return "char","r" end
dofile("startup.lua")
assert(calls==0)
os.pullEventRaw=function() return "timer",42 end
mockDisk[".mcnet-update/active"]="pending"
dofile("startup.lua")
assert(calls==0)
mockDisk[".mcnet-update/active"]=nil
fs.getSize=function(p) return #mockDisk[p] end
local open=fs.open
fs.open=function(p,m)
    local f=open(p,m)
    f.writeLine=f.write
    return f
end
mockDisk[".mcnet/supervisor.log"]=string.rep("x",8200)
dofile("startup.lua")
assert(calls==3 and #mockDisk[".mcnet/supervisor.log.old"]==8200)
