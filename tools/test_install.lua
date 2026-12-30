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
local boot=assert(loadstring("local revision='test' local expected="..textutils.serialize(hashes).."\n"..source["installer/install.lua"]))
local decode=function(s) return assert(loadstring("return "..s))() end
textutils.unserialize=decode
-- Programme sources live on the external kit only.
for n in pairs(source) do source[n]=nil end
mockDisk.startup="old"
mockDisk[".mcnet/messages.lua"]="untouched"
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
    assert(not pcall(boot,"kit"))
    boot("kit","rollback")
    assert(mockDisk.startup=="old" and mockDisk[".mcnet/messages.lua"]=="untouched")
end
boot("kit")
boot("kit","accept")
assert(not fs.exists(".mcnet-update/previous"))
