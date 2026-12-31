#!/usr/bin/env bash
# Patch 4: bentuk asli tiap kendaraan, motor, truk, rangka per kendaraan, 16 warna
set -e
python3 - <<'PYEOF'
import json, os, re, struct, zlib
J='src/main/java/id/garasiku/'; A='src/main/resources/assets/garasiku/'; D='src/main/resources/data/garasiku/'
def read(p): return open(p,encoding='utf-8').read()
def write(p,s):
    os.makedirs(os.path.dirname(p),exist_ok=True); open(p,'w',encoding='utf-8').write(s)
def sub(p,old,new):
    s=read(p); assert s.count(old)==1, (p,old); write(p,s.replace(old,new))

# ---------- bentuk: (x,y,z,lebar,tinggi,panjang), -y = atas, +z = depan ----------
def bumpers(front=30,back=-34,w=32):
    return [(-w/2,-16,front,w,4,2),(-w/2,-16,back,w,4,2)]
def lamps(front=30,back=-33,y=-20):
    return dict(head=[(-14,y,front,5,3,1),(9,y,front,5,3,1)], tail=[(-15,y-1,back,3,4,1),(12,y-1,back,3,4,1)])
chassis=[(-10,-13,-30,20,6,60)]
seats=[(-12,-26,-2,10,12,2),(2,-26,-2,10,12,2),(-12,-15,0,24,1,8)]
def shift(boxes,dz): return [(x,y,z+dz,a,b,c) for x,y,z,a,b,c in boxes]

V=[None]*6
# 0 pickup double cabin
V[0]=dict(paint=[(-14.9,-21.9,28,29.8,8.9,1.9),(-15,-22,-12,2,9,26),(13,-22,-12,2,9,26),(-13,-24,-12,26,11,2),(-13,-24,12,26,11,2),
    (-15,-38,-12,30,2,24),(-15,-36,10,2,14,2),(13,-36,10,2,14,2),(-15,-36,0,2,14,2),(13,-36,0,2,14,2),(-15,-36,-12,2,14,2),(13,-36,-12,2,14,2),
    (-15,-22,-32,2,9,20),(13,-22,-32,2,9,20),(-13,-22,-32,26,9,2)], hood=[(-15,-22,14,30,9,16)],
    dark=chassis+[(-13,-15,-30,26,2,18),(5,-26,8,6,5,1),(-18,-27,11,3,4,2),(15,-27,11,3,4,2)], chrome=bumpers(), seat=seats+[(-12,-26,-10,24,12,2)], **lamps())
# 1 sedan: kap, kabin, bagasi
V[1]=dict(paint=[(-15,-22,28,30,9,2),(-15,-22,-13,2,9,27),(13,-22,-13,2,9,27),(-13,-24,12,26,11,2),(-15,-23,-33,30,10,20),
    (-13,-34,-10,26,2,17),(-15,-34,6,2,12,2),(13,-34,6,2,12,2),(-15,-34,-3,2,12,2),(13,-34,-3,2,12,2),(-15,-34,-11,2,12,3),(13,-34,-11,2,12,3),
    (-13,-28,-13,26,5,2)], hood=[(-15,-21,14,30,8,14)],
    dark=chassis+[(5,-26,8,6,5,1),(-18,-26,11,3,3,2),(15,-26,11,3,3,2)], chrome=bumpers()+[(-7,-19,30,14,3,1)], seat=seats+[(-12,-24,-10,24,10,2)], **lamps())
# 2 mobil balap: ceper dan berspoiler
V[2]=dict(paint=[(-16,-18,28,32,5,3),(-16,-20,-12,3,7,26),(13,-20,-12,3,7,26),(-13,-22,12,26,9,2),(-16,-21,-32,32,8,20),
    (-11,-28,-11,22,2,11),(-12,-27,0,2,6,2),(10,-27,0,2,6,2),(-12,-27,-12,2,6,3),(10,-27,-12,2,6,3),(-16,-29,-33,32,2,6)], hood=[(-16,-19,14,32,6,14),(-5,-22,18,10,3,8)],
    dark=chassis+[(-12,-27,-31,2,6,2),(10,-27,-31,2,6,2),(-16,-12,-12,3,2,26),(13,-12,-12,3,2,26),(5,-23,8,6,4,1)], chrome=[(-14,-13,-34,4,3,3),(10,-13,-34,4,3,3)],
    seat=[(-11,-21,-4,9,8,2),(2,-21,-4,9,8,2),(-11,-15,-2,22,1,8)], **lamps(front=31,y=-17))
