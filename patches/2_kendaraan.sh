#!/usr/bin/env bash
set -euo pipefail
J=src/main/java/id/garasiku

python3 - << 'EOF'
J = "src/main/java/id/garasiku/"
def patch(f, pairs):
    s = open(J + f).read()
    for old, new in pairs:
        if s.count(old) != 1:
            raise SystemExit("GAGAL " + f + ": " + old.strip())
        s = s.replace(old, new)
    open(J + f, "w").write(s)
def after(anchor, extra):
    return (anchor, anchor + extra)

E = "entity/PickupTruckEntity.java"
patch(E, [
    after("    private int hornCooldown;\n", """
    private static final EntityDataAccessor<Integer> VARIANT =
            SynchedEntityData.defineId(PickupTruckEntity.class, EntityDataSerializers.INT);

    public int getVariant() {
        return entityData.get(VARIANT);
    }

    public void setVariant(int variant) {
        entityData.set(VARIANT, Mth.clamp(variant, 0, 3));
    }

    // 0 pickup, 1 sedan, 2 balap, 3 truk boks
    private float maxSpeed() {
        return new float[] {0.7F, 0.85F, 1.1F, 0.55F}[getVariant()];
    }

    private net.minecraft.world.item.Item vehicleItem() {
        return new net.minecraft.world.item.Item[] {
                ModItems.PICKUP_TRUCK, ModItems.SEDAN, ModItems.SPORT_CAR, ModItems.BOX_TRUCK}[getVariant()];
    }
"""),
    after("        builder.define(LIFTED, false);\n", "        builder.define(VARIANT, 0);\n"),
    ("            drop(ModItems.PICKUP_TRUCK, 1);\n", "            drop(vehicleItem(), 1);\n"),
    ("        return new ItemStack(ModItems.PICKUP_TRUCK);\n", "        return new ItemStack(vehicleItem());\n"),
    after('        entityData.set(LIFTED, input.getBooleanOr("Lifted", false));\n',
          '        setVariant(input.getIntOr("Variant", 0));\n'),
    after('        output.putBoolean("Lifted", isLifted());\n', '        output.putInt("Variant", getVariant());\n'),
])
s = open(J + E).read()
s = s.replace("/ MAX_FORWARD", "/ maxSpeed()").replace("Math.min(MAX_FORWARD,", "Math.min(maxSpeed(),")
open(J + E, "w").write(s)

patch("client/PickupTruckRenderState.java", [after("    public int motor;\n", "    public int variant;\n")])
R = "client/PickupTruckRenderer.java"
patch(R, [
    after("        state.motor = entity.getMotor();\n", "        state.variant = entity.getVariant();\n"),
    ("RenderTypes.entityCutoutNoCull(TEXTURE)", "RenderTypes.entityCutoutNoCull(\n                state.variant == 0 ? TEXTURE : Garasiku.id(\"textures/entity/car_\" + state.variant + \".png\"))"),
])
M = "client/PickupTruckModel.java"
patch(M, [
    after("    private final ModelPart jacks;\n", """    private final ModelPart sedan;
    private final ModelPart sport;
    private final ModelPart cargo;
"""),
    after('        this.jacks = root.getChild("jacks");\n', """        this.sedan = root.getChild("sedan");
        this.sport = root.getChild("sport");
        this.cargo = root.getChild("cargo");
"""),
    ("        // sasis dan detail hitam\n", """        root.addOrReplaceChild("sedan", CubeListBuilder.create().texOffs(0, 0)
                .addBox(-15, -24, -32, 30, 2, 20)
                .addBox(-13, -36, -12, 26, 12, 1), PartPose.ZERO);
        root.addOrReplaceChild("sport", CubeListBuilder.create().texOffs(0, 0)
                .addBox(-16, -30, -33, 32, 2, 6)
                .addBox(-5, -25, 18, 10, 3, 8)
                .texOffs(0, 96)
                .addBox(-12, -28, -31, 2, 6, 2)
                .addBox(10, -28, -31, 2, 6, 2), PartPose.ZERO);
        root.addOrReplaceChild("cargo", CubeListBuilder.create().texOffs(0, 0)
                .addBox(-16, -44, -33, 32, 22, 21), PartPose.ZERO);

        // sasis dan detail hitam
"""),
    after("        jacks.visible = state.lifted;\n", """        sedan.visible = state.variant == 1;
        sport.visible = state.variant == 2;
        cargo.visible = state.variant == 3;
"""),
])
P = "item/VehicleSpawnItem.java"
patch(P, [
    ("    private final boolean frame;\n", "    private final boolean frame;\n    private final int variant;\n"),
    ("    public VehicleSpawnItem(Properties properties, boolean frame) {", "    public VehicleSpawnItem(Properties properties, boolean frame, int variant) {"),
    after("        this.frame = frame;\n", "        this.variant = variant;\n"),
    after("        truck.snapTo(hit.x, hit.y + 0.05, hit.z, yaw, 0.0F);\n", "        truck.setVariant(variant);\n"),
])
patch("registry/ModItems.java", [
    ("new VehicleSpawnItem(p, false)", "new VehicleSpawnItem(p, false, 0)"),
    ("new VehicleSpawnItem(p, true)", "new VehicleSpawnItem(p, true, 0)"),
    ("    private static Item block(String name, Block block, int stack) {\n", """    public static final Item SEDAN = car("sedan", 1);
    public static final Item SPORT_CAR = car("sport_car", 2);
    public static final Item BOX_TRUCK = car("box_truck", 3);

    private static Item car(String name, int variant) {
        return register(name, p -> new VehicleSpawnItem(p, false, variant), new Item.Properties().stacksTo(1));
    }

    private static Item block(String name, Block block, int stack) {
"""),
])
patch("registry/ModTabs.java", [after("output.accept(ModItems.GAS_STATION);\n", """                    output.accept(ModItems.SEDAN);
                    output.accept(ModItems.SPORT_CAR);
                    output.accept(ModItems.BOX_TRUCK);
""")])
EOF

