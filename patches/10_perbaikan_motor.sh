#!/usr/bin/env bash
# Patch 10: karakter terlihat, motor sport & trail baru, setir, musik di HP (2.3.0)
set -e
python3 - <<'PYEOF'
import json, os, re, struct, zlib, math
J='src/main/java/id/garasiku/'; A='src/main/resources/assets/garasiku/'
def read(p): return open(p,encoding='utf-8').read()
def write(p,s):
    os.makedirs(os.path.dirname(p),exist_ok=True); open(p,'w',encoding='utf-8').write(s)
def sub(p,old,new):
    s=read(p); assert s.count(old)==1,(p,old,s.count(old)); write(p,s.replace(old,new))
P4=read('patches/4_kendaraan_baru.sh')
exec(P4[P4.index('NAMES=['):P4.index('w,h,base=png_read')])
def f(v): return '%sF'%round(float(v),3)
def args(a): return ', '.join(map(f,a))

# ---------- 1. karakter tidak terlihat: kaca tembus pandang -> kaca berlubang (cutout) ----------
for n in range(16):
    p=A+'textures/entity/paint_%d.png'%n; w,h,rows=png_read(p)
    for y in range(208,232):
        for x in range(128,192):
            rows[y][x*4:x*4+4]=bytes([205,235,250,255] if (x+y)%19==0 or (x+y)%19==3 and y%3==0 else [0,0,0,0])
    for y in range(208,232):
        for x in range(232,256): rows[y][x*4:x*4+4]=bytes([205,160,45,255])   # emas (garpu)
    for y in range(232,256):
        for x in range(192,256): rows[y][x*4:x*4+4]=bytes([235,235,238,255])  # plastik putih
    png_write(p,w,h,rows)
sub(J+'client/PickupTruckRenderer.java','RenderTypes.entityTranslucent(','RenderTypes.entityCutoutNoCull(')

# ---------- 2. setir: bulat, miring, tidak menempel kaca ----------
p=J+'client/PickupTruckModel.java'; s=read(p)
BIKES=(4,8,21,22,23)
for i in range(24):
    if i in BIKES: continue
    m=re.search(r'root\.addOrReplaceChild\("steer_%d", CubeListBuilder\.create\(\).*?PartPose\.offset\(([^)]*)\)\);'%i,s,re.S)
    x,y,z=[float(v.strip().rstrip('F')) for v in m.group(1).split(',')]
    seat=z-(9 if i==20 else 7)
    body=s[s.index('addOrReplaceChild("body_%d"'%i):s.index('addOrReplaceChild("hood_%d"'%i)]
    glass=[]
    for g in re.findall(r'texOffs\(128, 208\)\.addBox\(([^)]*)\)',body):
        b=[float(v.strip().rstrip('F')) for v in g.split(',')]
        if b[5]<=1 and b[2]>seat: glass.append(b[2])
    if glass: z=max(seat+3.5,min(seat+7,min(glass)-3.5))
    r=3 if i==20 else 4
    ring=[(-2,-r,0,4,1,1),(-2,r-1,0,4,1,1),(-r,-2,0,1,4,1),(r-1,-2,0,1,4,1)]
    ring+=[(sx,sy,0,1.3,1.3,1) for sx in (-r+0.7,r-2) for sy in (-r+0.7,r-2)]
    ring+=[(-r+1,-0.4,0.1,2*r-2,0.8,0.8),(-0.4,0,0.1,0.8,r-1,0.8),(-1,-1,-0.2,2,2,1)]
    new='''PartDefinition wheelColumn%d = root.addOrReplaceChild("steer_%d", CubeListBuilder.create()
                .texOffs(0, 96).addBox(-0.5F, -0.5F, 0.8F, 1.0F, 1.0F, 2.0F),
                PartPose.offsetAndRotation(%s, -0.3F, 0.0F, 0.0F));
        wheelColumn%d.addOrReplaceChild("ring", CubeListBuilder.create().texOffs(0, 96)%s, PartPose.ZERO);'''%(
        i,i,args((x,y,z)),i,''.join('\n                .addBox(%s)'%args(b) for b in ring))
    s=s[:m.start()]+new+s[m.end():]

# ---------- 3. motor sport & trail baru ----------
UV=dict(paint=(0,0),dark=(0,96),chrome=(0,176),head=(224,176),tail=(224,192),gold=(232,208),white=(192,232))
def P(uv,box,pivot=(0,0,0),rx=0.0,rz=0.0): return (uv,box,pivot,rx,rz)
def both(uv,box,pivot,rx=0.0):
    x,y,z,w,h,d=box; px,py,pz=pivot
    return [P(uv,box,pivot,rx),P(uv,(-x-w,y,z,w,h,d),(-px,py,pz),rx)]
