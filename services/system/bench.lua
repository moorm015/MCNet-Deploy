-- TEST-only interfaces. Inputs are supplied by a simulator, never by assumed mod methods.
local M={}
local function quantity(v)
    return type(v)=="number" and v>=0 and v<math.huge
end
function M.power(low,high,age)
    assert(0<low and low<high and high<=1 and age>0)
    local last,request,total,seconds,baseline
    local function sample(m,now)
        if not m or not quantity(m.capacity) or m.capacity==0 or not quantity(m.rf)
            or m.rf>m.capacity or not quantity(m.time) or now<m.time or now-m.time>age
            or (last and m.time<=last.time) then return {status="UNKNOWN"} end
        local level=m.rf/m.capacity
        if type(m.running)~="boolean" or m.fault then
            last,request=nil,nil
            return {status="FAULT",level=level}
        end
        if request==nil then request=m.running end
        if level<=low then request=true elseif level>=high then request=false end
        local out={status=request==m.running and "CONFIRMED" or "AWAIT FEEDBACK",
            reported=m.running,requested=request,level=level,rf=m.rf}
        if last and m.time-last.time<=age and m.capacity==last.capacity then
            local dt=m.time-last.time
            out.netPerSecond=(m.rf-last.rf)/dt
            if quantity(m.generated) and quantity(last.generated) and m.generated>=last.generated
                and quantity(m.used) and quantity(last.used) and m.used>=last.used then
                local used=m.used-last.used
                out.drawPerSecond=used/dt
                out.inputPerSecond=(m.generated-last.generated)/dt
                if quantity(m.ticks) and quantity(last.ticks) and m.ticks>last.ticks then
                    local ticks=m.ticks-last.ticks
                    out.inputPerTick=(m.generated-last.generated)/ticks
                    out.drawPerTick=used/ticks
                    out.netPerTick=(m.rf-last.rf)/ticks
                end
                total,seconds=(total or 0)+used,(seconds or 0)+dt
                baseline=baseline or last.time
                out.averageDemand,out.usage,out.since=total/seconds,total,baseline
            else total,seconds,baseline=nil,nil,nil end
            if out.netPerSecond<0 then
                out.emptySeconds=m.rf/-out.netPerSecond
                out.lowSeconds=math.max(0,m.rf-m.capacity*low)/-out.netPerSecond
            elseif out.netPerSecond>0 then
                out.rechargeSeconds=math.max(0,m.capacity*high-m.rf)/out.netPerSecond
            end
        else total,seconds,baseline=nil,nil,nil end
        last={}
        for k,v in pairs(m) do last[k]=v end
        return out
    end
    return sample
end

-- Counts are ingot equivalents. Only include accepted fuel and measured output.
function M.horizon(available,rate,processed,recovered)
    if not quantity(available) or not quantity(rate) or rate==0 then return nil end
    local yield
    if quantity(processed) and processed>0 and quantity(recovered) then yield=recovered/processed end
    return available/rate,yield
end

function M.freight(item,origin,destination,available)
    local orders={}
    assert(quantity(available) and origin~=destination)
    local api={}
    function api.reserve(id,name,from,to,n)
        if orders[id] or item~=name or origin~=from or destination~=to or not quantity(n)
            or n==0 or n%1~=0 or n>available then return false end
        available=available-n
        orders[id]={amount=n,state="RESERVED",delivered=0}
        return true
    end
    function api.loaded(id,actual)
        local order=orders[id]
        if not order or order.state~="RESERVED" or actual~=order.amount then return false end
        order.state="LOADED"
        return true
    end
    function api.dispatch(id,dispatcher,service)
        local o=orders[id]
        if not o or o.state~="LOADED" or service.kind~="FREIGHT" or service.origin~=origin
            or service.destination~=destination or not dispatcher.request(id,service,true) then return false end
        o.state="REQUESTED"
        return true
    end
    function api.receive(id,dispatcher,cumulative)
        local o=orders[id]
        if not o or (o.state~="REQUESTED" and o.state~="PARTIAL") or
            not quantity(cumulative) or cumulative%1~=0 or cumulative<=o.delivered or cumulative>o.amount
            or dispatcher.board(id,0).status~="ARRIVED" then return false end
        o.delivered=cumulative
        o.state=cumulative==o.amount and "DELIVERED" or "PARTIAL"
        return true,o.state
    end
    return api
end

-- Direct test events only. This does not authenticate players or verify physical distance.
function M.door(id,allow,range,duration,clock)
    assert(range>0 and duration>0)
    local expires,sequence=0,{}
    return {
        unlock=function(event)
            if event.kind~="DIRECT_BENCH" or event.door~=id or not allow[event.sender]
                or not quantity(event.distance) or event.distance>range or event.confirm~=true
                or not quantity(event.seq) or event.seq<=(sequence[event.sender] or 0)
                or not quantity(event.sent) or event.sent>clock() or clock()-event.sent>2 then return false end
            sequence[event.sender],expires=event.seq,clock()+duration
            return true
        end,
        open=function() return clock()<expires end,
        close=function() expires=0 end
    }
end
return M
