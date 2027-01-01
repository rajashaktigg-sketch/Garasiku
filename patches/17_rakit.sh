#!/usr/bin/env bash
# Patch 17: kursi dipasang satu per satu, pintu depan & belakang, hologram rakit (3.0.0)
set -e
python3 - <<'PYEOF'
import json, re

J = 'src/main/java/id/garasiku/'
R = 'src/main/resources/'

def read(p):
    return open(p, encoding='utf-8').read()

def write(p, s):
    open(p, 'w', encoding='utf-8').write(s)

def rep(s, old, new, count=1):
    n = s.count(old)
    assert n == count, 'patch 17: tidak cocok (%d): %s' % (n, old[:70])
    return s.replace(old, new)

def sub(s, pattern, new):
    s, n = re.subn(pattern, lambda m: new, s, flags=re.S)
    assert n == 1, 'patch 17: pola tidak cocok: ' + pattern[:70]
    return s

# ---------- data letak part ----------
write(J + 'entity/VehicleParts.java', '''package id.garasiku.entity;

/** Letak part tiap kendaraan (dipakai server dan hologram). x = samping, y = tinggi, z = depan. */
public final class VehicleParts {
    // {engsel z, panjang, tinggi tengah} dalam piksel model; null = tanpa pintu
    private static final double[][] DOOR = {
        {12, 18, 17.5}, {12, 18, 17.5}, {12, 20, 16.5}, {28, 16, 18.5}, null, {28, 14, 18.5},
        {36, 14, 19}, {22, 16, 18.5}, null, {10, 20, 15}, {12, 18, 27.5}, {28, 16, 18.5},
        {28, 16, 18.5}, {12, 18, 17.5}, null, {10, 16, 18}, {12, 18, 18}, {16, 14, 18},
        {12, 18, 18}, {24, 16, 18}, null, null, null, null
    };
    private static final int[] TRACK = {14, 14, 14, 14, 14, 14, 14, 14, 14, 14, 20, 14, 15, 14, 14, 14, 14, 14, 14, 14, 17, 14, 14, 14};
    private static final int[][] AXLES = {{21, -21}, {21, -21}, {21, -21}, {21, -23}, {21, -21}, {23, -16, -31}, {30, -30}, {21, -21}, {21, -21}, {21, -21}, {22, -22}, {21, -25}, {22, -34}, {21, -21}, {20, -16}, {21, -21}, {19, -17}, {21, -21}, {21, -21}, {36, -40}, {24, -22}, {21, -21}, {21, -21}, {21, -21}};

    public static boolean isBike(int v) {
        return v == 4 || v == 8 || v >= 21;
    }

    public static boolean hasRearDoor(int v) {
        return v == 0 || v == 1 || v == 7 || v == 10 || v == 13 || (v >= 15 && v <= 19);
    }

    /** bit 0 = kiri depan, 1 = kiri belakang, 2 = kanan depan, 3 = kanan belakang */
    public static int doorMask(int v) {
        if (DOOR[v] == null) {
            return 0;
        }
        if (v == 6) {
            return 1;
        }
        return hasRearDoor(v) ? 15 : 5;
    }

    /** {x, y, z, setengah lebar, setengah tinggi, setengah panjang} */
    public static double[] door(int v, int slot) {
        double[] d = DOOR[v];
        double len = hasRearDoor(v) ? d[1] / 2 : d[1];
        double z = d[0] - len * ((slot & 1) + 0.5);
        return new double[] {slot < 2 ? 0.95 : -0.95, d[2] / 16.0, z / 16.0, 0.07, 0.32, len / 32.0};
    }

    public static double[] wheel(int v, int index) {
        if (isBike(v)) {
            double z = (v == 8 ? (index == 0 ? 17 : -15) : v == 22 ? (index == 0 ? 18 : -18)
                    : v == 21 ? (index == 0 ? 17 : -17) : (index == 0 ? 18 : -18)) / 16.0;
            return new double[] {0, 0.4, z, 0.14, 0.38, 0.38};
        }
        double x = (index % 2 == 0 ? -TRACK[v] : TRACK[v]) / 16.0;
        double z = AXLES[v][Math.min(index / 2, AXLES[v].length - 1)] / 16.0;
        return new double[] {x, 0.4, z, 0.2, 0.4, 0.4};
    }

    public static double[] engine(int v) {
        return isBike(v) ? new double[] {0, 0.75, 0, 0.22, 0.22, 0.34}
                : new double[] {0, 1.05, 21.0 / 16.0, 0.5, 0.22, 0.3};
    }

    private VehicleParts() {
    }
}
''')