# 3 truk boks
V[3]=dict(paint=[(-15,-44,-36,30,27,44),(-15,-24,10,2,11,20),(13,-24,10,2,11,20),(-15,-42,10,30,2,20),(-15,-40,28,2,16,2),(13,-40,28,2,16,2),
    (-15,-40,10,30,27,2)], hood=[(-15,-24,28,30,11,3)],
    dark=chassis+[(-13,-17,-30,26,4,40),(-15,-20,-18,3,6,11),(12,-20,-18,3,6,11),(5,-28,26,6,5,1),(-19,-30,27,3,7,2),(16,-30,27,3,7,2)],
    chrome=bumpers(front=31,back=-37), seat=shift(seats,16), **lamps(front=31,back=-37,y=-19))
# 4 motor
V[4]=dict(paint=[(-4,-22,0,8,6,10),(-3,-18,-18,6,4,11),(-2,-17,13,4,2,9),(-2,-19,12,4,9,3)], hood=[],
    dark=[(-1.5,-13,-15,3,3,30),(-3,-25,11,1,16,1.5),(2,-25,11,1,16,1.5),(-9,-26,11,18,1.5,1.5),(3,-10,-22,2,2,16),(-3,-19,-8,6,3,9)],
    chrome=[(2.5,-10.5,-24,3,3,9)], seat=[(-3.5,-20,-13,7,2,13)], head=[(-2.5,-23,13,5,3,1)], tail=[(-1.5,-19,-19,3,3,1)])
# 5 truk bak terbuka, 6 roda
V[5]=dict(paint=[(-15,-24,12,2,11,18),(13,-24,12,2,11,18),(-15,-43,12,30,2,18),(-15,-41,28,2,17,2),(13,-41,28,2,17,2),(-15,-41,12,30,28,2),
    (-17,-30,-40,2,13,48),(15,-30,-40,2,13,48),(-15,-30,6,30,13,2),(-15,-30,-40,30,13,2)], hood=[(-15,-24,28,30,11,5)],
    dark=chassis+[(-10,-13,-40,20,6,12),(-15,-17,-40,30,3,48),(5,-28,26,6,5,1),(-19,-31,28,3,7,2),(16,-31,28,3,7,2),(9,-46,13,3,4,3)],
    chrome=bumpers(front=33,back=-42,w=34), seat=shift(seats,17), **lamps(front=33,back=-41,y=-19))

TEX=dict(paint=(0,0),hood=(0,0),dark=(0,96),chrome=(0,176),head=(224,176),tail=(224,192),seat=(0,208))
def f(v): return '%sF'%float(v)
def cubes(groups):
    out=['CubeListBuilder.create()']
    for g,boxes in groups:
        if boxes:
            out.append('.texOffs(%d, %d)'%TEX[g])
            out+=['.addBox(%s)'%', '.join(map(f,b)) for b in boxes]
    return '\n                '.join(out)
def part(name,expr): return '        root.addOrReplaceChild("%s", %s, PartPose.ZERO);\n'%(name,expr)
mesh=''
for i,v in enumerate(V):
    mesh+=part('body_%d'%i,cubes([(g,v[g]) for g in ('paint','dark','chrome','head','tail','seat')]))
    mesh+=part('hood_%d'%i,cubes([('hood',v['hood'])]))