sport=[P('paint',(-3.5,-10,-5,7,4,17)),P('paint',(-4.5,-19,1,9,9,11)),P('paint',(-4,-5,-1,8,7,7),(0,-19,12),0.35),
 P('head',(-3.5,-21.5,17.5,3,2,1)),P('head',(0.5,-21.5,17.5,3,2,1)),P('dark',(-3,-5,0,6,5,0.6),(0,-23,15),-0.7),
 P('paint',(-3.5,-22,-3,7,5,9)),P('paint',(-2.5,-23.5,-1,5,1.5,6)),P('dark',(-3,-21,-10,6,2,7)),P('dark',(-2.5,-21,-17,5,2,7)),
 P('paint',(-3,-1,-9,6,3,10),(0,-19,-13),-0.35),P('tail',(-1.5,-23,-22.5,3,2,1)),P('paint',(-2,-16,12,4,1.5,10)),
 P('chrome',(-1.5,-19,-13,3,4,3)),P('white',(-4.8,-15,3,0.3,2,7)),P('white',(4.5,-15,3,0.3,2,7))]
sport+=both('chrome',(-0.7,-16,-0.7,1.4,16,1.4),(2.5,-7,17),0.42)+both('chrome',(-0.5,-1,-12,1,2,13),(2.6,-7,-5))
sport+=[P('chrome',(0,-1.5,-13,2.5,3,13),(3,-11,-8),-0.28),P('dark',(-0.2,-1.8,-15,3,3.6,3),(3,-11,-8),-0.28)]
sport+=both('dark',(-0.4,-4,0,0.8,4,0.8),(5,-23,14),0.3)+both('paint',(-1.5,-6,-1,3,2,1),(5.5,-23,14),0.3)
trail=[P('paint',(-3,-23,-2,6,5,10)),P('dark',(-2.5,-23,-15,5,2,16)),P('dark',(-2,-18,-6,4,3,13)),
 P('paint',(-2.5,-1,-10,5,1.5,11),(0,-22,-15),-0.25),P('tail',(-1.2,-25.5,-25,2.4,1.5,1)),P('paint',(-2.5,-1,-2,5,1.5,12),(0,-21,14),0.12),
 P('white',(-3,-28,11,6,6,2)),P('head',(-2,-27,13,4,3,0.6)),P('dark',(-2,-9,-6,4,2,10))]
trail+=both('paint',(-4.5,-23,0,1.5,7,10),(0,0,0))+both('white',(-4.8,-20,2,0.3,2,8),(0,0,0))+both('white',(-3.5,-21,-16,1,5,10),(0,0,0))
trail+=both('gold',(-0.8,-19,-0.8,1.6,12,1.6),(2.5,-8,18),0.4)+both('chrome',(-0.6,-8,-0.6,1.2,8,1.2),(2.5,-8,18),0.4)
trail+=both('chrome',(-0.5,-1,-13,1,2,14),(2.6,-8,-5))
trail+=[P('chrome',(0,-2,-15,2.5,4,13),(2.8,-17,-5),-0.18),P('chrome',(-0.6,-8,-0.6,1.2,8,1.2),(2.5,-9,6),-0.5)]
ENGINE={21:[P('dark',(-3,-15,-6,6,7,13)),P('chrome',(-3.4,-13,-3,6.8,3,5)),P('chrome',(-2,-17,3,4,4,3),(0,0,0))],
        22:[P('dark',(-3,-17,-5,6,9,10)),P('chrome',(-3.4,-13,-4,6.8,4,5)),P('chrome',(-2.5,-19,-1,5,2,4))]}
def child(parent,name,p):
    uv,box,pivot,rx,rz=p
    return '        %s.addOrReplaceChild("%s", CubeListBuilder.create().texOffs(%d, %d)\n                .addBox(%s),\n                PartPose.offsetAndRotation(%s, %s, 0.0F, %s));\n'%(parent,name,UV[uv][0],UV[uv][1],args(box),args(pivot),f(rx),f(rz))
def group(var,name,pose='PartPose.ZERO'):
    return '        PartDefinition %s = root.addOrReplaceChild("%s", CubeListBuilder.create(), %s);\n'%(var,name,pose)
