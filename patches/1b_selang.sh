#!/usr/bin/env bash
set -euo pipefail
J=src/main/java/id/garasiku

cat > $J/client/FuelHoseRenderState.java << 'EOF'
package id.garasiku.client;

import net.minecraft.client.renderer.entity.state.EntityRenderState;
import net.minecraft.world.phys.Vec3;

public class FuelHoseRenderState extends EntityRenderState {
    public Vec3 end;
    public boolean flowing;
}
EOF

cat > $J/client/FuelHoseRenderer.java << 'EOF'
package id.garasiku.client;

import com.mojang.blaze3d.vertex.PoseStack;
import com.mojang.math.Axis;
import id.garasiku.Garasiku;
import id.garasiku.entity.FuelHoseEntity;
import id.garasiku.entity.PickupTruckEntity;
import net.minecraft.client.model.EntityModel;
import net.minecraft.client.model.geom.ModelLayerLocation;
import net.minecraft.client.model.geom.ModelPart;
import net.minecraft.client.model.geom.PartPose;
import net.minecraft.client.model.geom.builders.CubeListBuilder;
import net.minecraft.client.model.geom.builders.LayerDefinition;
import net.minecraft.client.model.geom.builders.MeshDefinition;
import net.minecraft.client.renderer.SubmitNodeCollector;
import net.minecraft.client.renderer.entity.EntityRenderer;
import net.minecraft.client.renderer.entity.EntityRendererProvider;
import net.minecraft.client.renderer.rendertype.RenderTypes;
import net.minecraft.client.renderer.state.CameraRenderState;
import net.minecraft.client.renderer.texture.OverlayTexture;
import net.minecraft.resources.Identifier;
import net.minecraft.util.Mth;
import net.minecraft.world.entity.Entity;
import net.minecraft.world.phys.AABB;
import net.minecraft.world.phys.Vec3;

public class FuelHoseRenderer extends EntityRenderer<FuelHoseEntity, FuelHoseRenderState> {
    public static final ModelLayerLocation LAYER = new ModelLayerLocation(Garasiku.id("fuel_hose"), "main");
    private static final Identifier TEXTURE = Garasiku.id("textures/entity/fuel_hose.png");

    private static class Segment extends EntityModel<FuelHoseRenderState> {
        Segment(ModelPart root) {
            super(root);
        }
    }

    private final Segment segment;

    public FuelHoseRenderer(EntityRendererProvider.Context context) {
        super(context);
        this.segment = new Segment(context.bakeLayer(LAYER));
    }

    public static LayerDefinition createLayer() {
        MeshDefinition mesh = new MeshDefinition();
        mesh.getRoot().addOrReplaceChild("tube",
                CubeListBuilder.create().texOffs(0, 0).addBox(-1, -1, 0, 2, 2, 16), PartPose.ZERO);
        return LayerDefinition.create(mesh, 64, 32);
    }

    @Override
    public FuelHoseRenderState createRenderState() {
        return new FuelHoseRenderState();
    }

    @Override
    public void extractRenderState(FuelHoseEntity hose, FuelHoseRenderState state, float partialTick) {
        super.extractRenderState(hose, state, partialTick);
        state.flowing = hose.isFlowing();
        state.end = null;
        int id = hose.getTargetId() >= 0 ? hose.getTargetId() : hose.getHolderId();
        Entity end = hose.level().getEntity(id);
        if (end == null) {
            return;
        }
        float yaw = end.getYRot(partialTick) * Mth.DEG_TO_RAD;
        Vec3 base = end.getPosition(partialTick);
        Vec3 offset;
        if (end instanceof PickupTruckEntity) {
            // lubang bensin di sisi mobil yang paling dekat pompa
            double side = hose.position().subtract(base).yRot(yaw).x > 0 ? 1.0 : -1.0;
            offset = new Vec3(side * 0.95, 1.1, -0.8);
        } else {
            offset = new Vec3(-0.35, 0.9, 0.35);
        }
        state.end = base.add(offset.yRot(-yaw)).subtract(hose.getPosition(partialTick));
    }

    @Override
    public void submit(FuelHoseRenderState state, PoseStack pose, SubmitNodeCollector collector,
                       CameraRenderState camera) {
        if (state.end != null) {
            int count = 24;
            for (int i = 0; i < count; i++) {
                Vec3 a = point(state.end, i / (double) count);
                Vec3 d = point(state.end, (i + 1) / (double) count).subtract(a);
                // gelembung yang berjalan saat bensin mengalir
                boolean bulge = state.flowing && Math.floorMod(i - (int) (state.ageInTicks / 2.0F), 6) == 0;
                float thick = bulge ? 1.8F : 1.0F;
                piece(state, pose, collector, a, d, thick, (float) d.length() * 1.1F);
                if (i == count - 1) {
                    piece(state, pose, collector, a, d, 2.3F, 0.25F);
                }
            }
        }
        super.submit(state, pose, collector, camera);
    }

