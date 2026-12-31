#!/usr/bin/env bash
# Patch 9: pintu, setir, sirine, rem, kecepatan, cat semprot, HP, 8 kendaraan (2.2.0)
set -e
python3 - <<'PYEOF'
import json, os, re, struct, zlib, base64
J='src/main/java/id/garasiku/'; A='src/main/resources/assets/garasiku/'; D='src/main/resources/data/garasiku/'
def read(p): return open(p,encoding='utf-8').read()
def write(p,s):
    os.makedirs(os.path.dirname(p),exist_ok=True); open(p,'w',encoding='utf-8').write(s)
def sub(p,old,new):
    s=read(p); assert s.count(old)==1,(p,old,s.count(old)); write(p,s.replace(old,new))
def between(s,a,b): i=s.index(a); return s[i:s.index(b,i)]
P8=read('patches/8_perbaikan.sh'); P8=P8[P8.index("import json, os"):]
exec(between(P8,"P4=read(","methods=''"))
BIKES=(4,8,21,22,23); N=24

# ---------- kendaraan baru ----------
def body(back,front,wall=11,roof=-36,posts_z=(),hoodz=14):
    p=walls(15,-13-wall,back,wall,hoodz-back)+[(-13,-13-wall,back,26,wall,2),(-13,-13-wall,hoodz-2,26,wall,2)]
    for z in posts_z: p+=[(x,roof+2,z,2,-13-wall-(roof+2),2) for x in (-15,13)]
    return p+[(-15,roof,min(posts_z),30,2,max(posts_z)-min(posts_z)+2)]
def car(back,front,posts_z,hoodz=14,roof=-36,wall=10):
    return dict(paint=body(back,front,wall,roof,posts_z,hoodz), hood=[(-15,-22,hoodz,30,9,front-hoodz)],
        dark=chassis+[(-13,-15,back,26,2,hoodz-back),(-18,-26,hoodz-3,3,3,2),(15,-26,hoodz-3,3,3,2)], chrome=bumpers(front=front,back=back-2),
        seat=[], glass=[(-13,roof+2,max(posts_z)+1,26,-13-wall-roof-2,0.5),(-13,roof+2,min(posts_z),26,-13-wall-roof-2,0.5)],
        **lamps(front=front,back=back-1,y=-20))
V+=[None]*8
V[16]=car(-24,28,(-23,-4,10))
V[17]=car(-32,30,(-31,-16,0,13),hoodz=18,roof=-39)
V[18]=car(-32,30,(-20,-4,8),hoodz=16)
V[18]['head']+=[(-7,-39,-6,14,3,5)]; V[18]['dark']+=[(x,-20,z,0.4,3,3) for x in (-15.4,15) for z in range(-28,12,6)]
V[19]=car(-52,44,(-36,-18,0,20),hoodz=28,roof=-34)
V[19]['dark']+=[(-10,-13,-50,20,6,20),(-10,-13,30,20,6,12)]
V[20]=dict(paint=[(-7,-18,-22,14,7,30),(-4,-15,8,8,5,24),(-12,-11,30,24,2,6),(-13,-30,-32,26,2,7),(-14,-16,-16,7,5,22),(7,-16,-16,7,5,22)], hood=[(-6,-19,8,12,7,8)],
    dark=[(-6,-11,-24,12,3,46),(-18,-10,23,36,1.5,2),(-18,-10,-23,36,1.5,2),(-9,-28,-31,2,11,3),(7,-28,-31,2,11,3),(-7,-25,-14,14,7,2)],
    chrome=[(-4,-16,-32,3,3,10),(1,-16,-32,3,3,10)], head=[], tail=[(-2,-17,-33,4,3,1)], seat=[], glass=[(-5,-22,7,10,4,0.5)])
def bike(paint,dark,chrome,seat,head,tail): return dict(paint=paint,dark=dark,chrome=chrome,seat=seat,head=head,tail=tail,hood=[],glass=[])
V[21]=bike([(-4.5,-23,0,9,9,12),(-4,-25,11,8,12,6),(-2.5,-21,-19,5,5,14),(-4,-12,-4,8,4,14)],[(-1.5,-13,-16,3,3,32),(-2.5,-18,16,1,13,1.5),(1.5,-18,16,1,13,1.5),(-8,-24,10,16,1.5,1.5)],
    [(2.5,-13,-23,3,3,12)],[(-3,-21,-12,6,3,12)],[(-3,-22,17,6,3,1)],[(-1.5,-20,-20,3,2,1)])
V[22]=bike([(-3,-24,0,6,6,10),(-2.5,-19,13,5,1.5,9),(-2.5,-22,-22,5,2,12)],[(-1.5,-16,-15,3,3,30),(-3,-28,12,1,20,1.5),(2,-28,12,1,20,1.5),(-10,-29,11,20,1.5,1.5),(-3,-20,-6,6,4,8)],
    [(3,-18,-21,2,2,12)],[(-2.5,-23,-13,5,3,14)],[(-2,-26,13,4,3,1)],[(-1.5,-20,-23,3,2,1)])
V[23]=bike([(-4.5,-21,0,9,6,11),(-4,-15,-22,8,3,10),(-3.5,-15,14,7,2,9)],[(-1.5,-11,-18,3,3,36),(-3,-24,14,1,16,1.5),(2,-24,14,1,16,1.5),(-10,-30,10,20,1.5,1.5),(-10,-30,7,1.5,1.5,4),(8.5,-30,7,1.5,1.5,4)],
    [(-7,-10,-24,3,3,18),(4,-10,-24,3,3,18),(-4,-14,-4,8,6,9)],[(-3.5,-18,-14,7,3,14)],[(-2.5,-25,15,5,5,1)],[(-1.5,-14,-23,3,2,1)])