# ---------- entity ----------
p = J + 'entity/PickupTruckEntity.java'
s = read(p)
s = rep(s, '''    private static final EntityDataAccessor<Boolean> SEAT_PART =
            SynchedEntityData.defineId(PickupTruckEntity.class, EntityDataSerializers.BOOLEAN);

    public boolean hasSeat() {
        return entityData.get(SEAT_PART);
    }
''', '''    private static final EntityDataAccessor<Integer> SEATS_IN =
            SynchedEntityData.defineId(PickupTruckEntity.class, EntityDataSerializers.INT);
    private static final EntityDataAccessor<Integer> DOORS_IN =
            SynchedEntityData.defineId(PickupTruckEntity.class, EntityDataSerializers.INT);

    /** motor hanya punya satu jok */
    public int seatSlots() {
        return VehicleParts.isBike(getVariant()) ? 1 : seats().length;
    }

    private int allSeats() {
        return (1 << seatSlots()) - 1;
    }

    public int getSeatMask() {
        return entityData.get(SEATS_IN) & allSeats();
    }

    public int getDoorMask() {
        return entityData.get(DOORS_IN) & VehicleParts.doorMask(getVariant());
    }

    /** kursi supir sudah ada */
    public boolean hasSeat() {
        return (getSeatMask() & 1) != 0;
    }

    private boolean seatInstalled(int seat) {
        return (getSeatMask() >> (VehicleParts.isBike(getVariant()) ? 0 : seat) & 1) != 0;
    }

    private int installedSeats() {
        int count = 0;
        for (int i = 0; i < seats().length; i++) {
            if (seatInstalled(i)) {
                count++;
            }
        }
        return count;
    }

    public double[] seatBox(int slot) {
        double[][] all = seats();
        if (VehicleParts.isBike(getVariant())) {
            return new double[] {0, all[0][1] + 0.1, (all[0][2] + all[all.length - 1][2]) / 2, 0.22, 0.14, 0.46};
        }
        return new double[] {all[slot][0], all[slot][1] + 0.2, all[slot][2], 0.28, 0.36, 0.3};
    }

    public Vec3 partToWorld(double x, double y, double z) {
        Vec3 local = new Vec3(x, y + (isLifted() ? 0.25 : 0.0), z).yRot(-getYRot() * Mth.DEG_TO_RAD);
        return position().add(local);
    }

    /** jarak titik part ke garis pandang pemain */
    public double aimDistance(Player player, double[] box) {
        Vec3 eye = player.getEyePosition();
        Vec3 look = player.getViewVector(1.0F);
        Vec3 point = partToWorld(box[0], box[1], box[2]);
        double along = Math.max(0.0, point.subtract(eye).dot(look));
        return eye.add(look.scale(along)).distanceTo(point);
    }

    public int aimSeat(Player player, boolean installed) {
        int best = -1;
        double bestDistance = Double.MAX_VALUE;
        for (int i = 0; i < seatSlots(); i++) {
            if ((getSeatMask() >> i & 1) != (installed ? 1 : 0)) {
                continue;
            }
            double distance = aimDistance(player, seatBox(i));
            if (distance < bestDistance) {
                best = i;
                bestDistance = distance;
            }
        }
        return best;
    }

    /** row: 0 depan, 1 belakang, -1 semua */
    public int aimDoor(Player player, boolean installed, int row) {
        int best = -1;
        double bestDistance = Double.MAX_VALUE;
        for (int i = 0; i < 4; i++) {
            if ((VehicleParts.doorMask(getVariant()) >> i & 1) == 0 || (row >= 0 && (i & 1) != row)
                    || (getDoorMask() >> i & 1) != (installed ? 1 : 0)) {
                continue;
            }
            double distance = aimDistance(player, VehicleParts.door(getVariant(), i));
            if (distance < bestDistance) {
                best = i;
                bestDistance = distance;
            }
        }
        return best;
    }

    public int wheelsNeeded() {
        return neededWheels();
    }

    public net.minecraft.world.item.Item wheelPart() {
        return wheelItem();
    }
''')
s = rep(s, '''        entityData.set(SEAT_PART, false);
        entityData.set(FUEL, 0.0F);''', '''        entityData.set(SEATS_IN, 0);
        entityData.set(DOORS_IN, 0);
        entityData.set(FUEL, 0.0F);''')
