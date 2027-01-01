"""Check the embedded project configuration in this Windows export, without running it."""
from pathlib import Path
from struct import unpack_from
import sys

exe = Path(sys.argv[1])
with exe.open("rb") as f:
    assert f.read(2) == b"MZ"
    f.seek(60)
    f.seek(int.from_bytes(f.read(4),"little"))
    assert f.read(6) == b"PE\0\0\x64\x86"
    f.seek(-65536,2)
    tail = f.read()
assert tail[-4:] == b"GDPC"
start = tail.rindex(b"ECFG")
count, = unpack_from('<I',tail,start+4)
i = start+8
cfg = {}
for k in range(count):
    n, = unpack_from('<I',tail,i)
    name = tail[i+4:i+4+n].decode('utf-8')
    i += n+4
    length,kind = unpack_from('<II',tail,i)
    data = tail[i+8:i+4+length]
    i += 4+length
    if kind == 4:
        size, = unpack_from('<I',data)
        cfg[name] = data[4:4+size].decode('utf8')
    elif kind == 2:
        cfg[name] = int.from_bytes(data, "little")
print("PE x64, embedded Godot PCK",exe.name)
for key,value in {'application/config/version':'0.4.0','application/run/main_scene':'res://hall.tscn',
                  'application/run/max_fps':60}.items():
    assert cfg.get(key) == value,(key,cfg.get(key))
    print(key,cfg[key])

# Default settings can be omitted from project.binary during release export.
driver = cfg.get('audio/driver/driver')
assert driver in (None, 'WASAPI'), driver
print('Audio backend override:', driver or 'none (platform default)')
assert not cfg.get("audio/driver/enable_input", False)

# Godot embeds these already-compressed binary resources verbatim. Check
# that the walk tests and the release are using exactly the same geometry.
from mmap import mmap, ACCESS_READ
source = Path(__file__).resolve().parents[1] / 'game'
with exe.open('rb') as f, mmap(f.fileno(),0,access=ACCESS_READ) as data:
    for name in ['collision.res'] + ['zone%d.res' % i for i in range(9)]:
        raw = (source / name).read_bytes()
        assert len(raw) > 1024 and data.find(raw) >= 0, name
        print('Matched embedded binary:',name,len(raw))
    art = [source/'panel.gdshader']
    for name in ('lettering.png','finish.png','logistics.png','marks.png','desks.png','safety.png','gallery.png','raw_drums.png'):
        imported = (source/(name+'.import')).read_text(encoding='utf-8-sig')
        path = imported.split('path="res://',1)[1].split('"',1)[0]
        art.append(source/path)
    for file in art:
        raw = file.read_bytes()
        assert len(raw) > 1024 and data.find(raw) >= 0, file.name
        print('Matched embedded artwork:',file.name,len(raw))