python3 - << 'EOF'
import json, copy, random, struct, zlib
A = "src/main/resources/assets/garasiku"
D = "src/main/resources/data/garasiku"
def save(p, d):
    with open(p, "w") as f:
        json.dump(d, f)
def chunk(t, d):
    return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
def png(path, size, color_at):
    raw = b"".join(b"\0" + b"".join(bytes(color_at(x, y)) for x in range(size)) for y in range(size))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))

regions = [(0, 96, 256, 176, (38, 38, 42)), (0, 176, 128, 208, (178, 184, 192)),
           (128, 176, 192, 208, (24, 24, 26)), (192, 176, 224, 192, (205, 208, 214)),
           (224, 176, 256, 192, (235, 232, 200)), (224, 192, 256, 208, (120, 14, 14)),
           (0, 208, 128, 256, (150, 112, 76))]
for n, paint in ((1, (35, 80, 190)), (2, (235, 185, 30)), (3, (225, 228, 232))):
    def color_at(x, y):
        c = paint if y < 96 else None
        for x1, y1, x2, y2, col in regions:
            if x1 <= x < x2 and y1 <= y < y2:
                c = col
        if c is None:
            return (0, 0, 0, 0)
        k = random.randint(-5, 5)
        return tuple(max(0, min(255, v + k)) for v in c) + (255,)
    png(f"{A}/textures/entity/car_{n}.png", 256, color_at)

palette = [(190, 30, 34), (125, 18, 22), (26, 26, 29), (65, 68, 76), (150, 156, 166), (210, 214, 222),
           (240, 190, 40), (140, 200, 232), (255, 248, 200), (150, 112, 76), (240, 240, 240), (35, 80, 190)]
def pal(x, y):
    i = y // 4 * 4 + x // 4
    return (palette[i] if i < len(palette) else (0, 0, 0)) + (255,)
png(A + "/textures/block/parts.png", 16, pal)

def uv(i):
    u, v = i % 4 * 4, i // 4 * 4
    return [u + 1, v + 1, u + 3, v + 3]
pickup = json.load(open(A + "/models/item/pickup_truck.json"))
S = 0.34
def cube(color, x, y, z, dx, dy, dz):
    face = {"uv": uv(color), "texture": "#p"}
    return {"from": [8 + x * S, 3 - (y + dy) * S, 8 + z * S], "to": [8 + (x + dx) * S, 3 - y * S, 8 + (z + dz) * S],
            "faces": {d: face for d in ("north", "south", "east", "west", "up", "down")}}
cars = {"sedan": (11, [cube(11, -15, -24, -32, 30, 2, 20)]),
        "sport_car": (6, [cube(6, -16, -30, -33, 32, 2, 6), cube(2, -12, -28, -31, 2, 6, 2), cube(2, 10, -28, -31, 2, 6, 2)]),
        "box_truck": (10, [cube(10, -16, -44, -33, 32, 22, 21)])}
for name, (color, extra) in cars.items():
    m = copy.deepcopy(pickup)
    for e in m["elements"]:
        for face in e["faces"].values():
            if face["uv"] in (uv(0), uv(1)):
                face["uv"] = uv(color)
    m["elements"] += extra
    save(f"{A}/models/item/{name}.json", m)
    save(f"{A}/items/{name}.json", {"model": {"type": "minecraft:model", "model": f"garasiku:item/{name}"}})
for name, dye in (("sedan", "blue_dye"), ("sport_car", "yellow_dye"), ("box_truck", "white_dye")):
    save(f"{D}/recipe/{name}.json", {"type": "minecraft:crafting_shapeless", "category": "misc",
         "ingredients": ["garasiku:pickup_truck", "minecraft:" + dye],
         "result": {"id": "garasiku:" + name, "count": 1}})
names = {"sedan": ("Blue Sedan", "Sedan Biru"), "sport_car": ("Sports Car", "Mobil Balap"),
         "box_truck": ("Box Truck", "Truk Boks")}
for i, lang in enumerate(("en_us", "id_id")):
    p = f"{A}/lang/{lang}.json"
    d = json.load(open(p))
    d.update({"item.garasiku." + k: v[i] for k, v in names.items()})
    save(p, d)
EOF
echo "Kendaraan terpasang."
# SELESAI-PENUH