SEATS+=[row(1,16)+row(-13,16), row(4,16)+row(-10,16)+row(-24,16), row(2,16)+row(-11,16), row(14,15)+row(-10,15)+row(-34,15),
        [(0,-6,14)], [(0,-4,21),(0,-12,21)], [(0,-4,23),(0,-11,23)], [(0,-5,18),(0,-13,18)]]
def seatboxes(i):
    out=[]
    for x,z,t in SEATS[i]: out+=[(x-4.5,-t,z-2,9,2,8),(x-4.5,-t-11,z-4,9,11,2),(x-1.5,-t+2,z,3,max(0.5,t-15),3)]
    return out
for i in (16,17,18,19): V[i]['seat']=seatboxes(i)
V[20]['seat']=[(-4,-14,-9,8,2,9),(-4,-24,-13,8,11,2)]
KIND+=[0,0,0,0,2,4,4,4]
AXLES.update({16:[19,-17],19:[36,-40],20:[24,-22]}); TRACK.update({20:17})

# ---------- lampu rotator (bisa dinyalakan) ----------
BEACON={11:(-45,18),12:(-45,20),13:(-37,-4)}
for i,(y,z) in BEACON.items():
    V[i]['tail']=[b for b in V[i]['tail'] if b[1]!=y]
    V[i]['glass']=[b for b in V[i]['glass'] if b[1]!=y]

# ---------- setir ----------
BARS={}
for i in BIKES:
    bar=[b for b in V[i]['dark'] if b[3]>=16]
    V[i]['dark']=[b for b in V[i]['dark'] if b[3]<16]
    pz=bar[0][2]
    BARS[i]=((0,0,pz),[('dark',(x,y,z-pz,w,h,d)) for x,y,z,w,h,d in bar])
for i in range(N):
    if i in BIKES: continue
    x,z,t=SEATS[i][0]
    r=3 if i==20 else 4
    BARS[i]=((x,-(t+7),z+(7 if i!=20 else 9)),[('dark',(-r,-r,0,2*r,1,1)),('dark',(-r,r-1,0,2*r,1,1)),('dark',(-r,-r+1,0,1,2*r-2,1)),('dark',(r-1,-r+1,0,1,2*r-2,1)),('dark',(-r+1,-0.5,0,2*r-2,1,1))])

# ---------- pintu: potong dari dinding samping ----------
DOORZ={0:(-6,12),1:(-6,12),2:(-8,12),3:(12,28),5:(14,28),6:(22,36),7:(6,22),9:(-10,10),10:(-6,12),11:(12,28),12:(12,28),13:(-6,12),15:(-6,10),16:(-6,12),17:(2,16),18:(-6,12),19:(8,24)}
DOORS={}
for i,(z0,z1) in DOORZ.items():
    parts={-1:[],1:[]}
    for g in ('paint','chrome'):
        keep=[]
        for b in V[i][g]:
            x,y,z,w,h,d=b; side=-1 if x<0 else 1
            a,c=max(z,z0),min(z+d,z1)
            if abs(x+w/2)<12 or w>4 or h<3 or d<4 or c<=a or (i==6 and side>0):
                keep.append(b); continue
            if a>z: keep.append((x,y,z,w,h,a-z))
            if z+d>c: keep.append((x,y,c,w,h,z+d-c))
            parts[side].append((g,(x,y,a,w,h,c-a)))
        V[i][g]=keep
    for side,pl in parts.items():
        paints=[b for g,b in pl if g=='paint']
        if not paints: continue
        x,y,z,w,h,d=max(paints,key=lambda b:b[4]*b[5])
        pl.append(('chrome',(x-0.3 if side<0 else x+w-0.7,y+2,z+1,1,1,3)))  # gagang
        DOORS[(i,side)]=((side*14,0,z1),[(g,(bx-side*14,by,bz-z1,bw,bh,bd)) for g,(bx,by,bz,bw,bh,bd) in pl])

# ---------- model ----------
exec(between(P8,"methods=''","def arr(a)"))
def extra(name,pose,boxes):
    groups={}
    for g,b in boxes: groups.setdefault(g,[]).append(b)
    return part(name,cubes(groups.items()),'PartPose.offset(%s)'%', '.join(map(f,pose)))
methods+='\n'
for i in range(N):
    methods+='    private static void extra%d(PartDefinition root) {\n'%i
    methods+=extra('steer_%d'%i,*BARS[i])
    for side,s in ((-1,0),(1,1)):
        if (i,side) in DOORS: methods+=extra('door_%d_%d'%(i,s),*DOORS[(i,side)])
    if i in BEACON:
        y,z=BEACON[i]
        methods+=part('red_%d'%i,'CubeListBuilder.create().texOffs(224, 192).addBox(-9.0F, %s, %s, 8.0F, 3.0F, 5.0F)'%(f(y),f(z)))
        methods+=part('blue_%d'%i,'CubeListBuilder.create().texOffs(192, 208).addBox(1.0F, %s, %s, 8.0F, 3.0F, 5.0F)'%(f(y),f(z)))
    methods+='    }\n\n'
