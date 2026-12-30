-- Explicit operator choice. Retain identity, channel, core address and preferred tower.
local M={}
local store=dofile("services/system/store.lua")
local net=dofile("services/communications/network_config.lua")
local core=dofile("services/communications/core_config.lua")
local backup=".mcnet/timing_backup.lua"
local networkKeys={"tickInterval","beaconInterval","registrationInterval","lsaInterval",
    "towerTimeout","neighbourTimeout","endpointTimeout","topologyTimeout","frameTTL","stagger"}
local coreKeys={"heartbeatInterval","snapshotInterval","onlineTimeout"}
local function settings(lib)
    local path=lib.getPath()
    if fs.exists(path) then return store.read(path) end
    return {}
end
local function copyKeys(target,source,keys)
    for _,k in ipairs(keys) do target[k]=source[k] end
end
function M.hasBackup() return fs.exists(backup) end
function M.apply(restore)
    local n,c=settings(net),settings(core)
    local saved
    if restore then
        saved=store.load(backup)
        assert(type(saved.network)=="table" and type(saved.core)=="table","No saved timings")
    else
        assert(not M.hasBackup(),"Restore existing profile first")
        assert(store.save(backup,{network=n,core=c}))
        saved={network=net.default(),core=core.default()}
    end
    copyKeys(n,saved.network,networkKeys)
    copyKeys(c,saved.core,coreKeys)
    assert(store.save(net.getPath(),n))
    assert(store.save(core.getPath(),c))
    if restore then fs.delete(backup) end
end
return M
