"""Build a trusted offline kit from a fixed local Git object, never from main URLs."""
import sys, zlib, re
from pathlib import Path
from subprocess import check_output

def build(ref, folder):
    rev=check_output(['git','rev-parse','--verify',ref+'^{commit}'],text=True).strip()
    folder.mkdir(parents=True,exist_ok=False)
    def fetch(name):
        data=check_output(['git','show',rev+':'+name]).replace(b'\r\n',b'\n')
        assert data and data.isascii(), name
        return data
    manifest=fetch('mcnet-manifest.lua')
    entries=['mcnet-manifest.lua']+re.findall(r'source\s*=\s*"([^"]+)"',manifest.decode())
    index=[]
    for name in entries:
        data=fetch(name)
        p=folder/name
        p.parent.mkdir(parents=True,exist_ok=True)
        p.write_bytes(data)
        index.append('    ["%s"]=%d,'%(name,zlib.adler32(data)))
    header='local revision="%s"\nlocal expected={\n%s\n}\n'%(rev,'\n'.join(index))
    engine='installer/recover.lua'
    if not check_output(['git','ls-tree',rev,'--',engine]):
        engine='installer/install.lua'  # pre-RC3 kits
    (folder/'bootstrap').write_bytes(header.encode()+fetch(engine))
    print(rev,len(entries),'verified source entries in',folder)
if __name__=='__main__':
    build(sys.argv[1],Path(sys.argv[2]))