methods+='    private static void phone(PartDefinition root) {\n'+part('phone','CubeListBuilder.create().texOffs(0, 96).addBox(-2.0F, -3.0F, -1.2F, 4.0F, 6.0F, 1.0F).texOffs(192, 208).addBox(-1.5F, -2.5F, -1.5F, 3.0F, 5.0F, 0.3F)')+'    }\n'
w=between(P8,"def arr(a)","sub(J+'client/FuelHoseRenderer.java'")
def mod(old,new):
    global w; assert old in w,old; w=w.replace(old,new)
mod('range(16)','range(N)'); w=w.replace('range(16)','range(N)')
mod('new ModelPart[16];\n    private final ModelPart[] hoods = new ModelPart[16];','''new ModelPart[24];
    private final ModelPart[] hoods = new ModelPart[24];
    private final ModelPart[] steers = new ModelPart[24];
    private final ModelPart[][] doors = new ModelPart[24][2];
    private final ModelPart[] reds = new ModelPart[24];
    private final ModelPart[] blues = new ModelPart[24];
    private final ModelPart phone;''')
w=w.replace('i < 16; i++','i < 24; i++')
mod('        motorBlock = root.getChild("motor");','''        for (int i = 0; i < 24; i++) {
            steers[i] = root.getChild("steer_" + i);
            for (int s = 0; s < 2; s++) {
                doors[i][s] = root.hasChild("door_" + i + "_" + s) ? root.getChild("door_" + i + "_" + s) : null;
            }
            reds[i] = root.hasChild("red_" + i) ? root.getChild("red_" + i) : null;
            blues[i] = root.hasChild("blue_" + i) ? root.getChild("blue_" + i) : null;
        }
        phone = root.getChild("phone");
        motorBlock = root.getChild("motor");''')
mod('@CALLS@        tires(root);','@CALLS@        tires(root);\n        phone(root);')
mod('boolean bike = v == 4 || v == 8;','''boolean bike = v == 4 || v == 8 || v >= 21;
        for (int i = 0; i < 24; i++) {
            boolean shown = v == i;
            steers[i].visible = shown;
            if (i == 4 || i == 8 || i >= 21) {
                steers[i].yRot = state.steer * 0.5F;
            } else {
                steers[i].zRot = state.steer * 1.6F;
            }
            for (int s = 0; s < 2; s++) {
                if (doors[i][s] != null) {
                    doors[i][s].visible = shown;
                    doors[i][s].yRot = state.door * (s == 0 ? 1.15F : -1.15F);
                }
            }
            if (reds[i] != null) {
                boolean left = ((int) state.ageInTicks / 4) % 2 == 0;
                reds[i].visible = shown && (!state.beacon || left);
                blues[i].visible = shown && (!state.beacon || !left);
            }
        }
        phone.visible = state.phone && !bike;
        if (phone.visible) {
            phone.x = steers[v].x;
            phone.y = steers[v].y;
            phone.z = steers[v].z;
        }''')
mod('tire.z = v == 4 ? (i == 0 ? 18 : -18) : (i == 0 ? 17 : -15);','tire.z = v == 8 ? (i == 0 ? 17 : -15) : (i == 0 ? 18 : -18);')
mod('if (v == 4) {','if (v == 4 || v >= 21) {')
mod('patches/8_perbaikan.sh','patches/9_fitur_baru.sh')
mod(".replace('@CALLS@',''.join('        body%d(root);\\n'%i for i in range(N)))",".replace('@CALLS@',''.join('        body%d(root);\\n        extra%d(root);\\n'%(i,i) for i in range(N)))")
exec(w)
sub(J+'client/FuelHoseRenderer.java',': vehicle.getVariant() == 4 ?',': vehicle.getVariant() == 4 || vehicle.getVariant() >= 21 ?')
# warna biru rotator di tekstur
for n in range(16):
    p=A+'textures/entity/paint_%d.png'%n; wd,ht,rows=png_read(p)
    for y in range(208,232):
        for x in range(192,230): rows[y][x*4:x*4+4]=bytes([40,90,255,255])
    png_write(p,wd,ht,rows)
sub(J+'client/PickupTruckRenderState.java','public int color;','public int color;\n    public float door;\n    public boolean beacon;\n    public boolean phone;')
sub(J+'client/PickupTruckRenderer.java','state.color = entity.getColor();','state.color = entity.getColor();\n        state.door = entity.getDoorAmount(partialTick);\n        state.beacon = entity.isBeaconOn();\n        state.phone = entity.hasPhone();')

# ---------- data & aset kendaraan baru ----------
CARS=['pickup_truck','sedan','sport_car','box_truck','motorcycle','cargo_truck','bus','angkot','scooter','supercar','monster_truck','ambulance','fire_truck','police_car','tractor','jeep',
      'hatchback','family_car','taxi','limousine','formula_car','sport_bike','trail_bike','cruiser_bike']
FRAMES=['truck_body','sedan_body','sport_body','box_body','bike_body','cargo_body','bus_body','angkot_body','scooter_body','supercar_body','monster_body','ambulance_body','fire_body','police_body','tractor_body','jeep_body',
      'hatchback_body','family_body','taxi_body','limousine_body','formula_body','sport_bike_body','trail_body','cruiser_body']
