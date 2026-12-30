-- Diamond, split, rejoin, movement and isolated queue.
local function lib(n) return dofile("services/communications/"..n..".lua") end
local cfg=lib("network_config").default()
local nodes,links,bus={},{},{}
local function link(i,j,enabled)
    links[i][j],links[j][i]=enabled,enabled
end
local first,late,delivered,acks=nil,nil,0,0
for i=1,6 do
    links[i]={}
    os.getComputerID=function() return i end
    local modem={detect=function() return true end,open=function() return true end}
    function modem.send(ch,reply,f)
        if f.kind=="DATA" and i==1 then first=f.nextHop end
        bus[#bus+1]={i,f}
        return true
    end
    nodes[i]=lib("network").new{device={address="N"..i,type=i<=4 and "TOWER" or "PDA"},
        modemDriver=modem,config=cfg,routingLibrary=lib("routing"),packetLibrary=lib("packet"),frameLibrary=lib("frame")}
end
local function flush()
    local j=1
    while j<=#bus do
        local i,f=unpack(bus[j])
        for k,dist in pairs(links[i]) do
            local event={"modem_message","back",4242,4242,f,dist}
            nodes[k].handleEvent(event)
            if f.kind=="DATA" then nodes[k].handleEvent(event) end
        end
        j=j+1
        assert(j<5000)
    end
    bus={}
end
local function advance(t)
    while clock<t do
        clock=clock+1
        for _,n in ipairs(nodes) do n.tick() end
        flush()
    end
end
local function send()
    assert(nodes[5].send("N6","RAIL","OBSERVATION",{}, {priority=9}))
    flush()
end
nodes[6].on("RAIL",function() delivered=delivered+1 end)
nodes[5].onDelivery(function(_,s) if s=="DELIVERED" then acks=acks+1 end end)
link(5,1,1) link(6,4,1)
link(1,2,1) link(1,3,1) link(2,4,1) link(3,4,1)
advance(22) send()
assert(acks==1 and delivered==1)
local failed=tonumber(first:sub(2))
link(1,failed,nil) link(failed,4,nil)
advance(66) send()
assert(acks==2 and delivered==2 and first~="N"..failed)
link(1,5-failed,nil)
advance(112) send()
assert(delivered==2 and nodes[1].getStatus().counters.unreachable>0)
link(1,5-failed,1)
advance(142) send()
advance(152) -- allow a lost reverse ACK to be retried
assert(acks>=3 and acks==delivered)
local n=delivered
link(6,1,0.95) advance(155)
assert(nodes[6].getStatus().selectedTower=="N4")
link(6,1,0.5) advance(175) send()
assert(delivered==n+1 and acks==delivered)
link(5,1,nil) advance(215)
for i=1,150 do nodes[5].send("missing","TEST","TEXT",{}) end
assert(nodes[5].getStatus().pending==112)
advance(280)
assert(nodes[5].getStatus().pending==0)
local r=lib("routing").new("A",cfg)
local ad={origin="B",sequence=3,bootId="session"}
assert(r.acceptLSA(ad))
ad.sequence=1
assert(not r.acceptLSA(ad))