methods=''
SIZE={21:(7,2.0,17),22:(8,1.3,18)}
for v,parts in ((21,sport),(22,trail)):
    methods+='    private static void bikeBody%d(PartDefinition root) {\n'%v+group('body','custom_%d'%v)+group('engine','custom_engine_%d'%v)
    methods+=''.join(child('body','p%d'%k,p) for k,p in enumerate(parts))+''.join(child('engine','p%d'%k,p) for k,p in enumerate(ENGINE[v]))
    R,h,_=SIZE[v]; t=2.2 if v==21 else 1.8
    for i in range(2):
        n='wheel%d'%i
        methods+=group(n,'bt_%d_%d'%(v,i),'PartPose.offset(0.0F, %s, 0.0F)'%f(-R))
        half=R*0.4142
        for k in range(8):
            a=k*math.pi/4
            methods+=child(n,'tyre%d'%k,P('dark',(-h,-R,-half,2*h,t,2*half),(0,0,0),a))
            ri=R-t; hi=ri*0.4142
            methods+=child(n,'rim%d'%k,P('paint' if v==21 else 'dark',(-h*0.6,-ri,-hi,1.2*h,0.8,2*hi),(0,0,0),a))
            if v==22: methods+=child(n,'knob%d'%k,P('dark',(-h-0.3,-R-0.7,-0.8,2*h+0.6,0.7,1.6),(0,0,0),a+math.pi/8))
        for k in range(4):
            methods+=child(n,'spoke%d'%k,P('chrome',(-0.3,-R+t,-0.3,0.6,2*(R-t),0.6),(0,0,0),k*math.pi/4))
        methods+=child(n,'disc',P('chrome',(-h-0.2,-2.2,-2.2,2*h+0.4,4.4,4.4),(0,0,0),math.pi/4))
    methods+='    }\n\n'
def rep(old,new):
    global s; assert s.count(old)==1,old; s=s.replace(old,new)
rep('        phone(root);\n','        phone(root);\n        bikeBody21(root);\n        bikeBody22(root);\n')
rep('    private final ModelPart phone;','''    private final ModelPart phone;
    private final ModelPart[] custom = new ModelPart[2];
    private final ModelPart[] customEngine = new ModelPart[2];
    private final ModelPart[][] bikeTires = new ModelPart[2][2];''')
rep('        phone = root.getChild("phone");\n','''        phone = root.getChild("phone");
        for (int b = 0; b < 2; b++) {
            custom[b] = root.getChild("custom_" + (21 + b));
            customEngine[b] = root.getChild("custom_engine_" + (21 + b));
            for (int i = 0; i < 2; i++) {
                bikeTires[b][i] = root.getChild("bt_" + (21 + b) + "_" + i);
            }
        }
''')
rep('    @Override\n    public void setupAnim',methods+'    @Override\n    public void setupAnim')
rep('steers[i].zRot = state.steer * 1.6F;','steers[i].getChild("ring").zRot = state.steer * 1.6F;')
rep('bodies[i].visible = v == i;','bodies[i].visible = v == i && i != 21 && i != 22;')
rep('tire.visible = k == KIND[v] &&','tire.visible = v != 21 && v != 22 && k == KIND[v] &&')
rep('bikeMotor.visible = bike && state.motor > 0;','''bikeMotor.visible = bike && v != 21 && v != 22 && state.motor > 0;
        for (int b = 0; b < 2; b++) {
            boolean shown = v == 21 + b;
            custom[b].visible = shown;
            customEngine[b].visible = shown && state.motor > 0;
            for (int i = 0; i < 2; i++) {
                bikeTires[b][i].visible = shown && i < state.wheels;
                bikeTires[b][i].z = (i == 0 ? 1 : -1) * (b == 0 ? 17 : 18);
                bikeTires[b][i].xRot = -state.wheelSpin;
                bikeTires[b][i].yRot = i == 0 ? state.steer * 0.5F : 0.0F;
            }
        }''')
write(p,s)
sub(J+'entity/PickupTruckEntity.java','3, 8, 4, 15, 14, 14, 1, 15}','3, 8, 4, 15, 14, 14, 14, 15}')

# ---------- ikon motor baru ----------
CELL={'paint':0,'dark':2,'chrome':3,'head':4,'tail':5,'gold':4,'white':3}
def el(lo,hi,g):
    i=CELL[g]; u,v=i%4*4+1,i//4*4+1
    face=dict(uv=[u,v,u+2,v+2],texture='#p')
    if g=='paint': face['tintindex']=0
    c=lambda n: round(max(-16,min(32,n)),2)
    return {'from':[c(n) for n in lo],'to':[c(n) for n in hi],'faces':{k:face for k in ('north','south','east','west','up','down')}}