DEFAULT=[14,11,4,0,15,13,9,5,3,1,5,0,14,15,13,12,3,8,4,15,14,14,1,15]
NEW=range(16,24)
src=between(P8,"# ---------- ikon ----------","for i in range(16):").replace('i in (4,8)','i in BIKES')
exec(src)
for i in range(N):
    for g in ('paint','chrome'):
        for (k,side),(pose,pl) in DOORS.items():
            if k==i: V[i][g]=V[i][g]+[(x+pose[0],y,z+pose[2],wd,h,d) for gg,(x,y,z,wd,h,d) in pl if gg==g]
    icon(CARS[i],i,True); icon(FRAMES[i],i,False)
def shapeless(name,ing,result,comp=None):
    r={'id':'garasiku:'+result,'count':1}
    if comp: r['components']=comp
    write(D+'recipe/%s.json'%name,json.dumps({'type':'minecraft:crafting_shapeless','category':'misc','ingredients':ing,'result':r}))
def colorcomp(n): return {'minecraft:custom_model_data':{'floats':[n],'colors':[RGB[n]]}}
for i,base,mat in ((16,'sedan_body','stick'),(17,'angkot_body','iron_nugget'),(18,'sedan_body','gold_nugget'),(19,'sedan_body','iron_block'),(20,'sport_body','redstone'),(21,'bike_body','gold_ingot'),(22,'bike_body','iron_nugget'),(23,'bike_body','iron_ingot')):
    shapeless(FRAMES[i],['garasiku:'+base,'minecraft:'+mat],FRAMES[i])
    write(D+'recipe/%s.json'%CARS[i],json.dumps({'type':'minecraft:crafting_shaped','category':'misc','pattern':['WBW',' E '] if i in BIKES else ['WBW',' E ','W W'],
        'key':{'W':'garasiku:'+ITEMS[KIND[i]],'B':'garasiku:'+FRAMES[i],'E':'garasiku:engine'},'result':{'id':'garasiku:'+CARS[i],'count':1}}))
    for n in range(16): shapeless('dye/%s_%s'%(FRAMES[i],NAMES[n]),['garasiku:'+FRAMES[i],'minecraft:%s_dye'%NAMES[n]],FRAMES[i],colorcomp(n))

# ---------- cat semprot & HP ----------
for n in range(16): shapeless('spray/%s'%NAMES[n],['minecraft:iron_ingot','minecraft:iron_nugget','minecraft:%s_dye'%NAMES[n]],'spray_can',colorcomp(n))
shapeless('phone',['minecraft:iron_ingot','minecraft:glass_pane','minecraft:redstone'],'phone')
def flat(name,boxes,tint=None):
    els=[]
    for lo,hi,cell,t in boxes:
        u,v=cell%4*4+1,cell//4*4+1
        face=dict(uv=[u,v,u+2,v+2],texture='#p')
        if t: face['tintindex']=0
        els.append({'from':lo,'to':hi,'faces':{k:face for k in ('north','south','east','west','up','down')}})
    write(A+'models/item/%s.json'%name,json.dumps({'parent':'minecraft:block/block','textures':{'p':'garasiku:block/veh','particle':'garasiku:block/veh'},'elements':els}))
    model={'type':'minecraft:model','model':'garasiku:item/'+name}
    if tint is not None: model['tints']=[{'type':'minecraft:custom_model_data','index':0,'default':tint}]
    write(A+'items/%s.json'%name,json.dumps({'model':model}))
flat('spray_can',[([5,0,5],[11,10,11],0,True),([5,10,5],[11,11,11],3,False),([7,11,7],[9,13,9],2,False),([7,12,9],[9,13,10],3,False),([4.9,3,4.9],[11.1,6,11.1],3,False)],RGB[14])
flat('phone',[([4,0,7],[12,16,9],2,False),([4.8,2,6.8],[11.2,14.5,7],7,False),([4.8,2,9],[11.2,14.5,9.2],7,False),([7,0.6,6.8],[9,1.4,7],3,False)])

p=J+'registry/ModItems.java'
new='    public static final Item SPRAY_CAN = register("spray_can", Item::new, new Item.Properties().durability(16));\n    public static final Item PHONE = register("phone", id.garasiku.item.PhoneItem::new, new Item.Properties().stacksTo(1));\n'
new+=''.join('    public static final Item %s = frame("%s", %d);\n    public static final Item %s = car("%s", %d);\n'%(FRAMES[i].upper(),FRAMES[i],i,CARS[i].upper(),CARS[i],i) for i in NEW)
sub(p,'    private static Item frame(',new+'\n    private static Item frame(')
p=J+'registry/ModTabs.java'
def tabadd(after,names): sub(p,'output.accept(ModItems.%s);\n'%after,'output.accept(ModItems.%s);\n'%after+''.join('                    output.accept(ModItems.%s);\n'%n for n in names))
tabadd('JEEP',[CARS[i].upper() for i in (16,17,18,19,20)])
tabadd('SCOOTER',[CARS[i].upper() for i in (21,22,23)])
tabadd('JEEP_BODY',[FRAMES[i].upper() for i in NEW])
tabadd('WRENCH',['SPRAY_CAN','PHONE'])

