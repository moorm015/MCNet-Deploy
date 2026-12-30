-- Bench only. All blocks, points and paths are local to this instance.
-- A route remains locked until the entire ordered movement is accounted for.
local block=dofile("services/trains/block_controller.lua")
local M={}
function M.new(layout,clock)
    local sections,locks,runs,completed={},{},{},{}
    local age=assert(layout.maxAge)
    local function fresh(s)
        return s.last and clock()>=s.last and clock()-s.last<=age
    end
    for _,id in ipairs(layout.sections) do
        assert(not sections[id])
        sections[id]={control=block.new({id=id}),seq=0}
    end
    local function fault(s)
        s.verified=false
        s.control.hold()
        if s.owner then runs[s.owner].fault=true end
        return false
    end
    local api={}
    function api.inspect(id,entry,exit,confirmed)
        local s=assert(sections[id])
        if s.owner or entry~=false or exit~=false or confirmed~=true then return false end
        s.control.update({entry=false,exit=false})
        s.control.forceReset(nil,"CLEAR")
        s.verified,s.last=true,clock()
        return true
    end
    function api.reserve(token,train,route)
        if type(token)~="string" or token=="" or completed[token] or type(train)~="string"
            or not train:match("^[A-Z0-9_%-]+$") then return false end
        local r=runs[token]
        if r then return r.train==train and r.route==route and not r.fault end
        local path=layout.routes[route]
        if not path or #path.blocks==0 then return false end
        for _,other in pairs(runs) do if other.train==train then return false end end
        for _,point in ipairs(path.points) do if locks[point] then return false end end
        local used={}
        for _,id in ipairs(path.blocks) do
            local s=sections[id]
            if not s or used[id] or s.owner or not s.verified or not fresh(s) or not s.control.isClear() then return false end
            used[id]=true
        end
        for _,point in ipairs(path.points) do locks[point]=token end
        for _,id in ipairs(path.blocks) do
            sections[id].owner=token
            assert(sections[id].control.reserve(train))
        end
        runs[token]={train=train,route=route,path=path,index=1}
        return true
    end
    function api.check(token)
        local r=runs[token]
        if not r or r.fault then return false end
        for _,id in ipairs(r.path.blocks) do
            local s=sections[id]
            if not fresh(s) or not s.verified or s.owner~=token then return fault(s) end
        end
        return true
    end
    function api.authorise(token,train,pointProof)
        if not api.check(token) then return false end
        local r=runs[token]
        if train~=r.train or pointProof~=true then return false end
        local id=r.path.blocks[r.index]
        if not id then return false end
        return sections[id].control.authoriseEntry(train)
    end
    function api.release(id)
        local s=sections[id]
        return s.owner~=nil and api.check(s.owner) and s.control.wantsRelease()
    end
    function api.sample(id,seq,entry,exit,identified)
        local s=assert(sections[id])
        if seq<=s.seq then return false end
        if seq~=s.seq+1 or type(entry)~="boolean" or type(exit)~="boolean" or not fresh(s) then return fault(s) end
        s.last,s.seq=clock(),seq
        local r=runs[s.owner]
        if (entry or exit) and (not r or r.path.blocks[r.index]~=id) then return fault(s) end
        if entry and (not identified or identified~=r.train) then return fault(s) end
        local state,events=s.control.update({entry=entry,exit=exit})
        if state.fault then return fault(s) end
        if r and entry then r.moving=true end
        for _,e in ipairs(events) do
            if e.type=="TRAIN_CLEARED" then r.index=r.index+1 end
        end
        return s.verified==true
    end
    function api.finish(token,cancel)
        if not api.check(token) then return false end
        local r=runs[token]
        if cancel then
            if r.moving then return false end
            for _,id in ipairs(r.path.blocks) do
                if sections[id].control.wantsRelease() then return false end
            end
            for _,id in ipairs(r.path.blocks) do assert(sections[id].control.cancelReservation(r.train)) end
        elseif r.index<=#r.path.blocks then return false end
        for _,id in ipairs(r.path.blocks) do sections[id].owner=nil end
        for _,point in ipairs(r.path.points) do locks[point]=nil end
        completed[token],runs[token]=true,nil
        return true
    end
    function api.map()
        local result={}
        for id,s in pairs(sections) do
            local state=s.control.getState()
            local known=s.verified and fresh(s) and (not s.owner or api.check(s.owner))
            result[id]={state=known and state.state or "UNKNOWN",reservation=s.owner,
                detected=known and state.occupied and state.trainId or nil}
        end
        return result
    end
    return api
end
return M
