local dispatch=dofile("services/trains/dispatch.lua")
local t=10
local function now() return t end
local il=dofile("services/trains/interlocking.lua").new({
    sections={"A"},routes={line={blocks={"A"},points={"J"}}},maxAge=30},now)
local fleet={E1={location="S1",traction="ELECTRIC",ready=true,parked=true,tripsLeft=1}}
local d=dispatch.new(il,fleet,now)
local function service(kind)
    return {kind=kind,origin="S1",destination="S2",route="line",traction="ELECTRIC",
        platform="P1",dwellSeconds=3,gameMinute=30,maxAge=8,calling={"S2"}}
end
assert(#dispatch.berths(2,3,6)==36)
assert(il.inspect("A",false,false,true))
assert(d.request("normal",service("PASSENGER"),true))
assert(not d.request("vip",service("VIP"),false))
assert(d.request("vip",service("VIP"),true))
d.schedule()
assert(d.board("normal",1300).status=="WAITING")
assert(not d.berth("vip","WRONG") and d.berth("vip","E1"))
assert(d.board("vip",1439).clock=="23:59")
assert(d.board("vip",0).clock=="00:00" and not d.depart("vip",true))
t=13
assert(d.depart("vip",true) and not d.cancel("vip"))
assert(il.sample("A",1,true,false,"E1"))
assert(d.progress("vip","E1",1,"A",6))
assert(not d.progress("vip","E1",1,"A",20))
t=16
assert(d.board("vip",800).estimatedSeconds==3)
assert(not d.maintenance() and not d.request("extra",service("VIP"),true))
assert(d.cancel("normal"))
t=20
assert(d.board("vip",4).status=="OVERDUE")
t=22
assert(d.board("vip",5).status=="UNKNOWN")
assert(il.sample("A",2,false,false) and il.sample("A",3,false,true) and il.sample("A",4,false,false))
assert(d.arrive("vip","E1","S2",true) and not fleet.E1.ready)
assert(d.maintenance())
print("PASS - SIMULATION only. VIP, dwell, clock jumps, ETA, maintenance")
