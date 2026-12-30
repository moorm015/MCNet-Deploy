local root, command, proposed = ...
local online = root==nil
-- Only generated kits prepend these locals. On CraftOS 1.7 the legacy
-- console can leave _G indexing itself, so never probe them online.
local revision=not online and revision or "d168c4238d4bf1fa9c870e930cb829c0e3b51d57"
local expected=not online and expected or {
    ["mcnet-manifest.lua"]=1776857180,
    ["startup.lua"]=977032573,
    ["kernel/boot.lua"]=2938623817,
    ["kernel/app_manager.lua"]=3067138199,
    ["services/ui/theme.lua"]=2815900975,
    ["services/ui/layout.lua"]=3668767697,
    ["services/ui/logos.lua"]=3244542183,
    ["services/ui/ui.lua"]=2363292055,
    ["services/ui/loading.lua"]=2234117233,
    ["services/ui/menu.lua"]=3025617955,
    ["services/system/settings.lua"]=798929581,
    ["services/system/device_config.lua"]=2449603513,
    ["services/system/diagnostics.lua"]=156705248,
    ["applications/system/console.lua"]=3909578666,
    ["applications/roles/generic.lua"]=2942792442,
    ["services/system/store.lua"]=3900672374,
    ["services/trains/interlocking.lua"]=1160466098,
    ["tests/trains/interlocking_test.lua"]=4084642576,
    ["services/trains/dispatch.lua"]=2237802753,
    ["tests/trains/dispatch_test.lua"]=4197264668,
    ["services/system/bench.lua"]=1540010843,
    ["tests/system/bench_test.lua"]=3811590332,
    ["services/system/profile.lua"]=2390820430,
    ["services/communications/packet.lua"]=1658935540,
    ["services/communications/frame.lua"]=1191960889,
    ["services/communications/network_config.lua"]=267398996,
    ["services/communications/routing.lua"]=2722209182,
    ["services/communications/network.lua"]=2875954256,
    ["services/communications/core_config.lua"]=1488385873,
    ["services/communications/contacts.lua"]=272782963,
    ["services/communications/messaging.lua"]=1838956282,
    ["drivers/modem.lua"]=4181863864,
    ["services/communications/core_client.lua"]=477770531,
    ["services/communications/core_server.lua"]=568445118,
    ["services/archive/archive_manager.lua"]=2854601373,
    ["applications/roles/server.lua"]=1543317715,
    ["services/system/idle_manager.lua"]=2582086106,
    ["applications/roles/pda.lua"]=348731516,
    ["applications/roles/tower.lua"]=817960943,
    ["services/system/display_config.lua"]=4284688366,
    ["services/ui/pixel.lua"]=792271528,
    ["services/trains/rail_config.lua"]=3220308629,
    ["services/trains/network_map.lua"]=2675715131,
    ["services/trains/line_map.lua"]=2827170512,
    ["services/trains/banner.lua"]=1286743911,
    ["services/trains/timetable.lua"]=4013630844,
    ["applications/roles/display.lua"]=423538576,
    ["services/trains/station_config.lua"]=3404315392,
    ["services/trains/platform_controller.lua"]=703508235,
    ["services/trains/station_controller.lua"]=895885629,
    ["services/trains/block_controller.lua"]=3904111954,
    ["services/trains/infrastructure.lua"]=983856652,
    ["applications/roles/station.lua"]=3368999933,
    ["applications/roles/archive_reader.lua"]=2718001009,
    ["tests/communications/packet_test.lua"]=252821191,
    ["tests/communications/frame_test.lua"]=2114192917,
    ["tests/communications/routing_test.lua"]=1230870526,
    ["tests/communications/messaging_test.lua"]=2526651900,
    ["tests/communications/network_test.lua"]=2250528405,
    ["tests/communications/mesh_test.lua"]=2666584804,
    ["tests/communications/core_services_test.lua"]=3700828987,
    ["tests/communications/contacts_test.lua"]=3806820413,
    ["tests/trains/platform_controller_test.lua"]=2888437996,
    ["tests/trains/station_controller_test.lua"]=1268215883,
    ["tests/trains/block_controller_test.lua"]=2230626169,
    ["tests/trains/infrastructure_test.lua"]=2268388705,
    ["tests/drivers/modem_test.lua"]=3722592447,
    ["tests/system/device_config_test.lua"]=3560381602,
    ["tests/system/display_config_test.lua"]=1408041147,
    ["tests/ui/layout_test.lua"]=2551083385,
}
local base="https://raw.githubusercontent.com/moorm015/MCNet-Deploy/"..revision.."/"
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
    local saved=readFile(p)
    -- CC 1.75 text handles omit the last LF. Require its byte on disk.
    if saved~=s and saved.."\n"==s and fs.getSize(p)==#s then saved=saved.."\n" end
    assert(saved==s,"Write verification failed "..p)
end
local function move(p,q)
    ensure(q)
    fs.move(p,q)
end
local function checked(name)
    local path=not online and fs.combine(root,name)
    local s
    local onDisk=path and fs.exists(path)
    if onDisk then s=readFile(path)
    else
        local url=online and base or readFile(fs.combine(root,"source.url")):match("^%s*(%S+)%s*$")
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
    -- HTTP and kit readAll can lose one terminal LF. Try exactly that
    -- byte only on mismatch, still requiring the original pinned Adler-32.
    if b*65536+a~=expected[name] and (not onDisk or fs.getSize(path)==#s+1) then
        a=(a+10)%65521
        b=(a+b)%65521
        s=s.."\n"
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
