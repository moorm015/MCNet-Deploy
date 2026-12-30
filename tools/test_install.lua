local manifest=dofile("mcnet-manifest.lua")
local hashes={}
local function add(n)
    local a,b=1,0
    mockDisk["kit/"..n]=source[n]
    for i=1,#source[n] do a=(a+source[n]:byte(i))%65521 b=(a+b)%65521 end
    hashes[n]=65536*b+a
end
add("mcnet-manifest.lua")
for _,f in ipairs(manifest.files) do add(f.source) end
local boot=assert(loadstring("local revision='test' local expected="..textutils.serialize(hashes).."\n"..source["installer/recover.lua"]))
local decode=function(s) return assert(loadstring("return "..s))() end
textutils.unserialize=decode
-- Programme sources live on the external kit only.
local installerSource=source["installer/install.lua"]
local recoverySource=source["installer/recover.lua"]
local enginePin=installerSource:match('local pin="(%x+)"')
for n in pairs(source) do source[n]=nil end
mockDisk.startup="old"
mockDisk[".mcnet/messages.lua"]="untouched"
-- Legacy os.run(getfenv(), path) can set _G's __index to itself.
-- Exercise the unprefixed download separately from the generated kit.
local env={}
for k,v in pairs(_G) do env[k]=v end
env._G=env
local pin=recoverySource:match('or "(%x+)"')
local base="https://raw.githubusercontent.com/moorm015/MCNet-Deploy/"..pin.."/"
-- Both 1.75 text readers join lines without the final line terminator.
local function readAll(s) return (s:gsub("\r\n","\n"):gsub("\n$","")) end
local open=fs.open
fs.getSize=function(p) return #mockDisk[p] end
fs.open=function(p,mode)
    local f=open(p,mode)
    if f and mode=="r" then
        local read=f.readAll
        f.readAll=function() return readAll(read()) end
    end
    return f
