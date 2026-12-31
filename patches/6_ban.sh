#!/usr/bin/env bash
# Patch 6: jenis ban berbeda untuk tiap kendaraan
set -e
python3 - <<'PYEOF'
import json, os
J='src/main/java/id/garasiku/'; A='src/main/resources/assets/garasiku/'; D='src/main/resources/data/garasiku/'
def read(p): return open(p,encoding='utf-8').read()
def write(p,s):
    os.makedirs(os.path.dirname(p),exist_ok=True); open(p,'w',encoding='utf-8').write(s)
def sub(p,old,new):
    s=read(p); assert s.count(old)==1,(p,old,s.count(old)); write(p,s.replace(old,new))

# jenis: 0 mobil, 1 offroad, 2 balap, 3 truk, 4 motor, 5 skuter  -> (jari-jari, setengah lebar, jari-jari velg)
T=[(5,3,3),(6,3.5,2.5),(5,4,4),(6.5,3,3),(6,1.25,4),(3.5,1.5,2)]
ITEMS=['wheel','wheel_offroad','wheel_sport','wheel_truck','wheel_bike','wheel_scooter']
CONST=[i.upper() for i in ITEMS]
# kendaraan 0..8
KIND=[1,0,2,3,4,3,3,0,5]

# ---------- model di dunia ----------
p=J+'client/PickupTruckModel.java'
sub(p,'    private final ModelPart[] wheels = new ModelPart[6];\n    private final ModelPart[] bikeWheels = new ModelPart[2];\n',
      '    private final ModelPart[][] tires = new ModelPart[6][6];\n')
s=read(p)
a=s.index('        for (int i = 0; i < 6; i++) {\n            wheels[i] ='); b=s.index('        motorBlock = root.getChild')
s=s[:a]+'''        for (int k = 0; k < 6; k++) {
            for (int i = 0; i < (k < 4 ? 6 : 2); i++) {
                tires[k][i] = root.getChild("tire_" + k + "_" + i);
            }
        }
'''+s[b:]
def f(v): return '%sF'%float(v)
def box(u,v,*b): return '\n                .texOffs(%d, %d).addBox(%s)'%(u,v,', '.join(map(f,b)))
mesh=''
for k,(r,h,rim) in enumerate(T):
    bike=k>=4
    for i in range(2 if bike else 6):
        side=1 if i%2==0 else -1
        x=0 if bike else side*14
        z=(18 if i==0 else -18) if bike else 0
        if k==5: z=17 if i==0 else -15
        out=h if (bike and i==0) or (not bike and side>0) else -h-1
        tyre=box(128,176,-h,-r,-r,h*2,r*2,r*2)
        hub=box(192,176,out,-rim,-1,1,rim*2,2)+box(192,176,out,-1,-rim,1,2,rim*2)
        if k==1:  # tapak kasar
            for y,zz in ((-r-1,-1.5),(r,-1.5)): tyre+=box(0,96,-h,y,zz,h*2,1,3)
            for y,zz in ((-1.5,-r-1),(-1.5,r)): tyre+=box(0,96,-h,y,zz,h*2,3,1)
        if k==2: hub+=box(0,176,out,-2,-2,1,4,4)
        if k==3: hub+=box(0,96,out-0.3 if out>0 else out+0.3,-1.5,-1.5,1,3,3)
        name='tire_%d_%d'%(k,i)
        mesh+='''        PartDefinition %s = root.addOrReplaceChild("%s", CubeListBuilder.create()%s,
                PartPose.offset(%s, %s, %s));
        %s.addOrReplaceChild("round", CubeListBuilder.create()%s,
                PartPose.rotation((float) (Math.PI / 4), 0, 0));
        %s.addOrReplaceChild("hub", CubeListBuilder.create()%s,
                PartPose.ZERO);
'''%(name,name,tyre,f(x),f(-r-1),f(z),name,box(128,176,-h+0.1,-r,-r,h*2-0.2,r*2,r*2),name,hub)
a=s.index('        // urutan: depan kanan'); b=s.index('        return LayerDefinition.create(mesh, 256, 256);')
s=s[:a]+'        tires(root);\n\n'+s[b:]
a=s.index('    private static void wheel(PartDefinition root'); b=s.index('    @Override\n    public void setupAnim')
s=s[:a]+'    private static void tires(PartDefinition root) {\n'+mesh+'    }\n\n'+s[b:]
a=s.index('        for (int i = 0; i < 6; i++) {\n            wheels[i].visible'); b=s.index('        motorBlock.visible =')
s=s[:a]+'''        int kind = new int[] {%s}[v];
        for (int k = 0; k < 6; k++) {
            for (int i = 0; i < (k < 4 ? 6 : 2); i++) {
                ModelPart tire = tires[k][i];
                tire.visible = k == kind && i < state.wheels && (bike || i / 2 < axles.length);
                if (!bike && i / 2 < axles.length) {
                    tire.z = axles[i / 2];
                }
                tire.xRot = spin;
                tire.yRot = i < (bike ? 1 : 2) ? turn : 0.0F;
            }
        }
'''%', '.join(map(str,KIND))+s[b:]
write(p,s)

