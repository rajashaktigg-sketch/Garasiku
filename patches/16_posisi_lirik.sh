#!/usr/bin/env bash
# Patch 16: posisi lirik bisa dipindah (2.9.0)
set -e
python3 - <<'PYEOF'
import re
C='src/main/java/id/garasiku/client/'
def read(p): return open(p,encoding='utf-8').read()
def write(p,s): open(p,'w',encoding='utf-8').write(s)
def sub(p,old,new):
    s=read(p); assert s.count(old)==1,(p,old,s.count(old)); write(p,s.replace(old,new))

p=C+'Lyrics.java'
sub(p,'    static boolean enabled = true;\n','''    static final String[] MODES = {"Depan", "Kanan", "Kiri", "Atas", "Bawah", "Diam", "Off"};
    static int mode = 0;

    static void nextMode() {
        mode = (mode + 1) % MODES.length;
        LyricsHud.reset();
    }
''')
sub(C+'PhoneScreen.java','''add(Lyrics.enabled ? "Lirik" : "Off", left + 101, top + 180, 33, 16, () -> {
            Lyrics.enabled = !Lyrics.enabled;''','''add(Lyrics.MODES[Lyrics.mode], left + 101, top + 180, 33, 16, () -> {
            Lyrics.nextMode();''')
p=C+'LyricsHud.java'
sub(p,'    private static long last;\n','''    private static long last;

    static void reset() {
        anchor = null;
    }
''')
sub(p,'''        if (client.player == null || client.screen != null || !Lyrics.enabled || !LocalAudio.active()) {
            anchor = null;
            return;
        }''','''        String mode = Lyrics.MODES[Lyrics.mode];
        boolean still = mode.equals("Diam");
        if (client.player == null || mode.equals("Off") || !LocalAudio.active()) {
            anchor = null;
            return;
        }
        if (client.screen != null) {
            // "Diam" tetap di tempatnya walau HP atau menu dibuka
            if (!still) {
                anchor = null;
            }
            return;
        }''')
sub(p,'add(side.scale(2.0)).add(0.0, 0.8, 0.0);','''add(side.scale(mode.equals("Kanan") ? 5.0 : mode.equals("Kiri") ? -5.0 : 0.0))
                .add(0.0, mode.equals("Atas") ? 3.2 : 0.8, 0.0);''')
sub(p,'if (anchor == null || anchor.distanceTo(target) > 14.0) {','if (anchor == null || !still && anchor.distanceTo(target) > 14.0) {')
sub(p,'        } else {\n            anchor = anchor.add(','        } else if (!still) {\n            anchor = anchor.add(')
# mode Bawah: diam di bawah layar seperti subtitle
s=read(p); a=s.index('        // proyeksi posisi dunia ke layar'); b=s.index('        List<String> rows = new ArrayList<>();')
proj=s[a:b]
names='''        float x;
        float y;
        float scale;
        if (mode.equals("Bawah")) {
            x = g.guiWidth() / 2.0F;
            y = g.guiHeight() - 75.0F;
            scale = 1.0F;
        } else {
'''
for t in ('float x = ','float y = ','float scale = '):
    assert proj.count(t)==1,t
    proj=proj.replace(t,t.split()[1]+' = ')
proj=''.join('    '+l if l.strip() else l for l in proj.splitlines(True))
s=s[:a]+names+proj.rstrip()+'\n        }\n\n'+s[b:]
write(p,s)
s=read('gradle.properties'); write('gradle.properties',re.sub(r'(?m)^mod_version=.*','mod_version=2.9.0',s))
print('patch 16 selesai')
PYEOF
# SELESAI-PENUH
