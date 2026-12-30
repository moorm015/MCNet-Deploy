-- No physical output. A/B and X are synthetic resources.
local interlock=dofile("services/trains/interlocking.lua")
local layout={sections={"A","B"},maxAge=3,routes={
    east={blocks={"A"},points={"X"}},west={blocks={"B"},points={"X"}},
    through={blocks={"A","B"},points={}}
}}
local now=0
local function new()
    local c=interlock.new(layout,function() return now end)
    assert(c.map().A.state=="UNKNOWN")
    assert(not c.reserve("r","TRN1","east"))
    assert(c.inspect("A",false,false,true) and c.inspect("B",false,false,true))
    return c
end
local c=new()
assert(c.reserve("r","TRN1","east") and not c.reserve("vip","TRN2","west"))
assert(not c.authorise("r","TRN1",false))
assert(c.finish("r",true) and not c.reserve("r","TRN1","east"))
assert(c.reserve("through","TRN1","through"))
for _,id in ipairs(layout.sections) do
    assert(c.authorise("through","TRN1",true) and c.release(id))
    assert(c.sample(id,1,true,false,"TRN1") and not c.release(id))
    assert(c.map()[id].detected=="TRN1" and not c.finish("through"))
    assert(not c.sample(id,1,true,false,"TRN1"))
    assert(c.sample(id,2,false,false))
    assert(c.sample(id,3,false,true))
    assert(c.sample(id,4,false,false))
end
assert(c.finish("through"))
c=new()
assert(c.reserve("new","T","east") and c.authorise("new","T",true))
assert(not c.sample("A",1,true,false,nil))
assert(c.map().A.state=="UNKNOWN" and not c.release("A"))
c=new()
assert(c.reserve("new","T","east") and c.authorise("new","T",true))
now=4
assert(not c.release("A") and not c.finish("new",true))
assert(not c.reserve("vip","VIP","west"))
local cfg=dofile("services/trains/station_config.lua").normalise({platforms={{id="P1",approachTimeout=5,departureTimeout=6}}})
assert(cfg.platforms[1].approachTimeout==5 and cfg.platforms[1].departureTimeout==6)
local p=dofile("services/trains/platform_controller.lua").new()
p.update({}) p.update({d1=true}) p.update({d1=true,d2=true}) p.update({d2=true})
assert(p.update({d3=true}).state=="FAULT")
print("PASS - simulated route locks, stale state, identity and station guards")