write(J+'item/PhoneItem.java','''package id.garasiku.item;

import net.minecraft.world.InteractionHand;
import net.minecraft.world.InteractionResult;
import net.minecraft.world.entity.player.Player;
import net.minecraft.world.item.Item;
import net.minecraft.world.level.Level;

public class PhoneItem extends Item {
    /** diisi oleh sisi client untuk membuka layar HP */
    public static Runnable opener = () -> { };

    public PhoneItem(Item.Properties properties) {
        super(properties);
    }

    @Override
    public InteractionResult use(Level level, Player player, InteractionHand hand) {
        if (level.isClientSide()) {
            opener.run();
        }
        return InteractionResult.SUCCESS;
    }
}
''')
write(J+'client/GpsMap.java','''package id.garasiku.client;

import net.minecraft.client.Minecraft;
import net.minecraft.client.gui.GuiGraphics;
import net.minecraft.core.BlockPos;
import net.minecraft.world.level.levelgen.Heightmap;

public final class GpsMap {
    private static final int CELLS = 32;
    private static final int[] COLORS = new int[CELLS * CELLS];
    private static long updated = -100;
    public static BlockPos target;

    public static void draw(GuiGraphics g, Minecraft client, int x, int y, int cell) {
        if (client.player == null || client.level == null) {
            return;
        }
        int px = client.player.getBlockX();
        int pz = client.player.getBlockZ();
        long now = client.level.getGameTime();
        if (Math.abs(now - updated) >= 10) {
            updated = now;
            BlockPos.MutableBlockPos pos = new BlockPos.MutableBlockPos();
            for (int i = 0; i < CELLS; i++) {
                for (int j = 0; j < CELLS; j++) {
                    int wx = px + (i - CELLS / 2) * 2;
                    int wz = pz + (j - CELLS / 2) * 2;
                    int height = client.level.getHeight(Heightmap.Types.WORLD_SURFACE, wx, wz);
                    pos.set(wx, height - 1, wz);
                    COLORS[i * CELLS + j] = 0xFF000000 | client.level.getBlockState(pos).getMapColor(client.level, pos).col;
                }
            }
        }
        int size = CELLS * cell;
        g.fill(x - 2, y - 2, x + size + 2, y + size + 2, 0xFF202020);
        for (int i = 0; i < CELLS; i++) {
            for (int j = 0; j < CELLS; j++) {
                g.fill(x + i * cell, y + j * cell, x + (i + 1) * cell, y + (j + 1) * cell, COLORS[i * CELLS + j]);
            }
        }
        int cx = x + size / 2;
        int cy = y + size / 2;
        double yaw = Math.toRadians(client.player.getYRot());
        int hx = cx + (int) Math.round(-Math.sin(yaw) * 5);
        int hy = cy + (int) Math.round(Math.cos(yaw) * 5);
        g.fill(cx - 2, cy - 2, cx + 2, cy + 2, 0xFFFF2020);
        g.fill(hx - 1, hy - 1, hx + 1, hy + 1, 0xFFFFFFFF);
        g.drawString(client.font, "U", cx - 2, y + 1, 0xFFFFFFFF, true);
        if (target != null) {
            double dx = target.getX() - px;
            double dz = target.getZ() - pz;
            int tx = cx + (int) Math.max(-size / 2.0 + 2, Math.min(size / 2.0 - 2, dx / 2 * cell));
            int ty = cy + (int) Math.max(-size / 2.0 + 2, Math.min(size / 2.0 - 2, dz / 2 * cell));
            g.fill(tx - 2, ty - 2, tx + 2, ty + 2, 0xFFFFE000);
            g.drawString(client.font, (int) Math.sqrt(dx * dx + dz * dz) + " m", x + 1, y + size - 9, 0xFFFFE000, true);
        }
    }

    private GpsMap() {
    }
}
''')
write(J+'client/PhoneScreen.java','''package id.garasiku.client;

import net.minecraft.client.gui.GuiGraphics;
import net.minecraft.client.gui.components.Button;
import net.minecraft.client.gui.screens.Screen;
import net.minecraft.network.chat.Component;

public class PhoneScreen extends Screen {
    private int app = 0;
    private String display = "0";
    private double stored = 0;
    private char operator = ' ';
    private boolean fresh = true;

    public PhoneScreen() {
        super(Component.literal("HP"));
    }

    @Override
    protected void init() {
        int left = width / 2 - 70;
        int top = Math.max(4, height / 2 - 105);
        String[] apps = {"Jam", "Peta", "Pesan", "Hitung"};
        for (int i = 0; i < apps.length; i++) {
            int index = i;
            add(apps[i], left + 4 + i * 33, top + 186, 33, () -> {
                app = index;
                rebuildWidgets();
            });
        }
        if (app == 1) {
            add("Tandai sini", left + 6, top + 162, 62, () -> {
                if (minecraft.player != null) {
                    GpsMap.target = minecraft.player.blockPosition();
                }
            });
            add("Hapus", left + 72, top + 162, 62, () -> GpsMap.target = null);
        } else if (app == 2) {
            String[] messages = {"Aku OTW!", "Tunggu ya", "Jemput aku dong", "Kirim lokasiku"};
            for (int i = 0; i < messages.length; i++) {
                String text = messages[i];
                add(text, left + 10, top + 40 + i * 24, 120, () -> send(text));
            }
        } else if (app == 3) {
            String keys = "789/456x123-C0=+";
            for (int i = 0; i < keys.length(); i++) {
                char key = keys.charAt(i);
                add(String.valueOf(key), left + 10 + (i % 4) * 30, top + 60 + (i / 4) * 24, 28, () -> press(key));
            }
        }
    }

    private void add(String label, int x, int y, int w, Runnable action) {
        addRenderableWidget(Button.builder(Component.literal(label), b -> action.run()).bounds(x, y, w, 20).build());
    }

    private void send(String text) {
        if (minecraft.player == null) {
            return;
        }
        if (text.equals("Kirim lokasiku")) {
            text = "Posisiku: " + minecraft.player.getBlockX() + " " + minecraft.player.getBlockY() + " "
                    + minecraft.player.getBlockZ();
        }
        minecraft.player.connection.sendChat(text);
        onClose();
    }

    private void press(char key) {
        if (key >= '0' && key <= '9') {
            if (fresh || display.equals("0")) {
                display = String.valueOf(key);
            } else if (display.length() < 12) {
                display += key;
            }
            fresh = false;
        } else if (key == 'C') {
            display = "0";
            stored = 0;
            operator = ' ';
            fresh = true;
        } else {
            double value = Double.parseDouble(display);
            double result = switch (operator) {
                case '+' -> stored + value;
                case '-' -> stored - value;
                case 'x' -> stored * value;
                case '/' -> value == 0 ? 0 : stored / value;
                default -> value;
            };
            stored = result;
            operator = key == '=' ? ' ' : key;
            display = result == Math.rint(result) ? String.valueOf((long) result) : String.valueOf(result);
            fresh = true;
        }
    }

    @Override
    public void render(GuiGraphics g, int mouseX, int mouseY, float delta) {
        int left = width / 2 - 70;
        int top = Math.max(4, height / 2 - 105);
        g.fill(left - 3, top - 3, left + 143, top + 213, 0xFF101014);
        g.fill(left, top, left + 140, top + 210, 0xFF24344C);
        if (app == 0 && minecraft.level != null) {
            long time = minecraft.level.getDayTime();
            long hour = (time / 1000 + 6) % 24;
            long minute = (time % 1000) * 60 / 1000;
            g.drawCenteredString(font, String.format("%02d:%02d", hour, minute), width / 2, top + 50, 0xFFFFFFFF);
            g.drawCenteredString(font, "Hari ke-" + (time / 24000 + 1), width / 2, top + 66, 0xFFC0D0E0);
            if (minecraft.player != null) {
                g.drawCenteredString(font, "X " + minecraft.player.getBlockX() + "  Z " + minecraft.player.getBlockZ(),
                        width / 2, top + 90, 0xFFC0D0E0);
            }
        } else if (app == 1) {
            GpsMap.draw(g, minecraft, width / 2 - 64, top + 20, 4);
        } else if (app == 3) {
            g.fill(left + 10, top + 30, left + 128, top + 50, 0xFF000000);
            g.drawString(font, display, left + 14, top + 36, 0xFF80FF80, false);
        }
        super.render(g, mouseX, mouseY, delta);
    }

    @Override
    public boolean isPauseScreen() {
        return false;
    }
}
''')
sub(J+'client/GarasikuClient.java','VehicleKeys.init();','VehicleKeys.init();\n        id.garasiku.item.PhoneItem.opener = () ->\n                net.minecraft.client.Minecraft.getInstance().setScreen(new PhoneScreen());')
sub(J+'client/TruckHud.java','        Minecraft client = Minecraft.getInstance();\n','''        Minecraft client = Minecraft.getInstance();
        if (client.player != null && client.player.getVehicle() instanceof PickupTruckEntity car && car.hasPhone()) {
            GpsMap.draw(graphics, client, graphics.guiWidth() - 68, 6, 2);
        }
''')

