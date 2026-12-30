"""Run from repository root with Python, Java 8 jjs and a local ComputerCraft 1.75 JAR.
Usage: python tools/cc175.py path/to/ComputerCraft1.75.jar [path/to/jjs]
No Minecraft instance, network or live computer directory is used.
"""
from pathlib import Path
import io
import subprocess
import sys
import tempfile
import zipfile

jar = Path(sys.argv[1]).resolve()
jjs = sys.argv[2] if len(sys.argv) > 2 else 'jjs'
with zipfile.ZipFile(jar) as cc:
    assert b'1.75' in cc.read('mcmod.info')
    bios = cc.read('assets/computercraft/lua/bios.lua').decode().splitlines()
    textutils = cc.read('assets/computercraft/lua/rom/apis/textutils').decode()


def bundle(var, ref=None):
    if ref:
        raw = subprocess.check_output(['git', 'archive', '--format=zip', ref])
        with zipfile.ZipFile(io.BytesIO(raw)) as z:
            src = {n: z.read(n).decode().replace('\r\n', '\n')
                   for n in z.namelist() if n.endswith('.lua')}
    else:
        src = {p.as_posix(): p.read_text(encoding='utf8')
               for p in Path('.').rglob('*.lua')}
    return var+'={}\n'+''.join(
        f'{var}["{n}"]=[====[\n{s}]====]\n'
        for n, s in src.items() if not n.startswith('tools/'))


with tempfile.TemporaryDirectory(prefix='mcnet-175-') as folder:
    script = Path(folder)/'fixture.lua'
    script.write_text('\n'.join([
        'local log=print; bit={}; _VERSION="Lua 5.1"',
        bundle('source'), bundle('legacy', 'b1e209a'), bundle('rc1', 'c313bca'),
        bundle('rc2', 'adc49e7'),
        Path('tools/craft.lua').read_text(), 'print=log; printError=log',
        *bios[:132], *bios[500:546],  # CraftOS loadfile, dofile and os.run
        'fs.getName=function(p) return p:match("[^/]+$") end',
        'setfenv(assert(loadstring([====[', textutils,
        ']====])),setmetatable(textutils,{__index=_G}))()',
        'do', Path('tools/test_store.lua').read_text(), 'end',
        Path('tools/cc175.lua').read_text()
    ]), encoding='utf8')
    subprocess.run([jjs, '-cp', str(jar), 'tools/cc175.js', '--', str(script)],
                   check=True, timeout=180)