s = rep(s, '        if (isReady()) {\n            spawnAtLocation((ServerLevel) level(), painted(vehicleItem()));',
'''        if (isReady() && getSeatMask() == allSeats()
                && getDoorMask() == VehicleParts.doorMask(getVariant())) {
            spawnAtLocation((ServerLevel) level(), painted(vehicleItem()));''')
s = rep(s, '            drop(ModItems.CAR_SEAT, hasSeat() ? 1 : 0);\n', '''            drop(ModItems.CAR_SEAT, Integer.bitCount(getSeatMask()));
            drop(ModItems.DOOR_FRONT, Integer.bitCount(getDoorMask() & 5));
            drop(ModItems.DOOR_BACK, Integer.bitCount(getDoorMask() & 10));
''')
s = rep(s, '        if (!(jack || wrench || wheel || motor || seat)) {', '''        boolean frontDoor = stack.is(ModItems.DOOR_FRONT);
        boolean backDoor = stack.is(ModItems.DOOR_BACK);
        if (!(jack || wrench || wheel || motor || seat || frontDoor || backDoor)) {''')
s = sub(s, r'        \} else if \(seat\) \{.*?        \} else if \(motor\) \{', '''        } else if (seat) {
            int slot = aimSeat(player, false);
            if (slot < 0) {
                message(player, "seat_done");
            } else {
                entityData.set(SEATS_IN, getSeatMask() | 1 << slot);
                stack.consume(1, player);
                playSound(SoundEvents.IRON_DOOR_CLOSE, 0.7F, 1.2F);
                message(player, "seat_in");
            }
        } else if (frontDoor || backDoor) {
            int row = frontDoor ? 0 : 1;
            int slot = aimDoor(player, false, row);
            if ((VehicleParts.doorMask(getVariant()) & (row == 0 ? 5 : 10)) == 0) {
                message(player, "no_door");
            } else if (slot < 0) {
                message(player, "door_done");
            } else {
                entityData.set(DOORS_IN, getDoorMask() | 1 << slot);
                stack.consume(1, player);
                playSound(SoundEvents.IRON_DOOR_CLOSE, 0.8F, 1.0F);
                message(player, "door_in");
            }
        } else if (motor) {''')
s = sub(s, r'            \} else if \(hasSeat\(\)\) \{\n.*?            \} else if \(getWheels\(\) > 0\) \{', '''            } else if (getDoorMask() != 0) {
                int slot = aimDoor(player, true, -1);
                entityData.set(DOORS_IN, getDoorMask() & ~(1 << slot));
                drop((slot & 1) == 0 ? ModItems.DOOR_FRONT : ModItems.DOOR_BACK, 1);
            } else if (getSeatMask() != 0) {
                int slot = aimSeat(player, true);
                entityData.set(SEATS_IN, getSeatMask() & ~(1 << slot));
                drop(ModItems.CAR_SEAT, 1);
            } else if (getWheels() > 0) {''')