# ---------- tombol ----------
p=J+'network/VehicleKeyPayload.java'
sub(p,'public static final int SEAT = 100;','public static final int SEAT = 100;\n    public static final int DOOR = 101;\n    public static final int SIREN = 102;\n    public static final int BEACON = 103;\n    public static final int PHONE = 104;')
p=J+'client/VehicleKeys.java'
sub(p,'        ClientTickEvents.END_CLIENT_TICK.register(client -> {\n','''        KeyMapping door = register("key.garasiku.door", GLFW.GLFW_KEY_V, category);
        KeyMapping siren = register("key.garasiku.siren", GLFW.GLFW_KEY_J, category);
        KeyMapping beacon = register("key.garasiku.beacon", GLFW.GLFW_KEY_K, category);
        KeyMapping phone = register("key.garasiku.phone", GLFW.GLFW_KEY_N, category);

        ClientTickEvents.END_CLIENT_TICK.register(client -> {
            while (door.consumeClick()) {
                if (client.player != null) {
                    ClientPlayNetworking.send(new VehicleKeyPayload(VehicleKeyPayload.DOOR));
                }
            }
            poll(client, siren, VehicleKeyPayload.SIREN);
            poll(client, beacon, VehicleKeyPayload.BEACON);
            poll(client, phone, VehicleKeyPayload.PHONE);
''')
p=J+'network/ModNetworking.java'
sub(p,'            // hanya supir','''            if (payload.action() == VehicleKeyPayload.DOOR) {
                if (player.getVehicle() instanceof PickupTruckEntity truck) {
                    truck.toggleDoor();
                } else {
                    for (PickupTruckEntity truck : player.level().getEntitiesOfClass(
                            PickupTruckEntity.class, player.getBoundingBox().inflate(2.5))) {
                        truck.toggleDoor();
                        break;
                    }
                }
                return;
            }
            // hanya supir''')

# ---------- entity ----------
p=J+'entity/PickupTruckEntity.java'
s=read(p)
def rep(old,new):
    global s; assert s.count(old)==1,old; s=s.replace(old,new)
