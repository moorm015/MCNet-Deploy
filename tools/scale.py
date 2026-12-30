from check import BASE,sources,runtime,Path
import sys
for base in ([True,False] if '--both' in sys.argv else [False]):
    src=sources(BASE if base else None)
    for n,t,w in [(6,3,3),(80,69,9),(150,69,9),(300,69,9),(80,69,2)]:
        vm=runtime(src)
        result=vm.execute(Path('tools/scale.lua').read_text(),n,t,w,base)
        print("base" if base else "rc",n,t,w,*result,flush=True)
