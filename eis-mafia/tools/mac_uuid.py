"""Gibt der Mac-Vorlage von Godot eine eigene Kennung (LC_UUID). Sonst teilen sich alle Godot-Spiele dieselbe, und macOS
verwechselt sie bei der Erlaubnis fürs lokale Netzwerk (Apple, TN3179). Einmal vor dem Export ausführen:
python -I tools/mac_uuid.py ~/.local/share/godot/export_templates/4.7.2.stable/macos.zip"""
import sys, struct, uuid, zipfile, shutil, os
def patch(b):
    b=bytearray(b); magic,n=struct.unpack('>II',b[:8]); assert magic==0xcafebabe,'kein Universal-Programm'
    for i in range(n):
        cpu,_,off,_,_=struct.unpack('>5I',b[8+20*i:28+20*i]); assert struct.unpack('<I',b[off:off+4])[0]==0xfeedfacf
        p=off+32; hit=0
        for _ in range(struct.unpack('<I',b[off+16:off+20])[0]):
            cmd,size=struct.unpack('<II',b[p:p+8])
            if cmd==0x1b: b[p+8:p+24]=uuid.uuid5(uuid.NAMESPACE_DNS,'de.eismafia.spiel/%d'%cpu).bytes; hit=1
            p+=size
        print('Teil',hex(cpu),'geändert' if hit else 'OHNE UUID'); assert hit
    return bytes(b)
src=sys.argv[1]; tmp=src+'.neu'
with zipfile.ZipFile(src) as a, zipfile.ZipFile(tmp,'w',zipfile.ZIP_DEFLATED) as o:
    for i in a.infolist(): d=a.read(i); o.writestr(i,patch(d) if i.filename.endswith('godot_macos_release.universal') else d)
os.replace(tmp,src)