    private static Vec3 point(Vec3 end, double t) {
        return end.scale(t).add(0.0, -0.6 * 4.0 * t * (1.0 - t), 0.0);
    }

    private void piece(FuelHoseRenderState state, PoseStack pose, SubmitNodeCollector collector,
                       Vec3 from, Vec3 direction, float thick, float length) {
        pose.pushPose();
        pose.translate(from.x, from.y, from.z);
        pose.mulPose(Axis.YP.rotation((float) Math.atan2(direction.x, direction.z)));
        pose.mulPose(Axis.XP.rotation((float) -Math.atan2(direction.y,
                Math.sqrt(direction.x * direction.x + direction.z * direction.z))));
        pose.scale(thick, thick, length);
        collector.submitModel(segment, state, pose, RenderTypes.entityCutoutNoCull(TEXTURE),
                state.lightCoords, OverlayTexture.NO_OVERLAY, 0, null);
        pose.popPose();
    }

    @Override
    protected AABB getBoundingBoxForCulling(FuelHoseEntity entity) {
        return super.getBoundingBoxForCulling(entity).inflate(9.0);
    }
}
EOF

cat > $J/client/GarasikuClient.java << 'EOF'
package id.garasiku.client;

import id.garasiku.Garasiku;
import id.garasiku.registry.ModEntities;
import net.fabricmc.api.ClientModInitializer;
import net.fabricmc.fabric.api.client.rendering.v1.EntityModelLayerRegistry;
import net.fabricmc.fabric.api.client.rendering.v1.EntityRendererRegistry;
import net.fabricmc.fabric.api.client.rendering.v1.hud.HudElementRegistry;
import net.minecraft.client.model.geom.ModelLayerLocation;

public class GarasikuClient implements ClientModInitializer {
    public static final ModelLayerLocation PICKUP_LAYER =
            new ModelLayerLocation(Garasiku.id("pickup_truck"), "main");

    @Override
    public void onInitializeClient() {
        EntityModelLayerRegistry.registerModelLayer(PICKUP_LAYER, PickupTruckModel::createBodyLayer);
        EntityModelLayerRegistry.registerModelLayer(FuelHoseRenderer.LAYER, FuelHoseRenderer::createLayer);
        EntityRendererRegistry.register(ModEntities.PICKUP_TRUCK, PickupTruckRenderer::new);
        EntityRendererRegistry.register(ModEntities.FUEL_HOSE, FuelHoseRenderer::new);
        VehicleKeys.init();
        HudElementRegistry.addLast(Garasiku.id("truck_hud"), TruckHud::render);
    }
}
EOF

python3 - << 'EOF'
import json, copy, struct, zlib
A = "src/main/resources/assets/garasiku"
def save(p, d):
    with open(p, "w") as f:
        json.dump(d, f)
raw = b"".join(b"\0" + bytes((30, 30, 34, 255)) * 64 for _ in range(32))
def chunk(t, d):
    return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
with open(A + "/textures/entity/fuel_hose.png", "wb") as f:
    f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 64, 32, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))

def box(uv, a, b):
    face = {"uv": uv, "texture": "#p"}
    return {"from": a, "to": b, "faces": {d: face for d in ("north", "south", "east", "west", "up", "down")}}
red, dark, yellow = [1, 1, 3, 3], [13, 1, 15, 3], [9, 5, 11, 7]
base = json.load(open(A + "/models/block/fuel_pump.json"))
variants = {}
for n in range(9):
    m = copy.deepcopy(base)
    m["elements"].append(box(dark, [5.5, 2.5, 3.6], [10.5, 13.5, 4]))
    for i in range(n):
        m["elements"].append(box(yellow if n > 2 else red, [6, 3 + i * 1.3, 3.3], [10, 4 + i * 1.3, 3.6]))
    save(f"{A}/models/block/fuel_pump_{n}.json", m)
    for d, y in (("north", 0), ("east", 90), ("south", 180), ("west", 270)):
        variants[f"facing={d},fuel={n}"] = {"model": f"garasiku:block/fuel_pump_{n}", "y": y}
save(A + "/blockstates/fuel_pump.json", {"variants": variants})
save(A + "/items/fuel_pump.json", {"model": {"type": "minecraft:model", "model": "garasiku:block/fuel_pump_8"}})
for i, lang in enumerate(("en_us", "id_id")):
    p = f"{A}/lang/{lang}.json"
    d = json.load(open(p))
    d["message.garasiku.hose_taken"] = ("Hose taken, click a car.", "Selang diambil, klik mobil.")[i]
    d["message.garasiku.hose_back"] = ("Hose put back.", "Selang dikembalikan.")[i]
    d["message.garasiku.stock"] = ("Pump tank: %s/8", "Isi pompa: %s/8")[i]
    save(p, d)
EOF
echo "Selang terpasang."
# SELESAI-PENUH