s = rep(s, 'builder.define(SEAT_PART, true);', 'builder.define(SEATS_IN, 255);\n        builder.define(DOORS_IN, 15);')
s = rep(s, '''            for (int side = 0; side < 2; side++) {
                doorOld[side] = door[side];
                door[side] = Mth.approach(door[side], (entityData.get(DOOR) >> side & 1) == 1 ? 1.0F : 0.0F, 0.12F);
            }''', '''            for (int slot = 0; slot < 4; slot++) {
                doorOld[slot] = door[slot];
                door[slot] = Mth.approach(door[slot], (entityData.get(DOOR) >> slot & 1) == 1 ? 1.0F : 0.0F, 0.12F);
            }''')
s = rep(s, '''    private final int[] doorTimer = new int[2];''', '''    private final int[] doorTimer = new int[4];''')
s = rep(s, '''    private final float[] door = new float[2];
    private final float[] doorOld = new float[2];''', '''    private final float[] door = new float[4];
    private final float[] doorOld = new float[4];''')

# pilih pintu: sesuai kursi yang diduduki, atau pintu terpasang terdekat
s = sub(s, r'    /\*\* 0 = sisi pintu pertama.*?    public float getDoorAmount\(float partialTick, int side\) \{', '''    private int doorFor(Entity who) {
        int installed = getDoorMask();
        int seat = seatOf(who);
        if (seat >= 0) {
            int side = getVariant() == 6 || seats()[seat][0] >= 0 ? 0 : 1;
            int row = VehicleParts.hasRearDoor(getVariant()) && seats()[seat][2] < seats()[0][2] - 0.01 ? 1 : 0;
            int slot = side * 2 + row;
            return (installed >> slot & 1) != 0 ? slot : -1;
        }
        Vec3 local = who.position().subtract(position()).yRot(getYRot() * Mth.DEG_TO_RAD);
        int best = -1;
        double bestDistance = Double.MAX_VALUE;
        for (int slot = 0; slot < 4; slot++) {
            if ((installed >> slot & 1) == 0) {
                continue;
            }
            double[] box = VehicleParts.door(getVariant(), slot);
            double dx = local.x - box[0];
            double dz = local.z - box[2];
            if (dx * dx + dz * dz < bestDistance) {
                best = slot;
                bestDistance = dx * dx + dz * dz;
            }
        }
        return best;
    }

    public void toggleDoor(Player player) {
        int slot = doorFor(player);
        if (slot < 0) {
            return;
        }
        doorHeld ^= 1 << slot;
        doorTimer[slot] = 0;
        playSound((doorHeld >> slot & 1) == 1 ? SoundEvents.IRON_DOOR_OPEN : SoundEvents.IRON_DOOR_CLOSE, 0.7F, 1.3F);
    }

    public float getDoorAmount(float partialTick, int side) {''')
s = rep(s, '''        for (int side = 0; side < 2; side++) {
            if (doorTimer[side] > 0) {''', '''        for (int side = 0; side < 4; side++) {
            if (doorTimer[side] > 0) {''')
s = rep(s, '''        entityData.set(DOOR, open);''', '''        entityData.set(DOOR, open & getDoorMask());''')
s = sub(s, r'        int exit = sideOf\(passenger\);.*?        doorTimer\[exit\] = 20;\n', '''        int exit = doorFor(passenger);
        super.removePassenger(passenger);
        if (exit >= 0) {
            doorTimer[exit] = 20;
        }
''')
s = rep(s, '''        int entry = sideAt(passenger.position());
        super.addPassenger(passenger);
        doorTimer[entry] = 20;''', '''        int entry = doorFor(passenger);
        super.addPassenger(passenger);
        if (entry >= 0) {
            doorTimer[entry] = 20;
        }''')
s = rep(s, '                if (entityData.get(SEATS.get(seat)) == -1) {',
           '                if (seatInstalled(seat) && entityData.get(SEATS.get(seat)) == -1) {')
s = rep(s, '            if (isSeatFree(seat)) {', '            if (seatInstalled(seat) && isSeatFree(seat)) {')
s = rep(s, 'return getPassengers().size() < seats().length && !isUnderWater();',
           'return getPassengers().size() < installedSeats() && !isUnderWater();')