write(J+'client/PickupTruckModel.java','''package id.garasiku.client;

import net.minecraft.client.model.EntityModel;
import net.minecraft.client.model.geom.ModelPart;
import net.minecraft.client.model.geom.PartPose;
import net.minecraft.client.model.geom.builders.CubeListBuilder;
import net.minecraft.client.model.geom.builders.LayerDefinition;
import net.minecraft.client.model.geom.builders.MeshDefinition;
import net.minecraft.client.model.geom.builders.PartDefinition;

/** Dibuat otomatis oleh patches/4_kendaraan_baru.sh */
public class PickupTruckModel extends EntityModel<PickupTruckRenderState> {
    private final ModelPart[] bodies = new ModelPart[6];
    private final ModelPart[] hoods = new ModelPart[6];
    private final ModelPart[] wheels = new ModelPart[6];
    private final ModelPart[] bikeWheels = new ModelPart[2];
    private final ModelPart motorBlock;
    private final ModelPart bikeMotor;
    private final ModelPart jacks;
    private final ModelPart capHole;
    private final ModelPart capDoor;

    public PickupTruckModel(ModelPart root) {
        super(root);
        for (int i = 0; i < 6; i++) {
            bodies[i] = root.getChild("body_" + i);
            hoods[i] = root.getChild("hood_" + i);
            wheels[i] = root.getChild("wheel_" + i);
        }
        bikeWheels[0] = root.getChild("bike_0");
        bikeWheels[1] = root.getChild("bike_1");
        motorBlock = root.getChild("motor");
        bikeMotor = root.getChild("bike_motor");
        jacks = root.getChild("jacks");
        capHole = root.getChild("cap_hole");
        capDoor = root.getChild("cap_door");
    }

    public static LayerDefinition createBodyLayer() {
        MeshDefinition mesh = new MeshDefinition();
        PartDefinition root = mesh.getRoot();

'''+mesh+'''
        root.addOrReplaceChild("motor", CubeListBuilder.create().texOffs(0, 176)
                .addBox(-8, -20, 17, 16, 7, 9)
                .addBox(-6, -21.5F, 19, 3, 2, 5)
                .addBox(3, -21.5F, 19, 3, 2, 5), PartPose.ZERO);
        root.addOrReplaceChild("bike_motor", CubeListBuilder.create().texOffs(0, 176)
                .addBox(-3.5F, -16, -5, 7, 7, 11), PartPose.ZERO);

        CubeListBuilder jackShape = CubeListBuilder.create();
        for (int x : new int[] {-15, 7}) {
            jackShape.texOffs(0, 96).addBox(x, 2, -5, 8, 2, 10);
            jackShape.texOffs(0, 0).addBox(x + 2, -4, -2, 4, 6, 4);
            jackShape.texOffs(0, 176).addBox(x + 3, -7, -1, 2, 3, 2);
            jackShape.texOffs(0, 176).addBox(x + 1, -8, -3, 6, 1, 6);
        }
        root.addOrReplaceChild("jacks", jackShape, PartPose.ZERO);

        root.addOrReplaceChild("cap_hole", CubeListBuilder.create().texOffs(0, 96)
                .addBox(-15.2F, -20, -15, 0.2F, 5, 5), PartPose.ZERO);
        root.addOrReplaceChild("cap_door", CubeListBuilder.create().texOffs(0, 176)
                .addBox(-0.5F, -2.5F, -5, 0.5F, 5, 5), PartPose.offset(-15.3F, -17.5F, -10));

        // urutan: depan kanan, depan kiri, belakang...
        for (int i = 0; i < 6; i++) {
            wheel(root, "wheel_" + i, i % 2 == 0 ? 14 : -14, 0, i % 2 == 0 ? 3 : -4, 3);
        }
        wheel(root, "bike_0", 0, 18, 1.5F, 1.5F);
        wheel(root, "bike_1", 0, -18, -2.5F, 1.5F);

        return LayerDefinition.create(mesh, 256, 256);
    }

    private static void wheel(PartDefinition root, String name, float x, float z, float hubX, float half) {
        PartDefinition wheel = root.addOrReplaceChild(name, CubeListBuilder.create()
                .texOffs(128, 176).addBox(-half, -5, -5, half * 2, 10, 10),
                PartPose.offset(x, -6, z));
        wheel.addOrReplaceChild("round", CubeListBuilder.create()
                .texOffs(128, 176).addBox(-half + 0.1F, -5, -5, half * 2 - 0.2F, 10, 10),
                PartPose.rotation((float) (Math.PI / 4), 0, 0));
        wheel.addOrReplaceChild("hub", CubeListBuilder.create()
                .texOffs(192, 176)
                .addBox(hubX, -4, -1, 1, 8, 2)
                .addBox(hubX, -2, -2, 1, 4, 4),
                PartPose.ZERO);
    }

    @Override
    public void setupAnim(PickupTruckRenderState state) {
        super.setupAnim(state);
        int v = state.variant;
        boolean bike = v == 4;
        float spin = -state.wheelSpin;
        float turn = state.steer * 0.5F;
        float[] axles = v == 5 ? new float[] {23, -16, -31} : v == 3 ? new float[] {21, -23} : new float[] {21, -21};
        for (int i = 0; i < 6; i++) {
            bodies[i].visible = v == i;
            hoods[i].visible = v == i && state.motor == 2;
            wheels[i].visible = !bike && i < state.wheels && i / 2 < axles.length;
            if (i / 2 < axles.length) {
                wheels[i].z = axles[i / 2];
            }
            wheels[i].xRot = spin;
            wheels[i].yRot = i < 2 ? turn : 0.0F;
        }
        for (int i = 0; i < 2; i++) {
            bikeWheels[i].visible = bike && i < state.wheels;
            bikeWheels[i].xRot = spin;
            bikeWheels[i].yRot = i == 0 ? turn : 0.0F;
        }
        motorBlock.visible = !bike && state.motor > 0;
        motorBlock.z = v == 5 ? 3 : v == 3 ? 2 : 0;
        bikeMotor.visible = bike && state.motor > 0;
        jacks.visible = state.lifted;
        capHole.visible = !bike;
        if (bike) {
            capDoor.x = -4.1F;
            capDoor.y = -19;
            capDoor.z = 7;
        }
        capDoor.yRot = state.cap * 1.9F;
    }
}
''')