rep('Mth.clamp(variant, 0, 15)','Mth.clamp(variant, 0, 23)')
a=s.index('private float maxSpeed() {'); b=s.index('\n    }\n',a)
KMH=[170,180,250,110,120,90,100,100,100,320,110,150,100,200,40,140,170,170,170,160,340,280,130,180]
s=s[:a]+'private float maxSpeed() {\n        // sebanding dengan kecepatan puncak aslinya (km/jam x 0.0065 blok/tick)\n        return new float[] {%s}[getVariant()];'%', '.join('%.2fF'%(k*0.0065) for k in KMH)+s[b:]
rep('return getVariant() == 4 || getVariant() == 8 ? 2 :','return getVariant() == 4 || getVariant() == 8 || getVariant() >= 21 ? 2 :')
rep('1, 5, 0, 14, 15, 13, 12}','1, 5, 0, 14, 15, 13, 12, 3, 8, 4, 15, 14, 14, 1, 15}')
for fn,lst in (('vehicleItem',[c.upper() for c in CARS]),('frameItem',[c.upper() for c in FRAMES]),('wheelItem',[CONST[k] for k in KIND])):
    a=s.index('net.minecraft.world.item.Item %s() {'%fn); b=s.index('\n    }\n',a)
    s=s[:a]+'net.minecraft.world.item.Item %s() {\n        return new net.minecraft.world.item.Item[] {%s}[getVariant()];'%(fn,', '.join('ModItems.'+x for x in lst))+s[b:]
rep('case 4, 8 -> EntityDimensions.scalable(0.8F, 1.2F);','case 4, 8, 21, 22, 23 -> EntityDimensions.scalable(0.8F, 1.2F);')
a=s.index('hornCooldown = new int[]'); b=s.index('playSound(SoundEvent.createVariableRangeEvent',a)
HORN=['car','car','sport','box','bike','truck','bus','angkot','scooter','sport','truck','truck','truck','car','tractor','car','car','car','car','car','sport','bike','scooter','truck']
s=s[:a]+'hornCooldown = 14;\n                    String horn = new String[] {%s}[getVariant()];\n                    '%', '.join('"%s"'%h for h in HORN)+s[b:]
rep('15, 15, 14, 15, 14, 11, 14}','15, 15, 14, 15, 14, 11, 14, 14, 14, 14, 14, 10, 14, 12, 13}')
rep('7, 6, 5, 6, 5, 4, 5}','7, 6, 5, 6, 5, 4, 5, 5, 5, 5, 5, 3, 6, 4, 5}')
a=s.index('    private static final double[][][] SEAT_POS'); b=s.index('    private static final List<EntityDataAccessor<Integer>> SEATS')
pos=',\n'.join('        {%s}'%', '.join('{%.3f, %.3f, %.3f}'%(-x/16,t/16,z/16) for x,z,t in seats) for seats in SEATS)
s=s[:a]+'    private static final double[][][] SEAT_POS = {\n'+pos+'\n    };\n'+s[b:]
# rem dengan spasi, akselerasi mengikuti kecepatan puncak
rep('        if (input.forward() && !input.backward()) {','''        float accel = ACCELERATION * Math.max(1.0F, maxSpeed() / 0.8F);
        if (input.jump()) {
            speed = Mth.approach(speed, 0.0F, BRAKE * 1.8F);
        } else if (input.forward() && !input.backward()) {''')
rep('speed + ACCELERATION * (1.0F - 0.6F * speed / maxSpeed())','speed + accel * (1.0F - 0.6F * speed / maxSpeed())')
# pintu, sirine, rotator, HP
rep('    public void handleKey(int action) {','''    private static final EntityDataAccessor<Boolean> DOOR =
            SynchedEntityData.defineId(PickupTruckEntity.class, EntityDataSerializers.BOOLEAN);
    private static final EntityDataAccessor<Boolean> BEACON =
            SynchedEntityData.defineId(PickupTruckEntity.class, EntityDataSerializers.BOOLEAN);
    private static final EntityDataAccessor<Boolean> PHONE =
            SynchedEntityData.defineId(PickupTruckEntity.class, EntityDataSerializers.BOOLEAN);
    private boolean doorHeld;
    private int doorTimer;
    private boolean sirenOn;
    private int sirenTicks;
    private float door;
    private float doorOld;

    public void toggleDoor() {
        doorHeld = !doorHeld;
        doorTimer = 0;
        playSound(doorHeld ? SoundEvents.IRON_DOOR_OPEN : SoundEvents.IRON_DOOR_CLOSE, 0.7F, 1.3F);
    }

    public float getDoorAmount(float partialTick) {
        return Mth.lerp(partialTick, doorOld, door);
    }

    public boolean isBeaconOn() {
        return entityData.get(BEACON);
    }

    public boolean hasPhone() {
        return entityData.get(PHONE);
    }

    private boolean hasSiren() {
        return getVariant() >= 11 && getVariant() <= 13;
    }

    private void togglePhone() {
        if (!(getDriver() instanceof ServerPlayer driver)) {
            return;
        }
        if (hasPhone()) {
            entityData.set(PHONE, false);
            driver.getInventory().placeItemBackInInventory(new ItemStack(ModItems.PHONE));
            return;
        }
        for (int i = 0; i < driver.getInventory().getContainerSize(); i++) {
            ItemStack stack = driver.getInventory().getItem(i);
            if (stack.is(ModItems.PHONE)) {
                stack.shrink(1);
                entityData.set(PHONE, true);
                return;
            }
        }
        message(driver, "no_phone");
    }

    private void tickExtras() {
        if (doorTimer > 0) {
            doorTimer--;
        }
        entityData.set(DOOR, doorHeld || doorTimer > 0);
        if (sirenOn && getDriver() != null) {
            if (sirenTicks-- <= 0) {
                sirenTicks = 39;
                String siren = getVariant() == 11 ? "ambulance" : getVariant() == 12 ? "fire" : "police";
                playSound(SoundEvent.createVariableRangeEvent(Garasiku.id("horn_" + siren)), 3.0F, 1.0F);
            }
        } else {
            sirenTicks = 0;
        }
    }

    public void handleKey(int action) {''')
