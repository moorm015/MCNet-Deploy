local root, command, proposed, recovery = ...
-- This file also runs directly from the CraftOS shell, including offline.
local standalone = root=="rollback" and not command
if standalone then root,command=nil,"rollback" end
local online = root==nil
-- Only generated kits prepend these locals. On CraftOS 1.7 the legacy
-- console can leave _G indexing itself, so never probe them online.
local revision=not online and revision or "c0358671ec1c7431fd60999a86882983b8f1d46e"
local expected=not online and expected or {
    ["mcnet-manifest.lua"]=1816113248,
    ["startup.lua"]=4254385839,
    ["kernel/boot.lua"]=3236646497,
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
    ["applications/system/console.lua"]=3782869332,
    ["applications/roles/generic.lua"]=2942792442,
    ["services/system/store.lua"]=756150247,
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
    ["services/communications/contacts.lua"]=835339964,
    ["services/communications/messaging.lua"]=1185502602,
    ["drivers/modem.lua"]=4181863864,
    ["services/communications/core_client.lua"]=477770531,
    ["services/communications/core_server.lua"]=1477040552,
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
local cache = work .. "recover"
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
local function matches(p,s)
    if fs.getSize(p)~=#s then return false end
    local saved=readFile(p)
    -- The 1.75 text reader drops exactly one terminal line break.
    return saved==s or saved.."\n"==s
end
local function write(p,s)
    ensure(p)
    local f=assert(fs.open(p,"w"),"Cannot stage "..p)
    local ok,why=pcall(f.write,s)
    f.close()
    assert(ok,why)
    -- A buffered close can silently leave a truncated file on a full disk.
    assert(matches(p,s),"Write verification failed "..p.." ("..fs.getSize(p).."/"..#s.." bytes)")
end
local function move(p,q)
    ensure(q)
    assert(not fs.exists(q),"Occupied destination "..q)
    local ok,why=pcall(fs.move,p,q)
    if not ok then
        -- CC copies before deleting. Never use an incomplete backup.
        if fs.exists(p) and fs.exists(q) then fs.delete(q) end
        error(why,0)
    end
end
local function adler(s)
    local a,b=1,0
    for i=1,#s do
        a=(a+s:byte(i))%65521
        b=(a+b)%65521
    end
    return a,b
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
    local a,b=adler(s)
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
-- Low-space installs keep an undo record for code only. A line
-- range refers to the verified replacement. A + line is literal old text.
-- No scripts are executed to decode a backup.
local function contents(p)
    local s=readFile(p)
    if #s+1==fs.getSize(p) then s=s.."\n" end
    if #s==fs.getSize(p) then return s end
end
local function checksum(s)
    local a,b=adler(s)
    return b*65536+a
end
local function encode(old,new)
    local index,lines,record={},{},{}
    for line in (new.."\n"):gmatch("(.-)\n") do
        lines[#lines+1]=line
        index[line]=#lines
    end
    local first,last
    local function flush()
        if first then
            record[#record+1]=first..":"..last
            first,last=nil,nil
        end
    end
    for line in (old.."\n"):gmatch("(.-)\n") do
        if last and lines[last+1]==line then last=last+1
        else
            flush()
            first,last=index[line],index[line]
            if not first then record[#record+1]="+"..line end
        end
    end
    flush()
    return table.concat(record,"\n")
end
local function decode(record,new)
    local lines,old={},{}
    for line in (new.."\n"):gmatch("(.-)\n") do lines[#lines+1]=line end
    for line in (record.."\n"):gmatch("(.-)\n") do
        if line:sub(1,1)=="+" then old[#old+1]=line:sub(2)
        else
            local a,b=line:match("^(%d+):(%d+)$")
            assert(a and tonumber(b)<=#lines,"Invalid undo record")
            for i=tonumber(a),tonumber(b) do old[#old+1]=lines[i] end
        end
    end
    return table.concat(old,"\n")
end
local function restoreCode(entry,old)
    local p=entry.path
    if fs.exists(old) then
        assert(checksum(assert(contents(old)))==entry.undo,"Incomplete backup "..p)
        return
    end
    local current=assert(contents(p),"Cannot verify "..p)
    if checksum(current)==entry.undo then return end
    local data=decode(readFile(work.."undo/"..p),current)
    assert(checksum(data)==entry.undo,"Cannot reconstruct "..p)
    write(work.."restore",data)
    move(work.."restore",old)
end
local function rollback()
    assert(fs.exists(work.."owner") and readFile(work.."owner")=="MCNET2","Unknown recovery directory")
    local completed=not fs.exists(active)
    local journal=completed and previous or active
    assert(fs.exists(journal),"No recovery record")
    assert(completed or not fs.exists(previous),"Conflicting recovery records")
    local files=textutils.unserialize(readFile(journal))
    assert(type(files)=="table","Invalid recovery record")
    local seen,priorStartup={},false
    local count=0
    for i in pairs(files) do
        assert(type(i)=="number" and i>=1 and i%1==0,"Invalid recovery record")
        count=count+1
    end
    assert(count==#files,"Incomplete recovery record")
    -- Validate a completed transaction before consuming any part of it.
    for i,entry in ipairs(files) do
        local p=entry.path
        assert((safePath(p) or p==state or p==DEVICE_CONFIG) and not seen[p]
            and type(entry.had)=="boolean" and type(entry.replace)=="boolean","Invalid recovery entry")
        seen[p]=true
        if p=="startup" and entry.had then priorStartup=true end
        if completed and entry.had then
            local old=work.."old/"..p
            if entry.undo then
                local restored=decode(readFile(work.."undo/"..p),assert(contents(p)))
                assert(checksum(restored)==entry.undo,"Invalid recovery data "..p)
            else
                assert(fs.exists(old) and not fs.isDir(old),"Missing backup "..p)
                if entry.before then
                    assert(checksum(assert(contents(old)))==entry.before,"Damaged backup "..p)
                end
            end
        end
        if i%4==0 then sleep(0) end
    end
    if standalone and completed then
        assert(not seen[DEVICE_CONFIG],"Role change includes identity. Inspect the backup first.")
        assert(not seen.startup or priorStartup,"First installation has no previous system")
    end
    if completed then move(previous,active) end
    -- Yield during long TEST restores, including on slower LuaJ machines.
    for i=#files,1,-1 do
        if i%4==0 then sleep(0) end
        local entry=files[i]
        local p=entry.path
        assert(p==state or p==DEVICE_CONFIG or safePath(p))
        local old=work.."old/"..p
        if entry.undo then restoreCode(entry,old) end
        if fs.exists(old) or not entry.had then
            if entry.before then
                assert(checksum(assert(contents(old)))==entry.before,"Damaged backup "..p)
            end
            if fs.exists(p) then fs.delete(p) end
            if entry.had then move(old,p) end
        end
    end
    fs.delete(active)
    if fs.exists(cache) then fs.delete(cache) end
    if fs.exists(work.."undo") then fs.delete(work.."undo") end
    if fs.exists(work.."new") then fs.delete(work.."new") end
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
    assert(not d.computerID or d.computerID==os.getComputerID(),"Wrong computer ID. Check device.lua")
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
-- Only abandon uncommitted staging in our own workspace. Never discard
-- old/ or a recovery record. A failed RC1 download may occupy the disk.
local function clearStage()
    for _,p in ipairs({work.."new",work.."plan",work.."undo",work.."restore"}) do
        if fs.exists(p) then
            assert(pcall(fs.delete,p),"Cannot clear "..p..". Restart the game and retry.")
        end
    end
end
clearStage()
local payload,dirs={},{}
local required,largest=0,0
local function account(p,size)
    local dir=fs.getDir(p)
    while dir~="" and not dirs[dir] and not fs.exists(dir) do
        dirs[dir]=true
        required=required+500
        dir=fs.getDir(dir)
    end
    if size then
        required=required+math.max(500,size)
        largest=math.max(largest,size)
    end
end
if not fs.exists(marker) then account(marker,6) end
local function stage(p,data)
    assert(not fs.isDir(p),"Unexpected directory "..p)
    local had=fs.exists(p)
    if had and data and matches(p,data) then return end
    if had then
        assert(not fs.exists(work.."old/"..p),"Inspect previous backup "..p)
        account(work.."old/"..p)
        largest=math.max(largest,fs.getSize(p))
    end
    if data then
        account(p)
        account(work.."new/"..p,#data)
        payload[p]=data
    end
    local entry={path=p,had=had,replace=data~=nil}
    if had then
        local before=contents(p)
        if before then entry.before=checksum(before) end
    end
    changes[#changes+1]=entry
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
if recovery then
    if fs.exists(cache) then
        assert(matches(cache,recovery),"Inspect existing recovery file first")
    else account(cache,#recovery) end
end
local plan=textutils.serialize(changes)
account(work.."plan",#plan)
-- CC 1.75 charges at least 500 bytes per file/directory and a second
-- copy of the largest file during move, including rollback.
required=required+largest
local free=fs.getFreeSpace("")
if type(free)=="number" and free<required then
    -- Full staging will not fit. For changed code, pre-verify a compact
    -- rollback record and stage one replacement at a time. Reserve both
    -- transient copies and all positive growth, even during rollback.
    local originalPlan=#plan
    for i,entry in ipairs(changes) do
        local p=entry.path
        local new=payload[p]
        if entry.had and new and safePath(p) and p~="startup" and #new>500 then
            local old=contents(p)
            if old and not old:find("[^\t\n -~]") then
                local undo=encode(old,new)
                if #undo+500<math.min(#old,#new) then
                    assert(decode(undo,new)==old,"Undo verification failed "..p)
                    entry.undo,entry.before=checksum(old),nil
                    payload[work.."undo/"..p]=undo
                    account(work.."undo/"..p,#undo)
                    required=required-math.min(#old,#new)
                end
            end
        end
        if i%4==0 then sleep(0) end
    end
    plan=textutils.serialize(changes)
    required=required+largest+math.max(500,#plan)-math.max(500,originalPlan)
    if free<required then
        error("Need "..(required-free).." more bytes ("..required.." required, "..free.." free). Back up and free space before retrying.",0)
    end
end
if not fs.exists(marker) then write(marker,"MCNET2") end
local staged,problem=pcall(function()
    if recovery and not fs.exists(cache) then
        local saved,why=pcall(write,cache,recovery)
        if not saved then
            if fs.exists(cache) then fs.delete(cache) end
            error(why,0)
        end
    end
    for i,entry in ipairs(changes) do
        if entry.undo then
            local undo=work.."undo/"..entry.path
            write(undo,payload[undo])
        elseif entry.replace then write(work.."new/"..entry.path,payload[entry.path]) end
        if i%4==0 then sleep(0) end
    end
    write(work.."plan",plan)
    move(work.."plan",active)
end)
if not staged then clearStage() error(problem,0) end
local ok,reason=pcall(function()
    for i,entry in ipairs(changes) do
        local p=entry.path
        if entry.undo then write(work.."new/"..p,payload[p]) end
        if entry.had then
            if entry.before or entry.undo then
                assert(checksum(assert(contents(p)))==(entry.before or entry.undo),"Changed during sync: "..p)
            end
            move(p,work.."old/"..p)
        end
        if entry.replace then
            move(work.."new/"..p,p)
            assert(matches(p,payload[p]),"Activation verification failed "..p)
        end
        if entry.undo then
            local old=work.."old/"..p
            local recovered=decode(readFile(work.."undo/"..p),contents(p))
            assert(recovered==contents(old) and checksum(recovered)==entry.undo,"Backup verification failed "..p)
            fs.delete(old)
        end
        if i%4==0 then sleep(0) end
    end
    if command=="role" then
        local saved=dofile(DEVICE_CONFIG)
        for key,value in pairs(proposed) do
            assert(saved[key]==value,"Identity verification failed: "..key)
        end
    end
    move(active,previous)
end)
if not ok then rollback() error(reason,0) end
print("Verified release installed. Reboot, check and accept before next sync.")
