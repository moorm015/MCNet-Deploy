-- Real application and transport layers, with a tower and three endpoints.
local function lib(name) return dofile("services/communications/"..name..".lua") end
local config,core=lib("network_config").default(),lib("core_config").default()
local nodes,bus={},{}
local function node(i,role)
    os.getComputerID=function() return i end
    local device={address=i==2 and "SRV-001" or role.."-"..i,type=role,computerID=i}
    local modem={open=function() return true end,detect=function() return true end}
    function modem.send(_,_,f)
        bus[#bus+1]={i,f}
        return true
    end
    local net=lib("network").new({modemDriver=modem,device=device,config=config,
        frameLibrary=lib("frame"),packetLibrary=lib("packet"),routingLibrary=lib("routing")})
    local service=(i==2 and lib("core_server") or lib("core_client")).new(net,device,core,i.."/data")
    local mail=lib("messaging").new(net,device,{path=i.."/mail",coreConfig=core})
    nodes[i]={net=net,core=service,mail=mail}
    return nodes[i]
end
local function step(t)
    while clock<t do
        clock=clock+1
        for _,n in pairs(nodes) do n.net.tick() n.core.tick(false) end
        local j=1
        while j<=#bus do
            local from,f=unpack(bus[j])
            for i,n in pairs(nodes) do
                if i~=from then n.net.handleEvent({"modem_message","back",4242,4242,f,3}) end
            end
            j=j+1
            assert(j<2000)
        end
        bus={}
    end
end
local tower=node(1,"TOWER")
local srv=node(2,"SERVER")
local a=node(3,"PDA")
step(30)
assert(a.mail.send("PDA-4","Offline test"))
step(40)
assert(a.mail.getOutbox()[1].status=="STORED")
srv=node(2,"SERVER")
a=node(3,"PDA")
step(62)
local b=node(4,"PDA")
step(115)
assert(a.mail.getOutbox()[1].status=="DELIVERED")
assert(#b.mail.getInbox()==1 and b.mail.getInbox()[1].text=="Offline test")
assert(srv.core.getSnapshot().mailbox.deliveredRecent==1)
assert(not fs.exists("1/data") and tower.core.getStatus().devices==0)
nodes[2]=nil
step(240)
assert(not a.core.isCoreOnline())
assert(a.mail.send("PDA-4","Direct test"))
step(300)
assert(#b.mail.getInbox()==2 and a.mail.getOutbox()[1].status=="DELIVERED")
