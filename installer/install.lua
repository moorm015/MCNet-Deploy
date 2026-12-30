-- MCNet offline installer 2.0. tools/kit.py prefixes the trusted release index.
local root, command, proposed = ...
assert(expected and revision and root, "Run the pinned kit bootstrap with its directory")
local DEVICE_CONFIG = ".mcnet/device.lua"
local state = ".mcnet/install_state.lua"
local work = ".mcnet-update/"
local active = work .. "active"
local previous = work .. "previous"
local function safePath(p)
    return type(p)=="string" and p:match("^[%w_/%.%-]+$") and not p:match("^[/%.]") and not p:find("..",1,true)
end
local function readFile(p)
    local f=assert(fs.open(p,"r"),"Missing "..p)
    local s=f.readAll()
    f.close()
    return s
end
local function ensure(p)
    local d=fs.getDir(p)
    if d~="" and not fs.exists(d) then fs.makeDir(d) end
end
local function write(p,s)
    ensure(p)
    local f=assert(fs.open(p,"w"),"Cannot stage "..p)
    f.write(s)
    f.close()
    assert(readFile(p)==s,"Write verification failed "..p)
end
local function move(p,q)
    ensure(q)
    fs.move(p,q)
end
local function checked(name)
    local path=fs.combine(root,name)
    local s
    if fs.exists(path) then s=readFile(path)
    else
        local url=readFile(fs.combine(root,"source.url")):match("^%s*(%S+)%s*$")
        assert(url and url:match("^https?://") and url:sub(-1)=="/","Invalid kit URL")
        assert(http and http.get,"HTTP unavailable")
        local response=assert(http.get(url..name),"Kit download failed "..name)
        s=response.readAll()
        response.close()
    end
    s=s:gsub("\r\n","\n")
    local a,b=1,0
    for i=1,#s do
        a=(a+s:byte(i))%65521
        b=(a+b)%65521
    end
    assert(b*65536+a==expected[name],"Wrong kit file "..name)
    assert(loadstring(s,"@"..name))
    return s
end
local function rollback()
    if not fs.exists(active) then
        assert(fs.exists(previous),"No recovery record")
        move(previous,active)
    end
    local files=textutils.unserialize(readFile(active))
    assert(type(files)=="table","Invalid recovery record")
    for i=#files,1,-1 do
        local entry=files[i]
        local p=entry.path
        assert(p==state or p==DEVICE_CONFIG or safePath(p))
        local old=work.."old/"..p
        if fs.exists(old) or not entry.had then
            if fs.exists(p) then fs.delete(p) end
            if entry.had then move(old,p) end
        end
    end
    fs.delete(active)
    if os.setComputerLabel and fs.exists(DEVICE_CONFIG) then
        local d=dofile(DEVICE_CONFIG)
        if d.systemName then os.setComputerLabel(d.systemName) end
    end
    print("Code restored. Check saved device role before reboot.")
end
if command=="rollback" then rollback() return end
assert(not fs.exists(active),"Interrupted install. Use rollback first.")
if command=="accept" then
    assert(fs.exists(previous) and readFile(work.."owner")=="MCNET2","No completed update")
    fs.delete(".mcnet-update")
    print("Previous code backup released")
    return
end
assert(not fs.exists(previous),"Check previous install, then accept or rollback")
assert(command==nil or (command=="role" and type(proposed)=="table"),"Unknown operation")
local function loadDeviceRole()
    if not fs.exists(DEVICE_CONFIG) then
        return nil
    end

    local loaded, device = pcall(dofile, DEVICE_CONFIG)

    if not loaded
        or type(device) ~= "table"
        or type(device.type) ~= "string"
    then
        return nil
    end

    local role = string.upper(device.type)

    if role == "" or role == "UNKNOWN" then
        return nil
    end

    return role
end

local function addPackage(set, value)
    if type(value) == "string" and value ~= "" then
        set[string.upper(value)] = true
    end
end

local function addPackageList(set, values)
    if type(values) == "string" then
        addPackage(set, values)
        return
    end

    if type(values) ~= "table" then
        return
    end

    for _, value in ipairs(values) do
        addPackage(set, value)
    end
end