# ---------- item ----------
p=J+'registry/ModItems.java'
sub(p,'    private static Item frame(',''.join('    public static final Item %s = register("%s", Item::new, new Item.Properties().stacksTo(16));\n'%(CONST[k],ITEMS[k]) for k in range(1,6))+'\n    private static Item frame(')
sub(J+'registry/ModTabs.java','output.accept(ModItems.WHEEL);\n',''.join('output.accept(ModItems.%s);\n                    '%c for c in CONST).rstrip()+'\n')

# ---------- bengkel ----------
p=J+'entity/PickupTruckEntity.java'
sub(p,'boolean wheel = stack.is(ModItems.WHEEL);','boolean wheel = '+' || '.join('stack.is(ModItems.%s)'%c for c in CONST)+';')
sub(p,'            } else if (getWheels() < neededWheels()) {','''            } else if (!stack.is(wheelItem())) {
                player.displayClientMessage(Component.translatable("message.garasiku.wrong_wheel",
                        new ItemStack(wheelItem()).getHoverName()), true);
            } else if (getWheels() < neededWheels()) {''')
sub(p,'drop(ModItems.WHEEL, getWheels());','drop(wheelItem(), getWheels());')
sub(p,'drop(ModItems.WHEEL, 1);','drop(wheelItem(), 1);')
sub(p,'    private void dropFrame() {','''    private net.minecraft.world.item.Item wheelItem() {
        return new net.minecraft.world.item.Item[] {%s}[getVariant()];
    }

    private void dropFrame() {'''%', '.join('ModItems.'+CONST[k] for k in KIND))

# ---------- resep ----------
cars=['pickup_truck','sedan','sport_car','box_truck','motorcycle','cargo_truck','bus','angkot','scooter']
for v,c in enumerate(cars):
    p=D+'recipe/%s.json'%c; d=json.loads(read(p)); d['key']['W']='garasiku:'+ITEMS[KIND[v]]; write(p,json.dumps(d))
for k,mat in ((1,'iron_nugget'),(2,'gold_nugget'),(3,'iron_ingot'),(4,'stick'),(5,'copper_ingot')):
    write(D+'recipe/%s.json'%ITEMS[k],json.dumps({'type':'minecraft:crafting_shapeless','category':'misc',
        'ingredients':['garasiku:wheel','minecraft:'+mat],'result':{'id':'garasiku:'+ITEMS[k],'count':1}}))

# ---------- ikon ----------
def el(lo,hi,cell,rot=0):
    u,v=cell%4*4+1,cell//4*4+1
    e={'from':lo,'to':hi,'faces':{d:{'uv':[u,v,u+2,v+2],'texture':'#p'} for d in ('north','south','east','west','up','down')}}
    if rot: e['rotation']={'origin':[8,8,8],'axis':'x','angle':rot}
    return e
DISPLAY=json.loads(read(A+'models/item/pickup_truck.json'))['display']
for k,(r,h,rim) in enumerate(T):
    R,H,M=r*1.1,h*1.3,rim*1.1
    els=[el([8-H,8-R,8-R*0.7],[8+H,8+R,8+R*0.7],2),el([8-H+0.05,8-R*0.7,8-R],[8+H-0.05,8+R*0.7,8+R],2),
         el([8-H+0.1,8-R*0.92,8-R*0.92],[8+H-0.1,8+R*0.92,8+R*0.92],2,45 if R*1.3<12 else 0),
         el([8-H-0.3,8-M,8-1],[8+H+0.3,8+M,8+1],3),el([8-H-0.3,8-1,8-M],[8+H+0.3,8+1,8+M],3)]
    write(A+'models/item/%s.json'%ITEMS[k],json.dumps({'parent':'minecraft:block/block','textures':{'p':'garasiku:block/veh','particle':'garasiku:block/veh'},'elements':els,'display':DISPLAY}))
    write(A+'items/%s.json'%ITEMS[k],json.dumps({'model':{'type':'minecraft:model','model':'garasiku:item/'+ITEMS[k]}}))

# ---------- nama ----------
for lang,names,msg in (('id_id',['Ban Mobil','Ban Offroad','Ban Balap','Ban Truk/Bus','Ban Motor','Ban Skuter'],'Ban tidak cocok, pakai %s'),
        ('en_us',['Car Wheel','Off-road Wheel','Racing Wheel','Truck/Bus Wheel','Motorcycle Wheel','Scooter Wheel'],'Wrong wheel, use %s')):
    p=A+'lang/%s.json'%lang; d=json.loads(read(p))
    for i,n in zip(ITEMS,names): d['item.garasiku.'+i]=n
    d['message.garasiku.wrong_wheel']=msg
    write(p,json.dumps(d,ensure_ascii=False,indent=1))
print('patch 6 selesai')
PYEOF
# SELESAI-PENUH
