local m=dofile("services/system/bench.lua")
local power=m.power(0.10,0.97,10)
local s={time=0,capacity=1000,rf=90,running=false,generated=0,used=0,ticks=0}
assert(power(s,0).status=="AWAIT FEEDBACK")
s.time,s.rf,s.running,s.generated,s.used,s.ticks=5,290,true,400,200,80
local out=power(s,5)
assert(out.requested and out.usage==200 and out.drawPerTick==2.5 and out.drawPerSecond==40)
assert(out.netPerTick==2.5 and out.rechargeSeconds==17)
s.time,s.rf=10,985
assert(power(s,10).requested==false and power(s,25).status=="UNKNOWN")
assert(m.horizon(300,2,10,2)==150 and not m.horizon(nil,2))
local f=m.freight("sample","A","B",10)
assert(not f.reserve("F","other","A","B",5))
assert(f.reserve("F","sample","A","B",8) and not f.reserve("F","sample","A","B",1))
assert(not f.reserve("X","sample","A","B",3))
assert(not f.loaded("F",4) and f.loaded("F",8))
local mock={request=function() return true end,board=function() return {status="RUNNING"} end}
assert(f.dispatch("F",mock,{kind="FREIGHT",origin="A",destination="B"}))
assert(not f.receive("F",mock,5))
mock.board=function() return {status="ARRIVED"} end
local ok,state=f.receive("F",mock,5)
assert(ok and state=="PARTIAL" and not f.receive("F",mock,5))
assert(f.receive("F",mock,8) and not f.receive("F",mock,8))
local now=1
local door=m.door("bench",{PDA=true},3,2,function() return now end)
local event={door="bench",sender="PDA",confirm=true,seq=1,sent=1,kind="DATA"}
assert(not door.unlock(event))
event.kind="DIRECT_BENCH"
assert(not door.unlock(event))
event.distance=2
assert(door.unlock(event) and door.open() and not door.unlock(event))
now=5
event.seq=2
assert(not door.open() and not door.unlock(event))
print("PASS - simulated meters, stock, single shipment and access. No hardware.")