local function selectedPackages(manifest, role)
    -- No package table means the existing full-manifest behaviour.
    if type(manifest.packages) ~= "table" then
        return nil
    end

    local selected = {}

    addPackageList(selected, manifest.packages.default)

    local roles = manifest.packages.roles

    if type(roles) == "table" then
        if role and roles[role] then
            addPackageList(selected, roles[role])
        elseif roles.DEFAULT then
            addPackageList(selected, roles.DEFAULT)
        end
    end

    return selected
end

local function entrySelected(entry, packages)
    if not packages then
        return true
    end

    -- Untagged files stay installed during migration. Once we update the
    -- manifest, every role-specific file will receive a package tag.
    if entry.packages == nil then
        return true
    end

    if type(entry.packages) == "string" then
        return packages[string.upper(entry.packages)] == true
    end

    if type(entry.packages) ~= "table" then
        return false
    end

    for _, name in ipairs(entry.packages) do
        if type(name) == "string"
            and packages[string.upper(name)]
        then
            return true
        end
    end

    return false
end

local function selectFiles(manifest, packages)
    local selected = {}
    local unselected = {}

    for index, entry in ipairs(manifest.files) do
        if type(entry) ~= "table" then
            return nil, nil,
                "Invalid manifest entry " .. tostring(index)
        end

        if not safePath(entry.source)
            or not safePath(entry.destination)
        then
            return nil, nil,
                "Unsafe manifest path in entry " .. tostring(index)
        end

        if entrySelected(entry, packages) then
            table.insert(selected, entry)
        else
            table.insert(unselected, entry)
        end
    end

    if #selected == 0 then
        return nil, nil,
            "No files were selected for this device"
    end

    return selected, unselected
end

local function getPackageNames(packages)
    local result = {}

    if not packages then
        return result
    end

    for name, enabled in pairs(packages) do
        if enabled then
            table.insert(result, name)
        end
    end

    table.sort(result)
    return result
end


local manifest=assert(loadstring(checked("mcnet-manifest.lua")))()
local role=loadDeviceRole()
if fs.exists(DEVICE_CONFIG) then
    local ok,d=pcall(dofile,DEVICE_CONFIG)
    assert(ok and type(d)=="table" and type(d.type)=="string","Repair identity first")
end
if command=="role" then
    assert(proposed.type and proposed.address and proposed.computerID==os.getComputerID(),"Invalid proposed role")
    role=proposed.type
end
local packages=selectedPackages(manifest,role)
local files,unused,why=selectFiles(manifest,packages)
assert(files,why)
print("MCNet "..manifest.version.." "..revision:sub(1,12).." "..(role or "DEFAULT"))
local changes,installed={},{}
local marker=work.."owner"
assert(not fs.exists(".mcnet-update") or (fs.exists(marker) and readFile(marker)=="MCNET2"),
    "Unrecognised update directory")
write(marker,"MCNET2")
local function stage(p,data)
    assert(not fs.isDir(p),"Unexpected directory "..p)
    local new=work.."new/"..p
    if data then write(new,data) end
    changes[#changes+1]={path=p,had=fs.exists(p),replace=data~=nil}
end
for i,item in ipairs(files) do
    installed[i]=item.destination
    stage(item.destination,checked(item.source))
    if i%4==0 then sleep(0) end
end
assert(installed[1]=="startup","Supervisor must activate first")
for _,item in ipairs(unused) do
    if fs.exists(item.destination) then stage(item.destination) end
end
for _,p in ipairs(manifest.remove or {}) do
    if safePath(p) and fs.exists(p) then stage(p) end
end
if command=="role" then stage(DEVICE_CONFIG,"return "..textutils.serialize(proposed)) end
stage(state,"return "..textutils.serialize({
    name=manifest.name,version=manifest.version,protocol=manifest.protocol,
    revision=revision,entrypoint=manifest.entrypoint,files=#files,installedFiles=installed,
    role=role or "UNCONFIGURED",packages=getPackageNames(packages),modular=true,
    computerID=os.getComputerID()
}))
write(work.."plan",textutils.serialize(changes))
move(work.."plan",active)
local ok,reason=pcall(function()
    for _,entry in ipairs(changes) do
        local p=entry.path
        if entry.had then move(p,work.."old/"..p) end
        if entry.replace then move(work.."new/"..p,p) end
    end
    move(active,previous)
end)
if not ok then rollback() error(reason,0) end
print("Verified release installed. Reboot, check and accept before next sync.")
