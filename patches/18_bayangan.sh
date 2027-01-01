#!/usr/bin/env bash
# Patch 18: hologram berupa bayangan part tembus pandang (3.1.0) - butuh patch 17
set -e
python3 - <<'PYEOF'
import re, struct, zlib

J = 'src/main/java/id/garasiku/client/'
T = 'src/main/resources/assets/garasiku/textures/entity/'

def read(p):
    return open(p, encoding='utf-8').read()

def write(p, s):
    open(p, 'w', encoding='utf-8').write(s)

def rep(s, old, new):
    assert s.count(old) == 1, 'patch 18: tidak cocok: ' + old[:70]
    return s.replace(old, new)

def png(path, rgba):
    def chunk(tag, data):
        return struct.pack('>I', len(data)) + tag + data + struct.pack('>I', zlib.crc32(tag + data) & 0xffffffff)
    raw = (b'\x00' + bytes(rgba) * 256) * 256
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', 256, 256, 8, 6, 0, 0, 0))
                           + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))

png(T + 'ghost_target.png', (60, 255, 90, 165))
png(T + 'ghost_other.png', (60, 210, 255, 85))

p = J + 'PickupTruckRenderState.java'
s = read(p)
s = rep(s, 'public float cap;\n', '''public float cap;
    public boolean ghost;
    public int ghostWheelFrom;
    public boolean ghostEngine;
    public PickupTruckRenderState ghostTarget;
    public PickupTruckRenderState ghostOther;
''')
write(p, s)

p = J + 'PickupTruckModel.java'
s = read(p)
s = rep(s, '        capDoor.yRot = state.cap * 1.9F;\n', '''        capDoor.yRot = state.cap * 1.9F;
        if (state.ghost) {
            showOnlyGhost(state, v, bike);
        }
''')
s = s.rstrip()
assert s.endswith('}')
s = s[:-1] + '''
    /** model bayangan: sembunyikan semua selain part yang belum dipasang */
    private void showOnlyGhost(PickupTruckRenderState state, int v, boolean bike) {
        for (int i = 0; i < 24; i++) {
            bodies[i].visible = false;
            hoods[i].visible = false;
            steers[i].visible = false;
            if (reds[i] != null) {
                reds[i].visible = false;
            }
            if (blues[i] != null) {
                blues[i].visible = false;
            }
        }
        for (int k = 0; k < 8; k++) {
            for (int i = 0; i < (k == 4 || k == 5 ? 2 : 6); i++) {
                if (i < state.ghostWheelFrom) {
                    tires[k][i].visible = false;
                }
            }
        }
        for (int b = 0; b < 2; b++) {
            custom[b].visible = false;
            customEngine[b].visible = v == 21 + b && state.ghostEngine;
            for (int i = 0; i < 2; i++) {
                if (i < state.ghostWheelFrom) {
                    bikeTires[b][i].visible = false;
                }
            }
        }
        motorBlock.visible = !bike && state.ghostEngine;
        bikeMotor.visible = bike && v != 21 && v != 22 && state.ghostEngine;
        phone.visible = false;
        jacks.visible = false;
        capHole.visible = false;
        capDoor.visible = false;
    }
}
'''
write(p, s)

p = J + 'PickupTruckRenderer.java'
s = read(p)
s = rep(s, '    private final PickupTruckModel model;\n', '''    private static final Identifier GHOST_TARGET = Garasiku.id("textures/entity/ghost_target.png");
    private static final Identifier GHOST_OTHER = Garasiku.id("textures/entity/ghost_other.png");

    private final PickupTruckModel model;
    private final PickupTruckModel ghostModel;
''')
s = rep(s, '        this.shadowRadius', '''        this.ghostModel = new PickupTruckModel(context.bakeLayer(GarasikuClient.PICKUP_LAYER));
        this.shadowRadius''')
s = rep(s, '        state.cap = entity.getCap(partialTick);\n', '''        state.cap = entity.getCap(partialTick);
        state.ghostTarget = BuildHologram.ghost(entity, true, state);
        state.ghostOther = BuildHologram.ghost(entity, false, state);
''')
s = rep(s, '\n        poseStack.popPose();\n', '''        if (state.ghostTarget != null) {
            collector.order(2).submitModel(ghostModel, state.ghostTarget, poseStack,
                    RenderTypes.entityTranslucent(GHOST_TARGET),
                    LightTexture.FULL_BRIGHT, OverlayTexture.NO_OVERLAY, 0, null);
        }
        if (state.ghostOther != null) {
            collector.order(2).submitModel(ghostModel, state.ghostOther, poseStack,
                    RenderTypes.entityTranslucent(GHOST_OTHER),
                    LightTexture.FULL_BRIGHT, OverlayTexture.NO_OVERLAY, 0, null);
        }

        poseStack.popPose();
''')
write(p, s)