# ---------- warna ----------
NAMES=['white','orange','magenta','light_blue','yellow','lime','pink','gray','light_gray','cyan','purple','blue','brown','green','red','black']
RGB=[0xE9ECEC,0xF07613,0xBD44B3,0x3AAFD9,0xF8C627,0x70B919,0xED8DAC,0x3E4447,0x8E8E86,0x158991,0x792AAC,0x35399D,0x724728,0x546D1B,0xBB1B1F,0x1D1D21]
def png_read(p):
    d=open(p,'rb').read(); i=8; idat=b''
    while i<len(d):
        n=struct.unpack('>I',d[i:i+4])[0]; t=d[i+4:i+8]; c=d[i+8:i+8+n]; i+=12+n
        if t==b'IHDR': w,h,depth,ct=struct.unpack('>IIBB',c[:10]); assert (depth,ct)==(8,6)
        elif t==b'IDAT': idat+=c
    raw=zlib.decompress(idat); rows=[]; prev=bytearray(w*4); k=0
    for y in range(h):
        ft=raw[k]; line=bytearray(raw[k+1:k+1+w*4]); k+=1+w*4
        for x in range(w*4):
            a=line[x-4] if x>=4 else 0; b=prev[x]; c=prev[x-4] if x>=4 else 0
            if ft==1: line[x]=(line[x]+a)&255
            elif ft==2: line[x]=(line[x]+b)&255
            elif ft==3: line[x]=(line[x]+(a+b)//2)&255
            elif ft==4:
                q=a+b-c; pr=min((a,b,c),key=lambda z:abs(q-z)); line[x]=(line[x]+pr)&255
        rows.append(line); prev=line
    return w,h,rows
def png_write(p,w,h,rows):
    def ch(t,c): return struct.pack('>I',len(c))+t+c+struct.pack('>I',zlib.crc32(t+c))
    os.makedirs(os.path.dirname(p),exist_ok=True)
    open(p,'wb').write(b'\x89PNG\r\n\x1a\n'+ch(b'IHDR',struct.pack('>IIBBBBB',w,h,8,6,0,0,0))+ch(b'IDAT',zlib.compress(b''.join(b'\0'+bytes(r) for r in rows)))+ch(b'IEND',b''))
w,h,base=png_read(A+'textures/entity/pickup_truck.png')
for n,c in enumerate(RGB):
    rows=[bytearray(r) for r in base]
    for y in range(96):
        for x in range(w):
            if rows[y][x*4+3]:
                delta=rows[y][x*4]-190
                rows[y][x*4:x*4+3]=bytes(max(0,min(255,((c>>s)&255)+delta)) for s in (16,8,0))
    png_write(A+'textures/entity/paint_%d.png'%n,w,h,rows)

# ---------- ikon item ----------
CELL=dict(paint=0xF4F4F4,hood=0xF4F4F4,dark=0x26262A,chrome=0xB8BEC6,head=0xF5EDB0,tail=0xD03030,seat=0x93704B)
order=list(CELL); rows=[bytearray(64) for _ in range(16)]
for i,g in enumerate(order):
    c=CELL[g]
    for y in range(i//4*4,i//4*4+4):
        for x in range(i%4*4,i%4*4+4):
            rows[y][x*4:x*4+4]=bytes([c>>16,(c>>8)&255,c&255,255])
png_write(A+'textures/block/veh.png',16,16,rows)
DISPLAY=json.loads(read(A+'models/item/pickup_truck.json'))['display']
def element(box,g):
    x,y,z,a,b,c=box; s=0.33; i=order.index(g)
    lo=[8+x*s,3-(y+b)*s,8+z*s]; hi=[8+(x+a)*s,3-y*s,8+(z+c)*s]
    face=dict(uv=[i%4*4+1,i//4*4+1,i%4*4+3,i//4*4+3],texture='#p')
    if g in ('paint','hood'): face['tintindex']=0
    return {'from':[round(max(-16,min(32,n)),2) for n in lo],'to':[round(max(-16,min(32,n)),2) for n in hi],
            'faces':{d:face for d in ('north','south','east','west','up','down')}}
def icon(name,i,wheels,default):
    els=[element(b,g) for g in order for b in V[i][g]]
    if wheels:
        zs={4:[18,-18],5:[23,-16,-31],3:[21,-23]}.get(i,[21,-21])
        xs=[(-1.5,3)] if i==4 else [(-17,6),(11,6)]
        els+=[element((x,-11,z-5,wd,10,10),'dark') for z in zs for x,wd in xs]
    write(A+'models/item/%s.json'%name,json.dumps({'parent':'minecraft:block/block','textures':{'p':'garasiku:block/veh','particle':'garasiku:block/veh'},'elements':els,'display':DISPLAY}))
    write(A+'items/%s.json'%name,json.dumps({'model':{'type':'minecraft:model','model':'garasiku:item/'+name,
        'tints':[{'type':'minecraft:custom_model_data','index':0,'default':RGB[default]}]}}))

CARS=['pickup_truck','sedan','sport_car','box_truck','motorcycle','cargo_truck']
FRAMES=['truck_body','sedan_body','sport_body','box_body','bike_body','cargo_body']
DEFAULT=[14,11,4,0,15,13]
for i in range(6):
    icon(CARS[i],i,True,DEFAULT[i]); icon(FRAMES[i],i,False,DEFAULT[i])

# ---------- resep ----------
def recipe(name,obj): write(D+'recipe/%s.json'%name,json.dumps(obj))
def shaped(name,pattern,key,result):
    recipe(name,{'type':'minecraft:crafting_shaped','category':'misc','pattern':pattern,'key':key,'result':{'id':'garasiku:'+result,'count':1}})
glass={'G':'minecraft:glass_pane','I':'minecraft:iron_ingot'}
shaped('sedan_body',['GGG','III','I I'],glass,'sedan_body')
shaped('sport_body',[' G ','GIG','III'],glass,'sport_body')
shaped('box_body',['IIG','IIG','III'],glass,'box_body')
shaped('bike_body',['  G',' I ','I I'],glass,'bike_body')
shaped('cargo_body',['GGI','III','IBI'],dict(glass,B='minecraft:iron_block'),'cargo_body')
for i in range(6):
    pattern=['WBW',' E '] if i==4 else ['WBW','WEW','W W'] if i==5 else ['WBW',' E ','W W']
    shaped(CARS[i],pattern,{'W':'garasiku:wheel','B':'garasiku:'+FRAMES[i],'E':'garasiku:engine'},CARS[i])
    for n in range(16):
        recipe('dye/%s_%s'%(CARS[i],NAMES[n]),{'type':'minecraft:crafting_shapeless','category':'misc','group':CARS[i]+'_dye',
            'ingredients':['garasiku:'+CARS[i],'minecraft:%s_dye'%NAMES[n]],
            'result':{'id':'garasiku:'+CARS[i],'count':1,'components':{'minecraft:custom_model_data':{'floats':[n],'colors':[RGB[n]]}}}})

# ---------- nama ----------
LANG={'id_id':(['Pickup','Sedan','Mobil Balap','Truk Boks','Motor','Truk Bak'],'Rangka '),
      'en_us':(['Pickup','Sedan','Sports Car','Box Truck','Motorcycle','Cargo Truck'],'Frame: ')}
for lang,(names,prefix) in LANG.items():
    p=A+'lang/%s.json'%lang; d=json.loads(read(p))
    for i,n in enumerate(names):
        d['item.garasiku.'+CARS[i]]=n; d['item.garasiku.'+FRAMES[i]]=prefix+n
    d['entity.garasiku.pickup_truck']='Kendaraan' if lang=='id_id' else 'Vehicle'
    write(p,json.dumps(d,ensure_ascii=False,indent=1))

# ---------- item ----------
p=J+'registry/ModItems.java'
sub(p,'p -> new VehicleSpawnItem(p, true, 0), new Item.Properties().stacksTo(16));','p -> new VehicleSpawnItem(p, true, 0), new Item.Properties().stacksTo(16));\n'
    '    public static final Item SEDAN_BODY = frame("sedan_body", 1);\n    public static final Item SPORT_BODY = frame("sport_body", 2);\n'
    '    public static final Item BOX_BODY = frame("box_body", 3);\n    public static final Item BIKE_BODY = frame("bike_body", 4);\n'
    '    public static final Item CARGO_BODY = frame("cargo_body", 5);')
sub(p,'    public static final Item BOX_TRUCK = car("box_truck", 3);\n','    public static final Item BOX_TRUCK = car("box_truck", 3);\n'
    '    public static final Item MOTORCYCLE = car("motorcycle", 4);\n    public static final Item CARGO_TRUCK = car("cargo_truck", 5);\n\n'
    '    private static Item frame(String name, int variant) {\n        return register(name, p -> new VehicleSpawnItem(p, true, variant), new Item.Properties().stacksTo(16));\n    }\n')
sub(J+'registry/ModTabs.java','output.accept(ModItems.BOX_TRUCK);\n','output.accept(ModItems.BOX_TRUCK);\n'+''.join(
    '                    output.accept(ModItems.%s);\n'%n for n in ['MOTORCYCLE','CARGO_TRUCK','SEDAN_BODY','SPORT_BODY','BOX_BODY','BIKE_BODY','CARGO_BODY']))

p=J+'item/VehicleSpawnItem.java'
sub(p,'        truck.setVariant(variant);\n','        truck.setVariant(variant);\n        truck.readColor(context.getItemInHand());\n        truck.fillWheels();\n')

# ---------- entity ----------
p=J+'entity/PickupTruckEntity.java'
sub(p,'Mth.clamp(variant, 0, 3)','Mth.clamp(variant, 0, 5)')
s=read(p); a=s.index('    // 0 pickup, 1 sedan'); b=s.index('    private static final EntityDataAccessor<Integer> WHEELS')
new='''    // 0 pickup, 1 sedan, 2 balap, 3 truk boks, 4 motor, 5 truk bak
    private float maxSpeed() {
        return new float[] {0.7F, 0.85F, 1.1F, 0.55F, 0.9F, 0.5F}[getVariant()];
    }

    private int neededWheels() {
        return getVariant() == 4 ? 2 : getVariant() == 5 ? 6 : 4;
    }

    private static final EntityDataAccessor<Integer> COLOR =
            SynchedEntityData.defineId(PickupTruckEntity.class, EntityDataSerializers.INT);
    private static final int[] DEFAULT_COLOR = {14, 11, 4, 0, 15, 13};
    private static final int[] RGB = {@RGB@};

    public int getColor() {
        int color = entityData.get(COLOR);
        return color < 0 ? DEFAULT_COLOR[getVariant()] : color;
    }

    public void readColor(ItemStack stack) {
        CustomModelData data = stack.get(DataComponents.CUSTOM_MODEL_DATA);
        Float color = data == null ? null : data.getFloat(0);
        if (color != null) {
            entityData.set(COLOR, Mth.clamp(color.intValue(), 0, 15));
        }
    }

    public void fillWheels() {
        entityData.set(WHEELS, neededWheels());
    }

    private ItemStack painted(net.minecraft.world.item.Item item) {
        ItemStack stack = new ItemStack(item);
        int color = entityData.get(COLOR);
        if (color >= 0) {
            stack.set(DataComponents.CUSTOM_MODEL_DATA, new CustomModelData(
                    List.of((float) color), List.of(), List.of(), List.of(RGB[color])));
        }
        return stack;
    }

    private net.minecraft.world.item.Item vehicleItem() {
        return new net.minecraft.world.item.Item[] {ModItems.PICKUP_TRUCK, ModItems.SEDAN, ModItems.SPORT_CAR,
                ModItems.BOX_TRUCK, ModItems.MOTORCYCLE, ModItems.CARGO_TRUCK}[getVariant()];
    }

    private net.minecraft.world.item.Item frameItem() {
        return new net.minecraft.world.item.Item[] {ModItems.TRUCK_BODY, ModItems.SEDAN_BODY, ModItems.SPORT_BODY,
                ModItems.BOX_BODY, ModItems.BIKE_BODY, ModItems.CARGO_BODY}[getVariant()];
    }

    private void dropFrame() {
        spawnAtLocation((ServerLevel) level(), painted(frameItem()));
    }

    @Override
    public EntityDimensions getDimensions(Pose pose) {
        return getVariant() == 4 ? EntityDimensions.scalable(0.8F, 1.2F) : super.getDimensions(pose);
    }

    @Override
    public void onSyncedDataUpdated(EntityDataAccessor<?> key) {
        super.onSyncedDataUpdated(key);
        if (VARIANT.equals(key)) {
            refreshDimensions();
        }
    }

'''.replace('@RGB@',', '.join('0x%06X'%c for c in RGB))
write(p,s[:a]+new+s[b:])
sub(p,'getWheels() == 4 && getMotor() == 2','getWheels() == neededWheels() && getMotor() == 2')
sub(p,'getWheels() < 4','getWheels() < neededWheels()')
sub(p,'drop(vehicleItem(), 1);','spawnAtLocation((ServerLevel) level(), painted(vehicleItem()));')
sub(p,'            drop(ModItems.TRUCK_BODY, 1);\n            drop(ModItems.WHEEL, getWheels());','            dropFrame();\n            drop(ModItems.WHEEL, getWheels());')
sub(p,'                drop(ModItems.TRUCK_BODY, 1);\n                discard();','                dropFrame();\n                discard();')
sub(p,'return new ItemStack(vehicleItem());','return painted(vehicleItem());')
sub(p,'builder.define(CAP, false);','builder.define(CAP, false);\n        builder.define(COLOR, -1);')
sub(p,'setVariant(input.getIntOr("Variant", 0));','setVariant(input.getIntOr("Variant", 0));\n        entityData.set(COLOR, Mth.clamp(input.getIntOr("Color", -1), -1, 15));')
sub(p,'output.putInt("Variant", getVariant());','output.putInt("Variant", getVariant());\n        output.putInt("Color", entityData.get(COLOR));')
s=read(p); a=s.index('        // indeks 0 = supir'); b=s.index('    @Override\n    protected void positionRider')
write(p,s[:a]+'''        // indeks 0 = supir, indeks 1 = penumpang
        boolean driver = getPassengers().indexOf(passenger) <= 0;
        int v = getVariant();
        double x = v == 4 ? 0.0 : driver ? -0.45 : 0.45;
        double y = v == 2 ? 0.55 : v == 4 ? 0.85 : 0.75;
        double z = v == 4 ? (driver ? -0.15 : -0.7) : v == 3 || v == 5 ? 1.25 : 0.25;
        return new Vec3(x, y, z).yRot(-getYRot() * Mth.DEG_TO_RAD);
    }

'''+s[b:])
sub(p,'import net.minecraft.network.chat.Component;','import java.util.List;\nimport net.minecraft.core.component.DataComponents;\nimport net.minecraft.network.chat.Component;\nimport net.minecraft.world.item.component.CustomModelData;')

# ---------- render ----------
sub(J+'client/PickupTruckRenderState.java','public int variant;','public int variant;\n    public int color;')
p=J+'client/PickupTruckRenderer.java'
sub(p,'state.variant = entity.getVariant();','state.variant = entity.getVariant();\n        state.color = entity.getColor();')
sub(p,'state.variant == 0 ? TEXTURE : Garasiku.id("textures/entity/car_" + state.variant + ".png")),','Garasiku.id("textures/entity/paint_" + state.color + ".png")),')
s=read(p); write(p,re.sub(r'\n    private static final Identifier TEXTURE = [^\n]*','',s))
sub(J+'client/FuelHoseRenderer.java','if (end instanceof PickupTruckEntity) {','if (end instanceof PickupTruckEntity vehicle) {')
sub(J+'client/FuelHoseRenderer.java','offset = new Vec3(side * 0.95, 1.1, -0.8);','offset = vehicle.getVariant() == 4 ? new Vec3(side * 0.3, 1.2, 0.3) : new Vec3(side * 0.95, 1.1, -0.8);')
print('patch 4 selesai')
PYEOF
# SELESAI-PENUH