s = rep(s, 'entityData.set(SEAT_PART, input.getBooleanOr("SeatPart", true));',
'''entityData.set(SEATS_IN, input.getIntOr("SeatMask", input.getBooleanOr("SeatPart", true) ? 255 : 0));
        entityData.set(DOORS_IN, input.getIntOr("DoorMask", 15));''')
s = rep(s, 'output.putBoolean("SeatPart", hasSeat());',
'''output.putInt("SeatMask", getSeatMask());
        output.putInt("DoorMask", getDoorMask());''')
assert 'SEAT_PART' not in s and 'sideOf(' not in s, 'patch 17: sisa kode lama'
write(p, s)

# ---------- model: pintu & kursi dipecah ----------
p = J + 'client/PickupTruckModel.java'
s = read(p)
REAR = {0, 1, 7, 10, 13, 15, 16, 17, 18, 19}

def num(x):
    x = float(x)
    return ('%d' % x) if x == int(x) else ('%.2fF' % x)

def parse(body):
    out = []
    for m in re.finditer(r'(?:\.texOffs\((\d+), (\d+)\))?\.addBox\(([^)]*)\)', body):
        tex = (m[1], m[2]) if m[1] else out[-1][0]
        out.append((tex, [float(v.strip().rstrip('F')) for v in m[3].split(',')]))
    return out

def part(name, boxes, pose):
    lines = ''.join('\n                .texOffs(%s, %s).addBox(%s)' % (t[0], t[1], ', '.join(num(v) for v in b))
                    for t, b in boxes)
    return 'root.addOrReplaceChild("%s", CubeListBuilder.create()%s, %s);' % (name, lines, pose)

def split_door(m):
    v, side = int(m[1]), m[2]
    if v not in REAR:
        return m[0]
    boxes = parse(m[3])
    x, hz = float(m[4].rstrip('F')), float(m[5].rstrip('F'))
    half = max(b[5] for t, b in boxes) / 2
    front, back = [], []
    for tex, b in boxes:
        bx, by, bz, w, h, d = b
        if d <= 3:  # gagang pintu
            front.append((tex, [bx, by, -half + 1, w, h, d]))
            back.append((tex, [bx, by, bz + half, w, h, d]))
        else:
            front.append((tex, [bx, by, -half, w, h, half]))
            back.append((tex, [bx, by, -half, w, h, half]))
    return (part('door_%d_%s' % (v, side), front, 'PartPose.offset(%sF, 0.0F, %sF)' % (x, hz)) + '\n        '
            + part('door_%d_%sr' % (v, side), back, 'PartPose.offset(%sF, 0.0F, %sF)' % (x, hz - half)))

s = re.sub(r'root\.addOrReplaceChild\("door_(\d+)_([01])", CubeListBuilder\.create\(\)(.*?), PartPose\.offset\(([-\d.F]+), 0\.0F, ([-\d.F]+)\)\);',
           split_door, s, flags=re.S)

ent = read(J + 'entity/PickupTruckEntity.java')
table = ent[ent.index('SEAT_POS = {'):ent.index('};', ent.index('SEAT_POS = {'))]
rows = [re.findall(r'\{(-?[\d.]+), (-?[\d.]+), (-?[\d.]+)\}', line) for line in table.split('\n')]
rows = [r for r in rows if r]
assert len(rows) == 24, 'patch 17: tabel kursi'

def split_seats(m):
    v = int(m[1])
    seats = rows[v]
    bike = v == 4 or v == 8 or v >= 21
    groups = {}
    for tex, b in parse(m[2]):
        cx, cz = b[0] + b[3] / 2, b[2] + b[5] / 2
        k = 0 if bike else min(range(len(seats)), key=lambda i:
                (cx + float(seats[i][0]) * 16) ** 2 + (cz - float(seats[i][2]) * 16) ** 2)
        groups.setdefault(k, []).append((tex, b))
    return '\n        '.join(part('seats_%d_%d' % (v, k), groups[k], 'PartPose.ZERO') for k in sorted(groups))

s, n = re.subn(r'root\.addOrReplaceChild\("seats_(\d+)", CubeListBuilder\.create\(\)(.*?), PartPose\.ZERO\);',
               split_seats, s, flags=re.S)