rep('            case VehicleKeyPayload.ENGINE -> toggleEngine();','''            case VehicleKeyPayload.ENGINE -> toggleEngine();
            case VehicleKeyPayload.SIREN -> {
                if (hasSiren()) {
                    sirenOn = !sirenOn;
                    message(getDriver(), sirenOn ? "siren_on" : "siren_off");
                }
            }
            case VehicleKeyPayload.BEACON -> {
                if (hasSiren()) {
                    entityData.set(BEACON, !isBeaconOn());
                }
            }
            case VehicleKeyPayload.PHONE -> togglePhone();''')
rep('            drive((ServerLevel) level());\n','            drive((ServerLevel) level());\n            tickExtras();\n')
rep('            capOld = cap;\n','            capOld = cap;\n            doorOld = door;\n            door = Mth.approach(door, entityData.get(DOOR) ? 1.0F : 0.0F, 0.12F);\n')
rep('        super.addPassenger(passenger);\n','        super.addPassenger(passenger);\n        doorTimer = 20;\n')
rep('        super.removePassenger(passenger);\n','        super.removePassenger(passenger);\n        doorTimer = 20;\n')
rep('        super.remove(reason);','        if (!level().isClientSide() && hasPhone() && reason.shouldDestroy()) {\n            spawnAtLocation((ServerLevel) level(), new ItemStack(ModItems.PHONE));\n        }\n        super.remove(reason);')
rep('        if (stack.getItem() instanceof net.minecraft.world.item.DyeItem dye) {','''        if (stack.is(ModItems.SPRAY_CAN)) {
            if (!client) {
                CustomModelData data = stack.get(DataComponents.CUSTOM_MODEL_DATA);
                Float paint = data == null ? null : data.getFloat(0);
                entityData.set(COLOR, paint == null ? 14 : Mth.clamp(paint.intValue(), 0, 15));
                stack.hurtAndBreak(1, player, hand == InteractionHand.MAIN_HAND
                        ? net.minecraft.world.entity.EquipmentSlot.MAINHAND : net.minecraft.world.entity.EquipmentSlot.OFFHAND);
                playSound(SoundEvents.FIRE_EXTINGUISH, 0.4F, 1.8F);
            }
            return InteractionResult.SUCCESS;
        }
        if (stack.getItem() instanceof net.minecraft.world.item.DyeItem dye) {''')
rep('SEATS.forEach(seat -> builder.define(seat, -1));','SEATS.forEach(seat -> builder.define(seat, -1));\n        builder.define(DOOR, false);\n        builder.define(BEACON, false);\n        builder.define(PHONE, false);')
rep('output.putInt("Color", entityData.get(COLOR));','output.putInt("Color", entityData.get(COLOR));\n        output.putBoolean("Phone", hasPhone());')
rep('entityData.set(COLOR, Mth.clamp(input.getIntOr("Color", -1), -1, 15));','entityData.set(COLOR, Mth.clamp(input.getIntOr("Color", -1), -1, 15));\n        entityData.set(PHONE, input.getBooleanOr("Phone", false));')
write(p,s)

# ---------- nama ----------
for lang,names,prefix,extra_keys in (('id_id',['Hatchback','Mobil Keluarga','Taksi','Limusin','Mobil Formula','Motor Sport','Motor Trail','Motor Cruiser'],'Rangka ',
        {'item.garasiku.spray_can':'Cat Semprot','item.garasiku.phone':'HP','key.garasiku.door':'Buka/tutup pintu','key.garasiku.siren':'Sirine','key.garasiku.beacon':'Lampu rotator','key.garasiku.phone':'Pasang/lepas HP',
         'message.garasiku.siren_on':'Sirine nyala','message.garasiku.siren_off':'Sirine mati','message.garasiku.no_phone':'Kamu tidak punya HP'}),
    ('en_us',['Hatchback','Family Car','Taxi','Limousine','Formula Car','Sport Bike','Trail Bike','Cruiser'],'Frame: ',
        {'item.garasiku.spray_can':'Spray Paint','item.garasiku.phone':'Phone','key.garasiku.door':'Open/close door','key.garasiku.siren':'Siren','key.garasiku.beacon':'Beacon lights','key.garasiku.phone':'Mount/unmount phone',
         'message.garasiku.siren_on':'Siren on','message.garasiku.siren_off':'Siren off','message.garasiku.no_phone':'You have no phone'})):
    p=A+'lang/%s.json'%lang; d=json.loads(read(p))
    for i,n in zip(NEW,names): d['item.garasiku.'+CARS[i]]=n; d['item.garasiku.'+FRAMES[i]]=prefix+n
    d.update(extra_keys); write(p,json.dumps(d,ensure_ascii=False,indent=1))
os.system("sed -i 's/^mod_version=.*/mod_version=2.2.0/' gradle.properties")
print('patch 9 selesai')
PYEOF
# SELESAI-PENUH
