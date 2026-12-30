-- Offline dispatcher prototype. No network, timer or physical actuator.
local M={}
function M.berths(sheds,sections,roads)
    local list={}
    for s=1,sheds do for zone=1,sections do for road=1,roads do
        list[#list+1]=string.format("S%d-%d-%02d",s,zone,road)
    end end end
    return list
end

function M.new(interlock,fleet,elapsed)
    local jobs,order,stop={},0,false
    local priority={PASSENGER=2,VIP=3,FREIGHT=1,RETURN=4}
    local api={}
    local function available(unit,traction)
        return unit and unit.parked==true and not unit.job and unit.ready==true
            and unit.traction==traction and unit.tripsLeft>0
    end
    function api.request(id,service,confirmed)
        if jobs[id] or not priority[service.kind] or confirmed~=true or
            (stop and service.kind~="RETURN") then return false end
        order=order+1
        jobs[id]={id=id,service=service,status="WAITING",order=order}
        return true
    end
    function api.schedule()
        local waiting={}
        for _,j in pairs(jobs) do
            if j.status=="WAITING" and (not stop or j.service.kind=="RETURN") then waiting[#waiting+1]=j end
        end
        table.sort(waiting,function(a,b)
            local x,y=priority[a.service.kind],priority[b.service.kind]
            return x>y or (x==y and a.order<b.order)
        end)
        for _,j in ipairs(waiting) do
            local service=j.service
            local chosen
            for id,u in pairs(fleet) do
                if available(u,service.traction) and u.location==service.origin and
                    (not chosen or (u.last or 0)<(fleet[chosen].last or 0)) then chosen=id end
            end
            if chosen and interlock.reserve(j.id,chosen,service.route) then
                fleet[chosen].job=j.id
                j.unit,j.status=chosen,"RESERVED"
            end
        end
    end
    function api.berth(id,observed)
        local j=jobs[id]
        if not j or j.status~="RESERVED" or observed~=j.unit then return false end
        j.readyAt=elapsed()+j.service.dwellSeconds
        j.status="DWELL"
        return true
    end
    function api.depart(id,proof)
        local j=jobs[id]
        if not j or (stop and j.service.kind~="RETURN") or j.status~="DWELL" or elapsed()<j.readyAt then return false end
        if not interlock.authorise(id,j.unit,proof) then return false end
        fleet[j.unit].parked=false
        j.status="AUTHORISED"
        return true
    end
    function api.progress(id,observed,seq,section,remaining)
        local j=jobs[id]
        if not j or (j.status~="AUTHORISED" and j.status~="RUNNING") or seq<=(j.seq or 0) then return false end
        local record=interlock.map()[section]
        if observed~=j.unit or not record or record.reservation~=id or record.detected~=observed then
            j.status="UNKNOWN"
            return false
        end
        j.section,j.seq,j.seen,j.status=section,seq,elapsed(),"RUNNING"
        j.eta=remaining and remaining>=0 and elapsed()+remaining or nil
        return true
    end
    function api.board(id,gameMinute)
        local j=assert(jobs[id])
        local s=j.service
        local elapsedNow=elapsed()
        local status=j.status
        if status=="RUNNING" and elapsedNow-j.seen>s.maxAge then status="UNKNOWN"
        elseif status=="RUNNING" and j.eta and elapsedNow>j.eta then status="OVERDUE" end
        return {clock=string.format("%02d:%02d",math.floor(gameMinute/60)%24,gameMinute%60),
            service=id,platform=s.platform,destination=s.destination,scheduled=s.gameMinute,
            route=s.route,calling=s.calling,status=status,lastDetection=j.section,
            estimatedSeconds=status=="RUNNING" and j.eta and j.eta-elapsedNow or nil}
    end
    function api.arrive(id,observed,location,parked)
        local j=jobs[id]
        if not j or j.status~="RUNNING" or observed~=j.unit or location~=j.service.destination
            or parked~=true or not interlock.finish(id) then return false end
        local u=fleet[observed]
        u.location,u.parked,u.job,u.last=location,true,nil,elapsed()
        u.tripsLeft=u.tripsLeft-1
        if u.tripsLeft<=0 then u.ready=false end
        j.status="ARRIVED"
        return true
    end
    function api.cancel(id)
        local j=jobs[id]
        if not j or (j.status~="WAITING" and j.status~="RESERVED" and j.status~="DWELL") then return false end
        if j.unit then
            if not interlock.finish(id,true) then return false end
            fleet[j.unit].job=nil
        end
        j.status="CANCELLED"
        return true
    end
    function api.maintenance()
        stop=true
        local exceptions={}
        for id,u in pairs(fleet) do
            if u.job or u.parked~=true or not u.location then exceptions[#exceptions+1]=id end
        end
        for id,s in pairs(interlock.map()) do
            if s.state~="CLEAR" or s.reservation then exceptions[#exceptions+1]=id end
        end
        return #exceptions==0,exceptions
    end
    return api
end
return M
