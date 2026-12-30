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
term={setCursorBlink=noop,getSize=function() return 51,19 end,isColor=function() return true end,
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
        assert(ok,msg)
        if coroutine.status(c)=="dead" then return end
    end
    coroutine.yield("ready")
end}
local function boot()
    setmetatable(_G,nil) -- discard legacy os.run metatable across simulated boots
    local c=coroutine.create(function() return os.run({},"startup") end)
    local ok,msg=coroutine.resume(c)
    assert(ok and msg=="ready",tostring(msg))
end
local base="https://raw.githubusercontent.com/moorm015/MCNet-Deploy/"
local function web(src,filter)
    local code=src["installer/install.lua"]
    local engine=src["installer/recover.lua"] or code
    local pin=engine:match('or "(%x+)"')
    local prefix=base..pin.."/"
    http={get=function(url)
        local name
        if url==base.."main/installer/install.lua" then name="installer/install.lua"
        elseif src["installer/recover.lua"] and url==base..code:match('local pin="(%x+)"').."/installer/recover.lua" then
            name="installer/recover.lua"
        else
            assert(url:sub(1,#prefix)==prefix,url)
            name=url:sub(#prefix+1)
        end
        local s=assert(src[name],name):gsub("\n$","")
        if filter then s=filter(name,s) end
        if not s then return nil,"Could not connect" end
        return {readAll=function() return s end,close=noop}
    end}
end
local function installer(src)
    web(src)
    return assert(loadstring(src["installer/install.lua"],"@.mcnet-installer.lua"))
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

do
-- Drive the installed startup, kernel, app manager and console via CraftOS
-- events. Keep program downloads separate from the legacy menu's disk file.
local function menu(events,answers)
    local output,reboot={},false
    local oldPrint,oldError,oldRead,oldPull=print,printError,read,os.pullEvent
    print=function(s) output[#output+1]=tostring(s) end
    printError=print
    os.reboot=function() reboot=true coroutine.yield("reboot") end
    os.pullEvent=function()
        if #events>0 then return "char",table.remove(events,1) end
        return coroutine.yield("wait")
    end
    read=function() return table.remove(answers,1) or "" end
    boot()
    print,printError,read,os.pullEvent=oldPrint,oldError,oldRead,oldPull
    local transcript=table.concat(output,"\n")

    assert(#events==0 and #answers==0,transcript)
    return reboot,transcript
end
local function proposal()
    return menu({"2","2"},{"TWR-069","TERST","TERST","HOME","MCNet","y","ACCEPT","y"})
end

os.getComputerID=function() return 69 end
newDisk(1000000)
installer(rc2)()
web(rc2)
local saved,notice=proposal()
assert(not saved and notice:find("Previous code backup released") and not exists(".mcnet/device.lua"))
assert(menu({"1"},{""}))
boot()
local function identity() return dofile("services/system/device_config.lua").load() end
local missing=identity()
print("RC2 after ACCEPT and sync",missing.systemName,missing.type,missing.status)
assert(missing.systemName=="MCNET-69" and missing.type=="UNKNOWN" and missing.status=="OFFLINE")
-- Upgrade this same unconfigured RC2 computer, then configure it in RC3.
web(source)
assert(not menu({"1"},{"ACCEPT","y"}))
assert(menu({"1"},{""}))
boot()
assert(proposal())
for i=1,2 do
    remount(1000000)
    boot()
    local d=identity()
    assert(d.systemName=="TERST" and d.computerID==69 and d.type=="TOWER" and d.address=="TWR-069")
end
print("PASS RC2 default recovered by RC3 menu and configuration")
os.getComputerID=function() return 47 end


-- Full legacy menu, not direct installer calls. Leave 18 KB including
-- abandoned staging from a failed RC1 installation.
local function legacyDisk()
    local check=seed("TEST",1000000,legacy)
    put(".mcnet-update/owner","MCNET2")
    put(".mcnet-update/new/services/communications/core_server.lua",string.rep("x",24576))
    put(".mcnet-update/new/old-stage",string.rep("x",237000))
    local extra=string.rep("u",getFreeSpace("")-18000)
    put("fixture-data",extra)
    return function(rollback)
        assert(diskRead("fixture-data")==extra)
        check(rollback)
    end
end
local function checkMail()
    local m=dofile(mail)
    assert(#m.inbox==1 and m.inbox[1].id=="I" and m.inbox[1].text=="saved mail" and m.inbox[1].unread)
    assert(#m.outbox==3 and m.outbox[1].id=="O" and m.outbox[1].text=="pending")
    assert(m.outbox[2].status=="STORED" and m.outbox[3].status=="DELIVERED")
end
local function offline(path)
    http=nil
    assert(os.run({},path,"rollback"),"Offline rollback failed")
    assert(not exists(".mcnet-update/previous") and not exists(".mcnet-update/active"))
end
local function twice()
    for i=1,2 do
        remount(1000000)
        boot()
        checkMail()
    end
end
assert(#source["installer/install.lua"]<2048)
for _,bad in ipairs({"installer/install.lua","installer/recover.lua","kernel/boot.lua","unavailable","checksum"}) do
    local check=legacyDisk()
    web(source,function(name,s)
        if name==bad then return s:sub(1,math.floor(#s/2)) end
        if bad=="unavailable" then return nil end
        if bad=="checksum" and name=="installer/recover.lua" then return "!"..s:sub(2) end
        return s
    end)
    local restarted,transcript=menu({"1"},{})
    assert(not restarted and not exists(".mcnet-update/active") and not exists(".mcnet-update/previous"),transcript)
    assert(transcript:find("Downloading standalone installer"))
    assert(not transcript:find("Verified release installed"),transcript)
    if bad=="checksum" then assert(transcript:find("Installer checksum failed"),transcript) end
    if bad=="kernel/boot.lua" then assert(transcript:find("Wrong kit file"),transcript) end
    if bad=="installer/recover.lua" then assert(transcript:find("Incomplete installer download"),transcript) end
    check(true)
    checkMail()
    print("Legacy refused",bad)
end
local checkFull=seed("TEST",1000000,legacy)
put("keep",string.rep("u",getFreeSpace("")-18000))
web(source)
local fullRestart,fullMessage=menu({"1"},{})
assert(not fullRestart and fullMessage:find("more bytes") and not exists(".mcnet-update/active"),fullMessage)
checkFull(true)
checkMail()
print("PASS full TEST disk safely refused",getFreeSpace(""))
local priorTest=legacyDisk()
local size
local remove=fs.delete
fs.delete=function(p)
    if p==".mcnet-installer.lua" then size=getSize(p) end
    remove(p)
end
web(rc2)
local reboot,log=menu({"1"},{})
fs.delete=remove
print("RC2 on v0.10.0 menu",size,log)
assert(not reboot and size==16384 and log:find("Downloaded 19567 bytes.",1,true))
assert(log:find("477:",1,true) and log:find("476",1,true))
priorTest(true)
remount(1000000)
local after=priorTest
web(source)
local restarted,report=menu({"1"},{})
assert(restarted and report:find("Verified release installed") and not exists(".mcnet-installer.lua"),report)
assert(exists(".mcnet-update/recover"))
twice()
after()
local journal=diskRead(".mcnet-update/previous")
local ignored,blocked=menu({"1"},{""})
assert(not ignored and blocked:find("Check previous install") and diskRead(".mcnet-update/previous")==journal)
after()

local oldBoot=".mcnet-update/old/startup"
local savedBoot=diskRead(oldBoot)
local sizeBefore=getSize(oldBoot)
put(oldBoot,"damaged fixture")
http=nil
local errorText,originalError=nil,printError
printError=function(e) errorText=tostring(e) end
assert(not os.run({},".mcnet-update/recover","rollback"))
printError=originalError
assert(errorText:find("Damaged backup startup"),errorText)
assert(diskRead(".mcnet-update/previous")==journal and not exists(".mcnet-update/active"))
put(oldBoot,savedBoot..(sizeBefore>#savedBoot and "\n" or ""))
after()
offline(".mcnet-update/recover")
twice()
after(true)
print("PASS legacy TEST menu, two reboots and offline rollback")

-- A PDA with the old journal has no retained installer. Simulate a new
-- file transferred separately into the computer folder while stopped.
local pda=seed("PDA",1000000,legacy)
web(rc1)
assert(menu({"1"},{}))
assert(exists(".mcnet-update/previous") and not exists(".mcnet-installer.lua"))
assert(not exists("recover.lua"))
put("recover.lua",source["installer/recover.lua"])
offline("recover.lua")
pda(true)
twice()
web(source)
assert(menu({"1"},{}))
twice()
pda()
print("PASS original PDA offline recovery and legacy menu update")

os.getComputerID=function() return 69 end
newDisk(1000000)
installer(source)()
put(mail,valid)
put(".mcnet/contacts.lua",'return {contacts={{name="Sam",address="PC-7"}}}')
put(".mcnet/settings.lua","return {bootTarget='console',theme='amber',animations=false}")
web(source)
local initial=diskRead(".mcnet-update/previous")
local cancel=menu({"2","2"},{"TWR-069","TERST","TERST","HOME","MCNet","y","ACCEPT","n"})
assert(not cancel and initial==diskRead(".mcnet-update/previous") and not exists(".mcnet/device.lua"))
local accepted,detail=proposal()
assert(accepted,detail)
local function checkTower()
    local d=identity()
    assert(d.type=="TOWER" and d.computerID==69 and d.systemName=="TERST" and d.friendlyName=="TERST")
    assert(d.address=="TWR-069" and d.status=="ONLINE")
    assert(dofile(".mcnet/install_state.lua").role=="TOWER" and exists("applications/roles/tower.lua"))
    assert(dofile(".mcnet/contacts.lua").contacts[1].name=="Sam" and dofile(".mcnet/settings.lua").theme=="amber")
    checkMail()
end
twice()
checkTower()
local stored=diskRead(".mcnet/device.lua")
-- Explicit acceptance of the initial role install, followed by normal sync.
web(source)
assert(not menu({"1"},{"ACCEPT","y"}))
assert(menu({"1"},{""}))
twice()
checkTower()
offline(".mcnet-update/recover")
twice()
checkTower()
assert(diskRead(".mcnet/device.lua")==stored)
print("PASS TERST 69 configure, sync, two reboots and offline rollback")
os.getComputerID=function() return 47 end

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
print("Current release capacity",ok,err)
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
-- Repeat offline rollback on a failed RC1 PDA with a zero-byte store.
local prior=seed("PDA",1000000,legacy)
put(mail,"")
installer(rc1)()
assert(exists(".mcnet-update/previous"))
put("recover.lua",source["installer/recover.lua"])
http=nil
assert(os.run({},"recover.lua","rollback"))
prior(true)
assert(getSize(mail)==0)
installer(source)()
boot()
boot()
assert(getSize(mail)==0)
http=nil
assert(os.run({},".mcnet-update/recover","rollback"))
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