def icon(name,v,parts,wheels):
    els=[]
    for uv,(x,y,z,w,h,d),(px,py,pz),rx,rz in parts+ENGINE[v]:
        pts=[(px+a,py+b*math.cos(rx)-c*math.sin(rx),pz+b*math.sin(rx)+c*math.cos(rx)) for a in (x,x+w) for b in (y,y+h) for c in (z,z+d)]
        lo=[min(q[k] for q in pts) for k in range(3)]; hi=[max(q[k] for q in pts) for k in range(3)]
        els.append(el((8+lo[0]*0.33,3-hi[1]*0.33,8+lo[2]*0.33),(8+hi[0]*0.33,3-lo[1]*0.33,8+hi[2]*0.33),uv))
    if wheels:
        R,h,zz=SIZE[v]
        for z in (zz,-zz):
            els.append(el((8-h*0.33,3,8+(z-R)*0.33),(8+h*0.33,3+2*R*0.33,8+(z+R)*0.33),'dark'))
            els.append(el((8-h*0.4,3+(R-3)*0.33,8+(z-3)*0.33),(8+h*0.4,3+(R+3)*0.33,8+(z+3)*0.33),'chrome'))
    path=A+'models/item/%s.json'%name; d=json.loads(read(path)); d['elements']=els; write(path,json.dumps(d))
icon('sport_bike',21,sport,True); icon('sport_bike_body',21,sport,False)
icon('trail_bike',22,trail,True); icon('trail_body',22,trail,False)
for n in ('trail_bike','trail_body'):
    path=A+'items/%s.json'%n; d=json.loads(read(path)); d['model']['tints'][0]['default']=RGB[14]; write(path,json.dumps(d))

# ---------- 4. musik di HP ----------
write(J+'client/MusicPlayer.java','''package id.garasiku.client;

import net.minecraft.client.Minecraft;
import net.minecraft.client.resources.sounds.SimpleSoundInstance;
import net.minecraft.client.resources.sounds.SoundInstance;
import net.minecraft.resources.Identifier;
import net.minecraft.sounds.SoundEvent;

/** Pemutar lagu HP: memakai lagu music disc bawaan Minecraft. */
public final class MusicPlayer {
    private static final String[] SONGS = {"cat", "blocks", "chirp", "far", "mall", "mellohi", "stal", "strad",
            "ward", "wait", "otherside", "pigstep", "relic"};
    private static int track = 0;
    private static SoundInstance playing;

    public static String title() {
        return (track + 1) + "/" + SONGS.length + "  " + SONGS[track];
    }

    public static boolean isPlaying() {
        return playing != null && Minecraft.getInstance().getSoundManager().isActive(playing);
    }

    public static void play() {
        stop();
        SoundEvent sound = SoundEvent.createVariableRangeEvent(
                Identifier.withDefaultNamespace("music_disc." + SONGS[track]));
        playing = SimpleSoundInstance.forUI(sound, 1.0F, 1.0F);
        Minecraft.getInstance().getSoundManager().play(playing);
    }

    public static void stop() {
        if (playing != null) {
            Minecraft.getInstance().getSoundManager().stop(playing);
            playing = null;
        }
    }

    public static void skip(int step) {
        track = Math.floorMod(track + step, SONGS.length);
        play();
    }

    private MusicPlayer() {
    }
}
''')
p=J+'client/PhoneScreen.java'
sub(p,'{"Jam", "Peta", "Pesan", "Hitung"}','{"Jam", "Peta", "Chat", "Calc", "Musik"}')
sub(p,'left + 4 + i * 33, top + 186, 33,','left + 2 + i * 27, top + 186, 28,')
sub(p,'        } else if (app == 3) {\n            String keys','''        } else if (app == 4) {
            add("|<", left + 14, top + 100, 34, () -> MusicPlayer.skip(-1));
            add("Play", left + 52, top + 100, 36, MusicPlayer::play);
            add(">|", left + 92, top + 100, 34, () -> MusicPlayer.skip(1));
            add("Stop", left + 40, top + 126, 60, MusicPlayer::stop);
        } else if (app == 3) {
            String keys''')
sub(p,'        super.render(g, mouseX, mouseY, delta);','''        if (app == 4) {
            g.drawCenteredString(font, "Musik HP", width / 2, top + 30, 0xFF55FF88);
            g.drawCenteredString(font, MusicPlayer.title(), width / 2, top + 56, 0xFFFFFFFF);
            g.drawCenteredString(font, MusicPlayer.isPlaying() ? "Sedang diputar" : "Berhenti",
                    width / 2, top + 74, 0xFFC0D0E0);
        }
        super.render(g, mouseX, mouseY, delta);''')
os.system("sed -i 's/^mod_version=.*/mod_version=2.3.0/' gradle.properties")
print('patch 10 selesai')
PYEOF
# SELESAI-PENUH
