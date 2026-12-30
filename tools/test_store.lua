local data=dofile("services/system/store.lua")
assert(not pcall(data.parse,"return {name=(function() error('ran') end)()}"))
assert(not pcall(data.parse,"return {} os.shutdown()"))
local parsed=data.parse([[return {name = "A \" B", flag=false, [4]={true, 2.4e+3,},}]])
assert(parsed.name=='A " B' and parsed.flag==false and parsed[4][2]==2400)
local handlers, sent={},{}
local network={on=function(s,f) handlers[s]=f end,onDelivery=function() end,
    send=function(_,_,kind) sent[#sent+1]=kind return true,"P"..#sent end}
local function client() return dofile("services/communications/messaging.lua").new(network,{address="PDA-1"}) end
local m=client()
local packet={source="SRV-001",type="MAILBOX_DELIVERY",payload={messageId="MSG",text="message"}}
local open=fs.open
fs.open=function() return nil end
assert(handlers.MESSAGING(packet)==false and #sent==0 and #m.getInbox()==0)
assert(not m.send("PDA-2","hello") and #sent==0)
fs.open=open
handlers.MESSAGING(packet)
assert(sent[1]=="DELIVERED" and #m.getInbox()==1)
m=client()
handlers.MESSAGING(packet)
assert(#m.getInbox()==1 and #sent==2)
local server=dofile("services/communications/core_server.lua").new(network,{address="SRV-001"},{})
local mail={source="PDA-1",type="SUBMIT",payload={id="M",to="PDA-2"}}
fs.open=function() return nil end
assert(handlers.MAILBOX(mail)==false and #sent==2 and server.getSnapshot().mailbox.pending==0)
fs.open=open
handlers.MAILBOX(mail)
assert(sent[3]=="RECEIPT" and server.getSnapshot().mailbox.pending==1)
local path=server.getStorePath()
fs.move(path,path..".prev")
assert(data.load(path).mailbox.M.to=="PDA-2")

-- CC 1.75 returns joined lines with no terminal newline.
local original=fs.open
fs.open=function(p,m)
    local f=original(p,m)
    if f and m=="r" then
        local read=f.readAll
        f.readAll=function() return (read():gsub("\n$","")) end
    end
    return f
end
local path=".mcnet/fixture.lua"
assert(data.save(path,{flag=true}))
assert(data.load(path).flag)
mockDisk[path..".tmp"]="return {flag=false}\n"
assert(data.load(path).flag)
mockDisk[path]=nil
assert(data.load(path).flag==false and not fs.exists(path..".tmp"))
mockDisk[path]=nil
mockDisk[path..".tmp"]="return {flag="
assert(not pcall(data.load,path) and not fs.exists(path) and fs.exists(path..".tmp"))
fs.open=original
