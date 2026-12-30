"""Check a generated kit without executing any external commands in the VM."""
from check import runtime,Path,sys
from subprocess import check_output
root=Path(sys.argv[1])
rev=check_output(['git','rev-parse',sys.argv[2]+'^{commit}'],text=True).strip()
vm=runtime({})
d=vm.globals().mockDisk
for p in root.rglob('*'):
    if p.is_file():
        d['kit/'+p.relative_to(root).as_posix()]=p.read_bytes().decode('ascii')
vm.globals().rev=rev
vm.globals().printKit=print
vm.execute("""
local boot=assert(loadstring(mockDisk["kit/bootstrap"]))
textutils.unserialize=function(s) return assert(loadstring("return "..s))() end
local manifest=dofile("kit/mcnet-manifest.lua")
local roles={"UNKNOWN","SERVER","PDA","TOWER","DISPLAY","STATION","ARCHIVE","TEST"}
for _,r in ipairs(roles) do
    mockDisk[".mcnet/device.lua"]="return {type='"..r.."'}"
    boot("kit")
    local state=dofile(".mcnet/install_state.lua")
    assert(state.revision==rev)
    local size=0
    for _,p in ipairs(state.installedFiles) do
        local name=p=="startup" and "startup.lua" or p
        assert(mockDisk[p]==mockDisk["kit/"..name],p)
        size=size+#mockDisk[p]
    end
    printKit(r,state.files,size)
    boot("kit","rollback")
    assert(not fs.exists("startup"))
end
""")
