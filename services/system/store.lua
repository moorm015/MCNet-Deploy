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
    local s=file.readAll()
    file.close()
    return s
end
function store.read(path) return store.parse(read(path)) end
function store.load(path)
    if not fs.exists(path) and fs.exists(path..".prev") then fs.move(path..".prev",path) end
    if fs.exists(path) then return store.read(path) end
    local tmp=path..".tmp"
    if fs.exists(tmp) then
        -- RC1 left complete first writes here on CraftOS 1.7. Only
        -- recover a complete data table when neither committed copy exists.
        local ok,data=pcall(store.read,tmp)
        assert(ok,"Inspect interrupted write "..tmp)
        fs.move(tmp,path)
        return data
    end
    return {}
end
function store.save(path,data)
    local tmp,old=path..".tmp",path..".prev"
    local ok,err=pcall(function()
        local dir=fs.getDir(path)
        if dir~="" and not fs.exists(dir) then fs.makeDir(dir) end
        -- CC 1.75 readAll strips the final line terminator. End at
        -- the closing brace so verification still requires exact equality.
        local s="return "..textutils.serialize(data)
        local f=assert(fs.open(tmp,"w"),"Cannot write "..tmp)
        local written,why=pcall(f.write,s)
        f.close()
        assert(written,why)
        assert(read(tmp)==s,"Incomplete write")
        if fs.exists(path) then
            if fs.exists(old) then fs.delete(old) end
            fs.move(path,old)
        end
        fs.move(tmp,path)
    end)
    if not ok then
        if not fs.exists(path) and fs.exists(old) then fs.move(old,path) end
        return false,tostring(err)
    end
    if fs.exists(old) then pcall(fs.delete,old) end
    return true
end
return store