assert n == 24, 'patch 17: kursi model %d' % n

s = rep(s, 'private final ModelPart[][] doors = new ModelPart[24][2];', 'private final ModelPart[][] doors = new ModelPart[24][4];')
s = rep(s, 'private final ModelPart[] seatParts = new ModelPart[24];', 'private final ModelPart[][] seatParts = new ModelPart[24][8];')
s, n = re.subn(r'doors\[i\]\[s\] = root\.hasChild\([^;]*;',
    lambda m: '''String doorName = "door_" + i + "_" + (s / 2) + (s % 2 == 1 ? "r" : "");
                doors[i][s] = root.hasChild(doorName) ? root.getChild(doorName) : null;''', s)
assert n == 1
# perulangan yang mengisi pintu: 2 -> 4
at = s.index('String doorName')
start = s.rindex('for (', 0, at)
s = s[:start] + re.sub(r's < 2', 's < 4', s[start:at], count=1) + s[at:]
s = rep(s, 'seatParts[i] = root.hasChild("seats_" + i) ? root.getChild("seats_" + i) : null;',
'''for (int k = 0; k < 8; k++) {
                seatParts[i][k] = root.hasChild("seats_" + i + "_" + k) ? root.getChild("seats_" + i + "_" + k) : null;
            }''')
s = sub(s, r'            for \(int s = 0; s < 2; s\+\+\) \{\n                if \(doors\[i\]\[s\] != null\) \{.*?\n                \}\n            \}\n', '''            for (int s = 0; s < 4; s++) {
                if (doors[i][s] != null) {
                    doors[i][s].visible = shown && (state.doorMask >> s & 1) != 0;
                    doors[i][s].yRot = (s < 2 ? state.doors[s] : -state.doors[s]) * 1.15F;
                }
            }
''')
s = sub(s, r'            if \(seatParts\[i\] != null\) \{\n                seatParts\[i\]\.visible = i == v && state\.seat;\n            \}\n', '''            for (int k = 0; k < 8; k++) {
                if (seatParts[i][k] != null) {
                    seatParts[i][k].visible = i == v && (state.seatMask >> k & 1) != 0;
                }
            }
''')
write(p, s)

p = J + 'client/PickupTruckRenderState.java'
s = read(p)
s = rep(s, '    public float door;\n    public float door2;\n', '    public final float[] doors = new float[4];\n    public int doorMask;\n')
s = rep(s, 'public boolean seat;', 'public int seatMask;')
write(p, s)

p = J + 'client/PickupTruckRenderer.java'
s = read(p)
s = rep(s, '''        state.door = entity.getDoorAmount(partialTick, 0);
        state.door2 = entity.getDoorAmount(partialTick, 1);
        state.seat = entity.hasSeat();''', '''        for (int slot = 0; slot < 4; slot++) {
            state.doors[slot] = entity.getDoorAmount(partialTick, slot);
        }
        state.doorMask = entity.getDoorMask();
        state.seatMask = entity.getSeatMask();''')
write(p, s)