write(J + 'BuildHologram.java', '''package id.garasiku.client;

import id.garasiku.entity.PickupTruckEntity;
import id.garasiku.entity.VehicleParts;
import id.garasiku.registry.ModItems;
import net.fabricmc.fabric.api.client.event.lifecycle.v1.ClientTickEvents;
import net.minecraft.client.Minecraft;
import net.minecraft.network.chat.Component;
import net.minecraft.world.item.ItemStack;

public final class BuildHologram {
    /** part yang ditampilkan sebagai bayangan */
    private static final class Parts {
        int seats;
        int doors;
        int wheelFrom;
        int wheelTo;
        boolean engine;

        boolean isEmpty() {
            return seats == 0 && doors == 0 && wheelTo <= wheelFrom && !engine;
        }
    }

    private static PickupTruckEntity car;
    private static Parts target = new Parts();
    private static Parts other = new Parts();
    private static int ticks;

    public static void init() {
        ClientTickEvents.END_CLIENT_TICK.register(BuildHologram::tick);
    }

    public static PickupTruckRenderState ghost(PickupTruckEntity entity, boolean isTarget,
                                               PickupTruckRenderState base) {
        Parts parts = isTarget ? target : other;
        if (entity != car || parts.isEmpty()) {
            return null;
        }
        PickupTruckRenderState state = new PickupTruckRenderState();
        state.ghost = true;
        state.variant = base.variant;
        state.yaw = base.yaw;
        state.lightCoords = base.lightCoords;
        state.seatMask = parts.seats;
        state.doorMask = parts.doors;
        state.wheelFrom(parts.wheelFrom, parts.wheelTo);
        state.ghostEngine = parts.engine;
        return state;
    }

    private static void tick(Minecraft client) {
        car = null;
        target = new Parts();
        other = new Parts();
        if (client.player == null || client.level == null || client.player.isPassenger()) {
            return;
        }
        ItemStack stack = client.player.getMainHandItem();
        PickupTruckEntity near = null;
        double best = 3.5;
        for (PickupTruckEntity found : client.level.getEntitiesOfClass(PickupTruckEntity.class,
                client.player.getBoundingBox().inflate(6.0))) {
            double distance = found.aimDistance(client.player, new double[] {0, 1.0, 0});
            if (distance < best) {
                near = found;
                best = distance;
            }
        }
        if (near == null) {
            return;
        }
        String name = null;
        int left = 0;
        if (stack.is(ModItems.CAR_SEAT)) {
            int missing = ((1 << near.seatSlots()) - 1) & ~near.getSeatMask();
            int aim = near.aimSeat(client.player, false);
            target.seats = aim < 0 ? 0 : 1 << aim;
            other.seats = missing & ~target.seats;
            left = Integer.bitCount(missing);
            name = "seat";
        } else if (stack.is(ModItems.DOOR_FRONT) || stack.is(ModItems.DOOR_BACK)) {
            int row = stack.is(ModItems.DOOR_FRONT) ? 0 : 1;
            int missing = VehicleParts.doorMask(near.getVariant()) & (row == 0 ? 5 : 10) & ~near.getDoorMask();
            int aim = near.aimDoor(client.player, false, row);
            target.doors = aim < 0 ? 0 : 1 << aim;
            other.doors = missing & ~target.doors;
            left = Integer.bitCount(missing);
            name = "door";
        } else if (stack.is(near.wheelPart()) && near.getWheels() < near.wheelsNeeded()) {
            target.wheelFrom = near.getWheels();
            target.wheelTo = near.getWheels() + 1;
            other.wheelFrom = near.getWheels() + 1;
            other.wheelTo = near.wheelsNeeded();
            left = near.wheelsNeeded() - near.getWheels();
            name = near.isLifted() ? "wheel" : "jack";
        } else if (stack.is(ModItems.ENGINE) && near.getMotor() == 0) {
            target.engine = true;
            left = 1;
            name = "engine";
        }
        if (name == null || left == 0) {
            return;
        }
        car = near;
        if (++ticks % 10 == 0) {
            client.player.displayClientMessage(Component.translatable("hud.garasiku.build_" + name, left), true);
        }
    }

    private BuildHologram() {
    }
}
''')

p = J + 'PickupTruckRenderState.java'
s = read(p).rstrip()
s = s[:-1] + '''
    public void wheelFrom(int from, int to) {
        ghostWheelFrom = from;
        wheels = to;
    }
}
'''
write(p, s)

p = 'gradle.properties'
write(p, re.sub(r'(?m)^mod_version=.*', 'mod_version=3.1.0', read(p)))
print('patch 18 selesai')
PYEOF
# SELESAI-PENUH
