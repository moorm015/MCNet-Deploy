-- Format 1: legacy "return " followed by a textutils table literal.
-- Parse data, including quoted strings and numeric keys, without compiling disk content.
local store={}
function store.parse(s)
    local i=1
    local function take(pattern)
        local a,b=s:find("^"..pattern,i)
        if a then i=b+1 return s:sub(a,b) end
    end
    local function space() take("%s*") end
    local escapes={n="\n",r="\r",t="\t",b="\b",f="\f",v="\v",a="\a"}
    local function value(depth)
        assert(depth<40,"Table too deep")
        space()
        if take("{") then
            local t,index={},1
            space()
            while not take("}") do
                local key
                if take("%[") then
                    key=value(depth+1)
                    space()
                    assert(take("%]%s*="))
                else
                    local field=take("[%a_][%w_]*%s*=")
                    if field then key=field:match("^[%w_]+")
                    else key=index index=index+1 end
                end
                assert((type(key)=="string" or type(key)=="number" or type(key)=="boolean") and t[key]==nil)
                t[key]=value(depth+1)
                space()
                if not take("[,;]") then assert(take("}")) break end
                space()
            end
            return t
        end
        local q=take("[\"']")
        if q then
            local pieces={}
            while true do
                local j=assert(s:find("["..q.."\\]",i))
                pieces[#pieces+1]=s:sub(i,j-1)
                i=j+1
                if s:sub(j,j)==q then return table.concat(pieces) end
                local code=take("%d%d?%d?")
                if code then pieces[#pieces+1]=string.char(tonumber(code))
                else
                    local c=assert(take("."))
                    pieces[#pieces+1]=escapes[c] or c
                end
            end
        end
        if take("true") then return true end
        if take("false") then return false end
        return assert(tonumber(take("[-+%d.eE]+") or ""),"Invalid data at "..i)
    end
    space()
    take("return%s+")
    local result=value(0)
    space()
    assert(i>#s and type(result)=="table","Invalid table")
    return result
end
local function read(path)
    local file=assert(fs.open(path,"r"),"Cannot read "..path)
    local ok,s=pcall(file.readAll)
    file.close()
    assert(ok and type(s)=="string","Cannot read "..path)
    return s
end
function store.read(path) return store.parse(read(path)) end

-- A leftover may be the only copy of a previous transaction. Never
-- truncate it when opening a new temporary file or rotating a backup.
local function preserve(path)
    if not fs.exists(path) then return end
    local dest=path..".recovery"
    local n=0
    while fs.exists(dest) do
        n=n+1
        dest=path..".recovery."..n
    end
    fs.move(path,dest)
    return dest
end

local function recover(path,validate)
    local empty=false
    local problems={}
    for _,suffix in ipairs({"",".prev",".tmp"}) do
        local name=path..suffix
        if fs.exists(name) then
            local ok,value=pcall(function()
                local size=fs.getSize(name)
                local s=read(name)
                if size==0 and s=="" then return nil end
                -- readAll joins lines and omits the last terminator. For
                -- imported CRLF files verify the raw bytes before accepting
                -- a larger discrepancy, even if a short prefix parses.
                assert(#s>0,"incomplete read")
                if size~=#s and size~=#s+1 then
                    local raw=assert(fs.open(name,"rb"),"incomplete read")
                    local ok,full=pcall(function()
                        local bytes={}
                        for i=1,size do bytes[i]=string.char(assert(raw.read())) end
                        return (table.concat(bytes):gsub("\r\n","\n"):gsub("\n$",""))
                    end)
                    raw.close()
                    assert(ok and full==s,"incomplete read")
                end
                local data=store.parse(s)
                if validate then assert(validate(data),"invalid records") end
                return data
            end)
            if ok and value then
                if suffix=="" then return value end
                local backup=preserve(path)
                fs.move(name,path)
                return value,"Recovered "..name..(backup and " (original: "..backup..")" or "")
            end
            if not ok then problems[#problems+1]=name.." "..tostring(value)
            elseif suffix=="" then empty=true end
        end
    end
    assert(#problems==0,table.concat(problems," / "))
    if empty then return {},"Empty file: "..path end
    return {}
end

function store.load(path) return recover(path) end

-- Boot services can run without writing or acknowledging unavailable data.
function store.open(path,validate)
    local ok,data,notice=pcall(recover,path,validate)
    if ok then return data,notice,false end
    return {},"Writes disabled. Back up and repair "..path.." then reboot. "..tostring(data),true
end

function store.save(path,data)
    local tmp,old=path..".tmp",path..".prev"
    local rotated=false
    local ok,err=pcall(function()
        local dir=fs.getDir(path)
        if dir~="" and not fs.exists(dir) then fs.makeDir(dir) end
        local s="return "..textutils.serialize(data)
        preserve(tmp)
        local f=assert(fs.open(tmp,"w"),"Cannot write "..tmp)
        local written,why=pcall(f.write,s)
        f.close()
        assert(written,why)
        assert(read(tmp)==s,"Incomplete write")
        if fs.exists(path) then
            if fs.getSize(path)==0 then
                preserve(path)
            else
                preserve(old)
                fs.move(path,old)
                rotated=true
            end
        end
        fs.move(tmp,path)
    end)
    if not ok then
        if rotated and not fs.exists(path) then pcall(fs.move,old,path) end
        return false,tostring(err)
    end
    if rotated then pcall(fs.delete,old) end
    return true
end
return store