# ---------- hologram ----------
write(J + 'client/BuildHologram.java', '''package id.garasiku.client;

import id.garasiku.entity.PickupTruckEntity;
import id.garasiku.entity.VehicleParts;
import id.garasiku.registry.ModItems;
import java.util.ArrayList;
import java.util.List;
import net.fabricmc.fabric.api.client.event.lifecycle.v1.ClientTickEvents;
import net.minecraft.client.Minecraft;
import net.minecraft.core.particles.DustParticleOptions;
import net.minecraft.network.chat.Component;
import net.minecraft.world.item.ItemStack;
import net.minecraft.world.phys.Vec3;

public final class BuildHologram {
    private static final DustParticleOptions TARGET = new DustParticleOptions(0x40FF60, 0.6F);
    private static final DustParticleOptions OTHER = new DustParticleOptions(0x40D8FF, 0.4F);
    private static int ticks;

    public static void init() {
        ClientTickEvents.END_CLIENT_TICK.register(BuildHologram::tick);
    }

    private static void tick(Minecraft client) {
        if (client.player == null || client.level == null || client.isPaused() || ++ticks % 6 != 0
                || client.player.isPassenger()) {
            return;
        }
        ItemStack stack = client.player.getMainHandItem();
        PickupTruckEntity car = null;
        double best = 3.5;
        for (PickupTruckEntity other : client.level.getEntitiesOfClass(PickupTruckEntity.class,
                client.player.getBoundingBox().inflate(6.0))) {
            double distance = other.aimDistance(client.player, new double[] {0, 1.0, 0});
            if (distance < best) {
                car = other;
                best = distance;
            }
        }
        if (car == null) {
            return;
        }
        int v = car.getVariant();
        List<double[]> boxes = new ArrayList<>();
        int target = 0;
        String name = null;
        if (stack.is(ModItems.CAR_SEAT)) {
            int aim = car.aimSeat(client.player, false);
            for (int i = 0; i < car.seatSlots(); i++) {
                if ((car.getSeatMask() >> i & 1) == 0) {
                    if (i == aim) {
                        target = boxes.size();
                    }
                    boxes.add(car.seatBox(i));
                }
            }
            name = "seat";
        } else if (stack.is(ModItems.DOOR_FRONT) || stack.is(ModItems.DOOR_BACK)) {
            int row = stack.is(ModItems.DOOR_FRONT) ? 0 : 1;
            int aim = car.aimDoor(client.player, false, row);
            for (int i = 0; i < 4; i++) {
                if ((i & 1) == row && (VehicleParts.doorMask(v) >> i & 1) != 0 && (car.getDoorMask() >> i & 1) == 0) {
                    if (i == aim) {
                        target = boxes.size();
                    }
                    boxes.add(VehicleParts.door(v, i));
                }
            }
            name = "door";
        } else if (stack.is(car.wheelPart()) && car.getWheels() < car.wheelsNeeded()) {
            for (int i = car.getWheels(); i < car.wheelsNeeded(); i++) {
                boxes.add(VehicleParts.wheel(v, i));
            }
            name = car.isLifted() ? "wheel" : "jack";
        } else if (stack.is(ModItems.ENGINE) && car.getMotor() == 0) {
            boxes.add(VehicleParts.engine(v));
            name = "engine";
        }
        if (name == null || boxes.isEmpty()) {
            return;
        }
        for (int i = 0; i < boxes.size(); i++) {
            outline(client, car, boxes.get(i), i == target);
        }
        client.player.displayClientMessage(
                Component.translatable("hud.garasiku.build_" + name, boxes.size()), true);
    }

    private static void outline(Minecraft client, PickupTruckEntity car, double[] b, boolean target) {
        int steps = target ? 4 : 2;
        for (int axis = 0; axis < 3; axis++) {
            for (int a = -1; a <= 1; a += 2) {
                for (int c = -1; c <= 1; c += 2) {
                    for (int step = 0; step <= steps; step++) {
                        double t = step * 2.0 / steps - 1.0;
                        double x = axis == 0 ? t : a;
                        double y = axis == 1 ? t : (axis == 0 ? a : c);
                        double z = axis == 2 ? t : c;
                        Vec3 pos = car.partToWorld(b[0] + x * b[3], b[1] + y * b[4], b[2] + z * b[5]);
                        client.level.addAlwaysVisibleParticle(target ? TARGET : OTHER,
                                pos.x, pos.y, pos.z, 0.0, 0.0, 0.0);
                    }
                }
            }
        }
    }

    private BuildHologram() {
    }
}
''')
p = J + 'client/GarasikuClient.java'
s = read(p)
s = rep(s, '        VehicleKeys.init();\n', '        VehicleKeys.init();\n        BuildHologram.init();\n')
write(p, s)