end
env.http={get=function(url)
    if url=="https://raw.githubusercontent.com/moorm015/MCNet-Deploy/"..enginePin.."/installer/recover.lua" then
        return {readAll=function() return readAll(recoverySource) end,close=function() end}
    end
    assert(url:sub(1,#base)==base,url)
    local data=assert(mockDisk["kit/"..url:sub(#base+1)],url)
    return {readAll=function() return readAll(data) end,close=function() end}
end}
setmetatable(env,{__index=env})
local online=setfenv(assert(loadstring(installerSource,"@.mcnet-installer.lua")),env)
local index="kit/mcnet-manifest.lua"
local originalIndex=mockDisk[index]
mockDisk[index]="X"..originalIndex:sub(2)
local ok,err=pcall(online)
assert(not ok and err:find("Wrong kit file mcnet-manifest.lua",1,true) and mockDisk.startup=="old",tostring(err))
mockDisk[index]=originalIndex
online()
assert(dofile(".mcnet/install_state.lua").revision==pin)
assert(mockDisk.startup==mockDisk["kit/startup.lua"])
online(nil,"rollback")
fs.open=open
assert(mockDisk.startup=="old" and mockDisk[".mcnet/messages.lua"]=="untouched")
-- A failed RC1 stage can consume most of the old TEST disk.
mockDisk[".mcnet/device.lua"]="return {type='TEST',address='TST-047',computerID=7}"
local staged=".mcnet-update/new/services/communications/core_server.lua"
mockDisk[".mcnet-update/new"]=true
mockDisk[staged]="partial"
local free=fs.getFreeSpace
fs.getFreeSpace=function() return 100 end
local ok,why=pcall(boot,"kit")
assert(not ok and why:find("more bytes") and not fs.exists(staged))
assert(mockDisk.startup=="old" and not fs.exists(".mcnet-update/active"))
fs.getFreeSpace=free
fs.open=function(p,mode)
    local f=open(p,mode)
    if p==staged and mode=="w" then
        local write=f.write
        f.write=function(s) write(s:sub(1,8192)) end
    end
    return f
end
ok,why=pcall(boot,"kit")
assert(not ok and why:find("Write verification failed "..staged,1,true))
assert(mockDisk.startup=="old" and not fs.exists(".mcnet-update/active"))
fs.open=open
mockDisk[".mcnet/device.lua"]=nil
local bad="kit/kernel/boot.lua"
local original=mockDisk[bad]
mockDisk[bad]="damaged"
assert(not pcall(boot,"kit") and mockDisk.startup=="old")
mockDisk[bad]=original
local move=fs.move
fs.move=function(a,b)
    if b=="kernel/boot.lua" then error("interrupted activation") end
    move(a,b)
end
assert(not pcall(boot,"kit") and mockDisk.startup=="old" and not fs.exists(".mcnet-update/active"))
fs.move=move
for role in pairs(manifest.packages.roles) do
    mockDisk[".mcnet/device.lua"]="return {type='"..role.."'}"
    boot("kit")
    local state=dofile(".mcnet/install_state.lua")
    assert(state.version==manifest.version and state.role==role)
    for _,p in ipairs(state.installedFiles) do assert(fs.exists(p),p) end
    assert(fs.exists("services/communications/core_client.lua")==(role~="SERVER"))
    -- Run the installed kernel and real role to its first wait using only the selected files.
    local id=role=="DEFAULT" and "COMPUTER" or role
    mockDisk[".mcnet/device.lua"]="return {type='"..id.."',address='MC-7',systemName='Fixture'}"
    mockDisk[".mcnet/settings.lua"]="return {bootTarget='role'}"
    local identity=mockDisk[".mcnet/device.lua"]
    local settings=mockDisk[".mcnet/settings.lua"]
    local contacts='return {contacts={{name="Sam",address="PC-8"}}}'
    mockDisk[".mcnet/contacts.lua"]=contacts
    mockDisk[".mcnet/messages.lua"]=[[
return {
    inbox={{id="IN",text="saved mail",unread=true}},
    outbox={
        {id="M1",from="MC-7",to="PC-8",text="pending",status="SUBMITTING",day=1,time=3.25},
        {id="M2",status="STORED"},
        {id="M3",status="DELIVERED"},
    },
}
]]
    local reached=false
    local function noop() end
    term=setmetatable({getSize=function() return 51,19 end,isColor=function() return true end},
        {__index=function() return noop end})
    write=noop
    os.pullEvent=function() reached=true error("input wait") end
    os.getComputerLabel=function() return "Fixture" end
    peripheral={getNames=function() return {} end,getType=noop}
    redstone={setBundledOutput=noop,getBundledInput=function() return 0 end}
    fs.list=function() return {} end
    disk={isPresent=function() return false end}
    parallel={waitForAny=function(app,...) app() end}
    local output=""
    print=function(x) output=output.." "..tostring(x) end
    local function verifyLegacy()
        assert(mockDisk[".mcnet/device.lua"]==identity)
        assert(mockDisk[".mcnet/settings.lua"]==settings)
        assert(mockDisk[".mcnet/contacts.lua"]==contacts)
        local m=dofile(".mcnet/messages.lua")
        assert(#m.inbox==1 and m.inbox[1].text=="saved mail" and m.inbox[1].unread)
        local item=m.outbox[1]
        assert(#m.outbox==3 and item.id=="M1" and item.text=="pending" and item.packetId)
        assert(item.status=="SUBMITTING" and item.from=="MC-7" and item.to=="PC-8")
        assert(m.outbox[2].status=="STORED" and m.outbox[3].status=="DELIVERED")
    end
    for i=1,2 do
        reached=false
        local _,reason=pcall(dofile,"kernel/boot.lua")
        assert(reached,role.." "..tostring(reason).." "..output)
        verifyLegacy()
    end
    assert(not pcall(boot,"kit"))
    boot("kit","rollback")
    assert(mockDisk.startup=="old")
    verifyLegacy()
end
local prior=mockDisk[".mcnet/device.lua"]
boot("kit","role",{type="TOWER",address="TWR-001",computerID=7})
assert(dofile(".mcnet/device.lua").type=="TOWER" and fs.exists("applications/roles/tower.lua"))
boot("kit","rollback")
assert(mockDisk[".mcnet/device.lua"]==prior)
local missing=mockDisk[bad]
mockDisk[bad]=nil
mockDisk["kit/source.url"]="http://test.invalid/kit/"
http={get=function(url)
    assert(url=="http://test.invalid/kit/kernel/boot.lua")
    return {readAll=function() return missing end,close=function() end}
end}
boot("kit")
boot("kit","accept")
assert(not fs.exists(".mcnet-update/previous"))
