"""Host-only Lua 5.1 runner. No world access, no writes from Lua."""
from pathlib import Path
from subprocess import check_output
import sys
from lupa.lua51 import LuaRuntime

BASE = 'b1e209a4b4128ce1a173ff3f1b8e9b2bb2302131'
def sources(ref=None):
    if ref:
        import io,zipfile
        with zipfile.ZipFile(io.BytesIO(check_output(['git','archive','--format=zip',ref]))) as z:
            return {n:z.read(n).decode() for n in z.namelist() if n.endswith('.lua')}
    return {p.as_posix():p.read_text(encoding='utf8') for p in Path('.').rglob('*.lua') if 'tools' not in p.parts}

def runtime(src):
    lua=LuaRuntime(unpack_returned_tuples=True)
    lua.globals().source=lua.table_from(src)
    lua.execute(Path('tools/craft.lua').read_text())
    return lua

if __name__=='__main__':
    src=sources(BASE if '--base' in sys.argv else None)
    vm=runtime(src)
    vm.execute('for n,s in pairs(source) do assert(loadstring(s,"@"..n)) end')
    if '--base' not in sys.argv:
        vm.execute("""local seen={}
        local m=dofile('mcnet-manifest.lua')
        assert(source['kernel/boot.lua']:find('local VERSION = "'..m.version..'"',1,true))
        for _,f in ipairs(m.files) do
            assert(not seen[f.destination],f.destination)
            seen[f.destination]=true
            if f.source:match('^tests/') then assert(source['applications/system/console.lua']:find(f.source,1,true),f.source) end
        end""")
    tests=vm.execute('local t={} for _,f in ipairs(dofile("mcnet-manifest.lua").files) do assert(source[f.source],f.source); if f.source:match("^tests/") then table.insert(t,f.source) end end return t')
    failed=[]
    for name in list(tests.values())+([] if '--base' in sys.argv else sorted(p.as_posix() for p in Path('tools').glob('test*.lua'))):
        l=runtime(src)
        try:
            l.execute(src[name] if name in src else Path(name).read_text(),name='@'+name)
            print('PASS',name)
        except Exception as e:
            print('FAIL',name,str(e),l.globals().errors)
            failed.append(name)
    print(len(failed),'failed')
    sys.exit(bool(failed))