# ---------- item, tab, aset ----------
p = J + 'registry/ModItems.java'
s = read(p)
s = rep(s, '    private static Item frame(String name, int variant) {', '''    public static final Item DOOR_FRONT = register("door_front", Item::new, new Item.Properties().stacksTo(16));
    public static final Item DOOR_BACK = register("door_back", Item::new, new Item.Properties().stacksTo(16));

    private static Item frame(String name, int variant) {''')
write(p, s)
p = J + 'registry/ModTabs.java'
s = read(p)
s = rep(s, 'output.accept(ModItems.CAR_SEAT);\n', '''output.accept(ModItems.CAR_SEAT);
                    output.accept(ModItems.DOOR_FRONT);
                    output.accept(ModItems.DOOR_BACK);
''')
write(p, s)

def box(a, b, uv):
    return {"from": a, "to": b, "faces": {f: {"uv": uv, "texture": "#p"}
            for f in ('north', 'south', 'east', 'west', 'up', 'down')}}

paint, dark = [9, 5, 11, 7], [9, 1, 11, 3]
for name, knob in (('door_front', 3), ('door_back', 11)):
    write(R + 'assets/garasiku/items/%s.json' % name,
          json.dumps({"model": {"type": "minecraft:model", "model": "garasiku:item/" + name}}))
    write(R + 'assets/garasiku/models/item/%s.json' % name, json.dumps({
        "parent": "minecraft:block/block",
        "textures": {"p": "garasiku:block/veh", "particle": "garasiku:block/veh"},
        "elements": [box([2, 1, 7], [14, 8, 9], paint), box([2, 8, 7], [4, 15, 9], paint),
                     box([12, 8, 7], [14, 15, 9], paint), box([2, 13, 7], [14, 15, 9], paint),
                     box([knob, 5, 6], [knob + 2, 6, 10], dark)]}))
for name, pattern in (('door_front', ['IG', 'II', 'II']), ('door_back', ['GI', 'II', 'II'])):
    write(R + 'data/garasiku/recipe/%s.json' % name, json.dumps({
        "type": "minecraft:crafting_shaped", "category": "misc", "pattern": pattern,
        "key": {"I": "minecraft:iron_ingot", "G": "minecraft:glass_pane"},
        "result": {"id": "garasiku:" + name, "count": 1}}))

texts = {
    'id_id': ['Pintu Depan', 'Pintu Belakang', 'Pintu terpasang', 'Semua pintu jenis ini sudah terpasang',
              'Kendaraan ini tidak punya pintu itu', 'Semua kursi sudah terpasang', 'Pasang kursi supir dulu',
              'Arahkan ke kotak hijau lalu klik - kursi tersisa: %s', 'Arahkan ke kotak hijau lalu klik - pintu tersisa: %s',
              'Pasang ban di kotak hologram - sisa: %s', 'Dongkrak dulu kendaraannya - ban tersisa: %s',
              'Pasang mesin di kotak hijau'],
    'en_us': ['Front Door', 'Rear Door', 'Door installed', 'All of these doors are installed',
              'This vehicle has no such door', 'All seats are installed', 'Install the driver seat first',
              'Aim at the green box and click - seats left: %s', 'Aim at the green box and click - doors left: %s',
              'Install wheels at the holograms - left: %s', 'Jack up the vehicle first - wheels left: %s',
              'Install the engine at the green box']}
keys = ['item.garasiku.door_front', 'item.garasiku.door_back', 'message.garasiku.door_in',
        'message.garasiku.door_done', 'message.garasiku.no_door', 'message.garasiku.seat_done',
        'message.garasiku.need_seat', 'hud.garasiku.build_seat', 'hud.garasiku.build_door',
        'hud.garasiku.build_wheel', 'hud.garasiku.build_jack', 'hud.garasiku.build_engine']
for lang, values in texts.items():
    p = R + 'assets/garasiku/lang/%s.json' % lang
    data = json.loads(read(p))
    data.update(zip(keys, values))
    write(p, json.dumps(data, ensure_ascii=False, indent=1))

p = 'gradle.properties'
write(p, re.sub(r'(?m)^mod_version=.*', 'mod_version=3.0.0', read(p)))
print('patch 17 selesai')
PYEOF
# SELESAI-PENUH
