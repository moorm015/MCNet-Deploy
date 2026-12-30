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

-- RC1 crashed at 45% when readAll returned "" on an existing file.
local mail=".mcnet/messages.lua"
local valid='return {inbox={{id="A",text="kept"}},outbox={}}'
local function reset()
    local keys={}
    for k in pairs(mockDisk) do
        if k:sub(1,#mail)==mail then keys[#keys+1]=k end
    end
    for _,k in ipairs(keys) do mockDisk[k]=nil end
end
reset()
mockDisk[mail]=""
m=client()
assert(#m.getInbox()==0 and m.send("PC-7","first"))
assert(mockDisk[mail..".recovery"]=="")
reset()
mockDisk[mail]=""
mockDisk[mail..".prev"]=valid
mockDisk[mail..".tmp"]=valid:gsub("kept","alternate")
m=client()
assert(m.getInbox()[1].text=="kept" and mockDisk[mail..".recovery"]=="")
assert(m.send("PC-7","second"))
assert(mockDisk[mail..".tmp.recovery"]:find("alternate"))
reset()
mockDisk[mail]="return {inbox={"
mockDisk[mail..".prev"]="return {inbox={false}}"
mockDisk[mail..".tmp"]=valid
m=client()
assert(m.getInbox()[1].text=="kept")
assert(mockDisk[mail..".recovery"]=="return {inbox={" and mockDisk[mail..".prev"])
local function blocked()
    local before=mockDisk[mail]
    local count=#sent
    m=client()
    assert(m.storageWarning:find("repair",1,true) and not m.send("PC-7","blocked"))
    assert(handlers.MESSAGING(packet)==false and #sent==count and mockDisk[mail]==before)
end
for _,s in ipairs({"return {","\n","return {outbox={true}}","return {inbox='bad'}","return {unknown=1}"}) do
    reset()
    mockDisk[mail]=s
    blocked()
end
reset()
mockDisk[mail]=""
mockDisk[mail..".tmp"]="return {"
blocked()
reset()
mockDisk[mail]=valid
fs.open=function(p,mode)
    if p==mail then return nil end
    return original(p,mode)
end
blocked()
fs.open=function(p,mode)
    local f=original(p,mode)
    if p==mail then f.readAll=function() return "" end end
    return f
end
blocked()
fs.open=function(p,mode)
    local f=original(p,mode)
    if p==mail and mode=="rb" then return nil end
    if p==mail then f.readAll=function() return "return {}" end end
    return f
end
blocked()
fs.open=original
mockDisk[".mcnet/contacts.lua"]="return {"
local book=dofile("services/communications/contacts.lua").new()
assert(book.storageWarning and not book.add("Sam","PC-7"))
assert(mockDisk[".mcnet/contacts.lua"]=="return {")
mockDisk[path]="return {devices={broken=true}}"
local core=dofile("services/communications/core_server.lua").new(network,{address="SRV-001"},{},path)
assert(core.storageWarning and handlers.MAILBOX({type="SUBMIT"})==false)
core.tick()
assert(mockDisk[path]=="return {devices={broken=true}}")
