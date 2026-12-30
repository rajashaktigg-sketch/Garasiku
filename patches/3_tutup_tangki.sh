#!/usr/bin/env bash
set -euo pipefail
sed -i 's/^mod_version=.*/mod_version=1.3.1/' gradle.properties

python3 - << 'EOF'
import json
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
def before(anchor, extra):
    return (anchor, extra + anchor)

patch("entity/PickupTruckEntity.java", [
    after("    private int hornCooldown;\n", """
    private static final EntityDataAccessor<Boolean> CAP =
            SynchedEntityData.defineId(PickupTruckEntity.class, EntityDataSerializers.BOOLEAN);
    private float cap;
    private float capOld;

    public boolean isCapOpen() {
        return entityData.get(CAP);
    }

    public float getCap(float partialTick) {
        return Mth.lerp(partialTick, capOld, cap);
    }
"""),
    after("        builder.define(VARIANT, 0);\n", "        builder.define(CAP, false);\n"),
    after("            steerVisual = Mth.lerp(0.5F, steerVisual, entityData.get(STEER));\n",
          "            capOld = cap;\n            cap = Mth.approach(cap, isCapOpen() ? 1.0F : 0.0F, 0.12F);\n"),
    before("        if (FuelHoseEntity.tryAttach(this, player)) {\n",
           """        // jongkok + tangan kosong = buka/tutup tangki
        if (stack.isEmpty() && player.isSecondaryUseActive()) {
            if (!client) {
                entityData.set(CAP, !isCapOpen());
                playSound(SoundEvents.LEVER_CLICK, 0.8F, isCapOpen() ? 1.4F : 0.8F);
                message(player, isCapOpen() ? "cap_open" : "cap_close");
            }
            return InteractionResult.SUCCESS;
        }
"""),
    ("            if (!client) {\n                if (getFuel() >= MAX_FUEL - 0.5F) {",
     """            if (!client) {
                if (!isCapOpen()) {
                    message(player, "need_cap");
                } else if (getFuel() >= MAX_FUEL - 0.5F) {"""),
])
patch("entity/FuelHoseEntity.java", [
    after("            if (hose.getHolderId() == player.getId()) {\n",
          """                if (!truck.isCapOpen()) {
                    if (!level.isClientSide()) {
                        say(player, "need_cap");
                    }
                    return true;
                }
"""),
    ("boolean flow = truck.getFuel()", "boolean flow = truck.isCapOpen() && truck.getFuel()"),
])
patch("client/FuelHoseRenderer.java", [
    ("double side = hose.position().subtract(base).yRot(yaw).x > 0 ? 1.0 : -1.0;", "double side = 1.0;"),
])
patch("client/PickupTruckRenderState.java", [after("    public int variant;\n", "    public float cap;\n")])
patch("client/PickupTruckRenderer.java", [
    after("        state.variant = entity.getVariant();\n", "        state.cap = entity.getCap(partialTick);\n")])
patch("client/PickupTruckModel.java", [
    after("    private final ModelPart cargo;\n", "    private final ModelPart capDoor;\n"),
    after('        this.cargo = root.getChild("cargo");\n', '        this.capDoor = root.getChild("cap_door");\n'),
    before("        // sasis dan detail hitam\n",
           """        root.addOrReplaceChild("cap_hole", CubeListBuilder.create().texOffs(0, 96)
                .addBox(-15.2F, -20, -15, 0.2F, 5, 5), PartPose.ZERO);
        root.addOrReplaceChild("cap_door", CubeListBuilder.create().texOffs(0, 176)
                .addBox(-0.5F, -2.5F, -5, 0.5F, 5, 5), PartPose.offset(-15.3F, -17.5F, -10));

"""),
    after("        cargo.visible = state.variant == 3;\n", "        capDoor.yRot = state.cap * 1.9F;\n"),
])

A = "src/main/resources/assets/garasiku/lang/"
for i, lang in enumerate(("en_us", "id_id")):
    d = json.load(open(A + lang + ".json"))
    d["message.garasiku.cap_open"] = ("Fuel cap open", "Tutup tangki dibuka")[i]
    d["message.garasiku.cap_close"] = ("Fuel cap closed", "Tutup tangki ditutup")[i]
    d["message.garasiku.need_cap"] = ("Open the fuel cap: sneak + empty hand",
                                      "Buka tutup tangki dulu: jongkok + tangan kosong")[i]
    json.dump(d, open(A + lang + ".json", "w"))
EOF
echo "Tutup tangki terpasang."
# SELESAI-PENUH
