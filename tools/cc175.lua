-- Real CC filesystem and LuaJ, simulated HTTP, peripheral and timer events.
fs.exists,fs.isDir,fs.getSize,fs.getFreeSpace=exists,isDir,getSize,getFreeSpace
fs.move,fs.delete,fs.makeDir=moveFile,removeFile,makeDir
function fs.open(p,m)
    if m=="rb" then
        local s,i=binaryRead(p),0
        return {read=function() i=i+1 return s:byte(i) end,close=function() end}
    end
    if m=="r" then
        if not exists(p) then return end
        return {readAll=function() return diskRead(p) end,close=function() end}
    end
    local buf=m=="a" and exists(p) and diskRead(p).."\n" or ""
    return {write=function(s) buf=buf..s end,writeLine=function(s) buf=buf..s.."\n" end,
        close=function() diskWrite(p,buf) end}
end
local function put(p,s)
    local dir=fs.getDir(p)
    if dir~="" and not exists(dir) then makeDir(dir) end
    diskWrite(p,s)
    assert(getSize(p)==#s,p)
end
local function selected(src,role)
    local manifest=assert(loadstring(src["mcnet-manifest.lua"]))()
    local packages,files={},{}
    for _,list in ipairs({manifest.packages.default,manifest.packages.roles[role] or manifest.packages.roles.DEFAULT}) do
        for _,name in ipairs(list) do packages[name]=true end
    end
    for _,f in ipairs(manifest.files) do
        local tags=type(f.packages)=="table" and f.packages or {f.packages}
        for _,name in ipairs(tags) do
            if packages[name] then files[f.destination]=src[f.source] end
        end
        if not f.packages then files[f.destination]=src[f.source] end
    end
    return files
end
local noop=function() end
term={getSize=function() return 51,19 end,isColor=function() return true end,
      clear=noop,setCursorPos=noop,setBackgroundColor=noop,setTextColor=noop,
      write=noop,current=function() return {} end,redirect=noop}
write=noop
read=function() return "" end
keys={enter=28}
os.startTimer=function() return 42 end
os.pullEventRaw=function() return "timer",42 end
os.pullEvent=function() return coroutine.yield("wait") end
os.getComputerLabel=function() return "Fixture" end
os.setComputerLabel=noop
os.getComputerID=function() return 47 end
peripheral={getNames=function() return {} end,getType=noop}
redstone={setBundledOutput=noop,getBundledInput=function() return 0 end}
fs.list=function() return {} end
_G.disk={isPresent=function() return false end}
parallel={waitForAny=function(...)
    for _,task in ipairs({...}) do
        local c=coroutine.create(task)
        local ok,msg=coroutine.resume(c)
        assert(ok and coroutine.status(c)=="suspended",msg or "task returned")
    end
    coroutine.yield("ready")
end}
local function boot()
    local c=coroutine.create(function() return os.run({},"startup") end)
    local ok,msg=coroutine.resume(c)
    assert(ok and msg=="ready",tostring(msg))
end
local function installer(src)
    local code=src["installer/install.lua"]
    local pin=code:match('or "(%x+)"')
    local prefix="https://raw.githubusercontent.com/moorm015/MCNet-Deploy/"..pin.."/"
    http={get=function(url)
        assert(url:sub(1,#prefix)==prefix,url)
        local s=assert(src[url:sub(#prefix+1)],url)
        return {readAll=function() return (s:gsub("\n$","")) end,close=noop}
    end}
    return assert(loadstring(code,"@.mcnet-installer.lua"))
end
local mail=".mcnet/messages.lua"
local valid="return "..textutils.serialize({inbox={{id="I",unread=true,text="saved mail"}},
    outbox={{id="O",status="SUBMITTING",text="pending",from="TST-047",to="PC-7",day=3,time=3.25},
            {id="S",status="STORED"},{id="D",status="DELIVERED"}}})
local function seed(role,capacity,src)
    newDisk(capacity)
    local files=selected(src,role)
    for p,s in pairs(files) do
        if src==legacy then s=s:gsub("\n$","") end
        put(p,s)
    end
    local identity={type=role,address=role=="TEST" and "TST-047" or role.."-047",
        computerID=47,systemName="Fixture",friendlyName="Desk"}
    local data={
        [".mcnet/device.lua"]="return "..textutils.serialize(identity),
        [".mcnet/settings.lua"]="return {bootTarget='console',theme='amber',animations=false}",
        [".mcnet/contacts.lua"]='return {contacts={{name="Sam",address="PC-7"}}}',
        [".mcnet/network.lua"]="return {channel=4567,preferredTower='WEST',lsaInterval=8}",
        [".mcnet/core.lua"]="return {coreAddress='SRV-001',heartbeatInterval=8}"
    }
    for p,s in pairs(data) do put(p,s) end
    put(".mcnet/install_state.lua","return {version='0.10.0'}")
    put(mail,valid)
    return function(rollback)
        for p,s in pairs(data) do assert(diskRead(p)==s,p) end
        if rollback then
            for p,s in pairs(files) do
                if src==legacy then s=s:gsub("\n$","") end
                assert(getSize(p)==#s and diskRead(p)==s:gsub("\n$",""),p)
            end
        end
    end
end

seed("PDA",1000000,rc1)
put(mail,"")
local progress
write=function(s) if s:match("^%d+%%$") then progress=s end end
local ok,err=pcall(dofile,"kernel/boot.lua")
print("RC1 PDA",progress,err)
assert(not ok and progress=="45%" and err:find("store.lua:59: Invalid data at 1",1,true))
write=noop
local target=".mcnet-update/new/services/communications/core_server.lua"
local verify=seed("TEST",1000000,legacy)
put(".mcnet-installer.lua",rc1["installer/install.lua"])
-- Leave just 26 KB for this file. Use the real buffered writer, not a
-- mocked exception, to reproduce the RC1 close/verification failure.
local open=fs.open
fs.open=function(p,m)
    if p==target and m=="w" then
        put("fixture-data",string.rep("x",getFreeSpace("")-26000))
    end
    return open(p,m)
end
ok,err=pcall(installer(rc1))
fs.open=open
print("RC1 TEST",err,getSize(target),getFreeSpace(""))
assert(not ok and err:find(".mcnet-installer.lua:105: Write verification failed "..target,1,true))
assert(not exists(".mcnet-update/active"))
verify(true)
remount(1000000)
removeFile(".mcnet-installer.lua") -- Legacy console removes its download after failure.
ok,err=pcall(installer(source))
print("RC2 capacity",ok,err)
assert(ok,err)
assert(exists(".mcnet-update/undo/services/communications/core_server.lua"))
local extra=diskRead("fixture-data")
assert(#extra>0 and not exists(target))
for p,s in pairs(selected(source,"TEST")) do
    assert(getSize(p)==#s and diskRead(p)==s:gsub("\n$",""),p)
end
boot()
boot()
installer(source)(nil,"rollback")
verify(true)
assert(diskRead("fixture-data")==extra)
-- Fail after previous files have already switched to compact backups.
local failed=false
fs.move=function(a,b)
    if a==target and not failed then
        failed=true
        put(b,"incomplete")
        error("interrupted copy",0)
    end
    moveFile(a,b)
end
ok,err=pcall(installer(source))
fs.move=moveFile
assert(failed and not ok and err:find("interrupted copy"),err)
assert(not exists(".mcnet-update/active") and not exists(".mcnet-update/previous"))
verify(true)
assert(diskRead("fixture-data")==extra)
put("more-data",string.rep("z",getFreeSpace("")-20000))
ok,err=pcall(installer(source))
assert(not ok and err:find("more bytes") and not exists(target))
verify(true)

for _,role in ipairs({"TEST","PDA","COMPUTER","ARCHIVE","UNKNOWN","SERVER","STATION","TOWER","DISPLAY"}) do
    local check=seed(role,1000000,legacy)
    put(".mcnet-installer.lua",source["installer/install.lua"])
    if role=="PDA" then put(mail,"") end
    print("Upgrade",role,getFreeSpace(""))
    installer(source)()
    for p,s in pairs(selected(source,role)) do
        assert(getSize(p)==#s and diskRead(p)==s:gsub("\n$",""),p)
    end
    boot()
    boot()
    check()
    if role=="PDA" then
        assert(getSize(mail)==0 and diskRead(".mcnet/supervisor.log"):find("Empty file"))
        put(mail,"return {inbox={")
        boot()
        assert(diskRead(".mcnet/supervisor.log"):find("Writes disabled"))
        assert(diskRead(mail)=="return {inbox={")
        put(mail..".prev","return {inbox={false}}")
        put(mail..".tmp",(valid:gsub("\n","\r\n")).."\r\n")
        boot()
        assert(diskRead(mail..".recovery")=="return {inbox={")
        boot()
    end
    local m=dofile(mail)
    assert(#m.inbox==1 and m.inbox[1].text=="saved mail" and #m.outbox==3)
    assert(m.outbox[1].id=="O" and m.outbox[1].packetId and m.outbox[1].text=="pending")
    assert(m.outbox[2].status=="STORED" and m.outbox[3].status=="DELIVERED")
    installer(source)(nil,"rollback")
    check(true)
    boot()
    assert(dofile(mail).inbox[1].text=="saved mail")
end
-- A failed RC1 PDA can retain its previous transaction. Restore that
-- version before applying RC2 so the original rollback remains available.
local prior=seed("PDA",1000000,legacy)
put(mail,"")
installer(rc1)()
local update=installer(source)
assert(exists(".mcnet-update/previous"))
update(nil,"rollback")
prior(true)
update()
boot()
assert(getSize(mail)==0)
update(nil,"rollback")
prior(true)
local check=seed("ARCHIVE",1000000,rc1)
installer(source)()
boot()
installer(source)(nil,"rollback")
check(true)
local function verifyTimings()
    seed("TEST",1000000,source)
    local profile=dofile("services/system/profile.lua")
    profile.apply(false)
    local network=dofile(".mcnet/network.lua")
    local core=dofile(".mcnet/core.lua")
    assert(network.channel==4567 and network.preferredTower=="WEST" and network.lsaInterval==90)
    assert(core.coreAddress=="SRV-001" and core.heartbeatInterval==30)
    assert(dofile(".mcnet/device.lua").address=="TST-047")
    profile.apply(true)
    assert(dofile(".mcnet/network.lua").lsaInterval==8)
    assert(dofile(".mcnet/core.lua").heartbeatInterval==8)
    local d=dofile(".mcnet/device.lua")
    assert(d.systemName=="Fixture" and d.friendlyName=="Desk" and d.type=="TEST" and d.computerID==47)
end
verifyTimings()
print("PASS CC 1.75")
