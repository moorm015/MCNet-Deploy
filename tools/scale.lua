local size, towers, width, base = ...
math.randomseed(42)
local function lib(name) return dofile("services/communications/"..name..".lua") end
local network,packet,frame,routing=lib("network"),lib("packet"),lib("frame"),lib("routing")
local client,server=lib("core_client"),lib("core_server")
local conf,settings=lib("network_config").default(),lib("core_config").default()
local nodes,peers,queue={},{},{}
local tx,rx,lsa,scans,burst=0,0,0,0,0
local function connect(a,b)
    peers[a][b],peers[b][a]=true,true
end
local function make(i)
    os.getComputerID=function() return i end
    local role=i<=towers and "TOWER" or i==towers+1 and "SERVER" or ({"PDA","STATION","DISPLAY","COMPUTER"})[1+i%4]
    local device={address=role=="SERVER" and "SRV-001" or role.."-"..i,type=role,computerID=i,region="A",version="test"}
    local driver={open=function() return true end,detect=function() return true end}
    function driver.send(channel,reply,f)
        tx=tx+1
        if f.kind=="LSA" then lsa=lsa+1 end
        queue[#queue+1]={i,f}
        return true
    end
    local router={new=function(...)
        local r=routing.new(...)
        local old=r.getNextHop
        r.getNextHop=function(...) scans=scans+1 return old(...) end
        return r
    end}
    local n=network.new{config=conf,device=device,packetLibrary=packet,frameLibrary=frame,routingLibrary=router,modemDriver=driver}
    local c=(role=="SERVER" and server or client).new(n,device,settings,"d/"..i)
    nodes[i]={net=n,core=c,device=device}
    peers[i]={}
    if i<=towers then
        if (i-1)%width~=0 then connect(i,i-1) end
        if i>width then connect(i,i-width) end
    else connect(i,i==towers+1 and math.ceil(towers/2) or (i*17)%towers+1) end
end
local function flush()
    local j=1
    while j<=#queue do
        assert(j<200000,"runaway")
        local from,f=unpack(queue[j])
        for dest in pairs(peers[from]) do
            rx=rx+1
            nodes[dest].net.handleEvent({"modem_message","back",4242,4242,f,500})
        end
        j=j+1
    end
    queue={}
end
for i=1,size do make(i) end
local warmTx,peak=0,0
for t=0,179 do
    clock=t
    if t==60 then
        warmTx=tx
        tx,rx,lsa,scans,writes,bytes=0,0,0,0,0,0
    end
    local before=tx
    for _,v in ipairs(nodes) do
        v.net.tick()
        if base or t%3==0 or v.device.type=="SERVER" then v.core.tick(false) end
    end
    flush()
    if t<60 then burst=math.max(burst,tx-before) else peak=math.max(peak,tx-before) end
end
local builds=0
for _,v in ipairs(nodes) do builds=builds+(v.net.getStatus().counters.routeBuilds or 0) end
local online=nodes[towers+1].core.getSnapshot().totals.devicesOnline
if not base then
    assert(online==size,"online "..online.."/"..size)
    local idleLimit=({[6]=250,[80]=width==2 and 15000 or 12000,[150]=20000,[300]=36000})[size]
    local peakLimit=({[6]=40,[80]=3000,[150]=3500,[300]=4500})[size]
    assert(tx<idleLimit and writes<=math.ceil(size/4) and burst<peakLimit and peak<peakLimit,"budget exceeded")
end
return warmTx,burst,tx,peak,rx,lsa,scans,writes,bytes,online,builds
