term={clear=function() end,setCursorPos=function() end,setBackgroundColor=function() end,setTextColor=function() end}
local calls=0
os.startTimer=function() return 42 end
loadfile=function(path,env)
    assert(path=="kernel/boot.lua" and env==getfenv())
    calls=calls+1
    if calls==1 then return nil,"boot.lua:19: syntax error" end
    return function() error("store.lua:52: Invalid data at 74",0) end
end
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
local log=mockDisk[".mcnet/supervisor.log"]
assert(log:find("boot.lua:19: syntax error",1,true))
assert(log:find("store.lua:52: Invalid data at 74",1,true))
