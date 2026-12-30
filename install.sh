#!/usr/bin/env bash
# Garasiku - installer proyek mod Fabric 1.21.11
# ===== BAGIAN 1 =====
set -euo pipefail

J=src/main/java/id/garasiku
mkdir -p .github/workflows "$J/entity" "$J/item" "$J/registry" "$J/network" "$J/client" src/main/resources

cat > settings.gradle << 'EOF'
pluginManagement {
    repositories {
        maven {
            name = 'Fabric'
            url = 'https://maven.fabricmc.net/'
        }
        mavenCentral()
        gradlePluginPortal()
    }
}

rootProject.name = 'garasiku'
EOF

cat > gradle.properties << 'EOF'
org.gradle.jvmargs=-Xmx2G
org.gradle.parallel=true
org.gradle.configuration-cache=false

minecraft_version=1.21.11
loader_version=0.19.3
loom_version=1.14-SNAPSHOT
fabric_api_version=0.141.4+1.21.11

mod_version=1.0.0
maven_group=id.garasiku
archives_base_name=garasiku
EOF

cat > build.gradle << 'EOF'
plugins {
    id 'net.fabricmc.fabric-loom-remap' version "${loom_version}"
}

version = project.mod_version
group = project.maven_group

base {
    archivesName = project.archives_base_name
}

repositories {
    mavenCentral()
}

dependencies {
    minecraft "com.mojang:minecraft:${project.minecraft_version}"
    mappings loom.officialMojangMappings()
    modImplementation "net.fabricmc:fabric-loader:${project.loader_version}"
    modImplementation "net.fabricmc.fabric-api:fabric-api:${project.fabric_api_version}"
}

processResources {
    inputs.property "version", project.version
    filesMatching("fabric.mod.json") {
        expand "version": inputs.properties.version
    }
}

tasks.withType(JavaCompile).configureEach {
    options.release = 21
    options.encoding = 'UTF-8'
}

java {
    sourceCompatibility = JavaVersion.VERSION_21
    targetCompatibility = JavaVersion.VERSION_21
}
EOF

cat > .gitignore << 'EOF'
.gradle/
build/
run/
.idea/
*.iml
EOF

cat > .github/workflows/build.yml << 'EOF'
name: Build Mod

on:
  push:
  pull_request:
  workflow_dispatch:

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Setup Java 21
        uses: actions/setup-java@v4
        with:
          distribution: temurin
          java-version: '21'

      - name: Setup Gradle
        uses: gradle/actions/setup-gradle@v4
        with:
          gradle-version: '9.2.1'

      - name: Build
        run: gradle build --no-daemon --stacktrace

      - name: Upload artifact
        uses: actions/upload-artifact@v4
        with:
          name: garasiku-jar
          path: build/libs
EOF

cat > src/main/resources/fabric.mod.json << 'EOF'
{
  "schemaVersion": 1,
  "id": "garasiku",
  "version": "${version}",
  "name": "Garasiku",
  "description": "Kendaraan yang bisa dikendarai. Kode dan aset original.",
  "authors": ["Pembuat Garasiku"],
  "license": "MIT",
  "icon": "assets/garasiku/icon.png",
  "environment": "*",
  "entrypoints": {
    "main": ["id.garasiku.Garasiku"],
    "client": ["id.garasiku.client.GarasikuClient"]
  },
  "depends": {
    "fabricloader": ">=0.18.1",
    "minecraft": "1.21.11",
    "java": ">=21",
    "fabric-api": "*"
  }
}
EOF

cat > "$J/Garasiku.java" << 'EOF'
package id.garasiku;

import id.garasiku.network.ModNetworking;
import id.garasiku.registry.ModEntities;
import id.garasiku.registry.ModItems;
import id.garasiku.registry.ModTabs;
import net.fabricmc.api.ModInitializer;
import net.minecraft.resources.Identifier;

public class Garasiku implements ModInitializer {
    public static final String MOD_ID = "garasiku";

    public static Identifier id(String path) {
        return Identifier.fromNamespaceAndPath(MOD_ID, path);
    }

    @Override
    public void onInitialize() {
        ModEntities.init();
        ModItems.init();
        ModTabs.init();
        ModNetworking.init();
    }
}
EOF

cat > "$J/registry/ModEntities.java" << 'EOF'
package id.garasiku.registry;

import id.garasiku.Garasiku;
import id.garasiku.entity.PickupTruckEntity;
import net.minecraft.core.Registry;
import net.minecraft.core.registries.BuiltInRegistries;
import net.minecraft.core.registries.Registries;
import net.minecraft.resources.ResourceKey;
import net.minecraft.world.entity.EntityType;
import net.minecraft.world.entity.MobCategory;

public final class ModEntities {
    private static final ResourceKey<EntityType<?>> PICKUP_KEY =
            ResourceKey.create(Registries.ENTITY_TYPE, Garasiku.id("pickup_truck"));

    public static final EntityType<PickupTruckEntity> PICKUP_TRUCK = Registry.register(
            BuiltInRegistries.ENTITY_TYPE,
            PICKUP_KEY,
            EntityType.Builder.<PickupTruckEntity>of(PickupTruckEntity::new, MobCategory.MISC)
                    .sized(2.2F, 1.9F)
                    .clientTrackingRange(10)
                    .updateInterval(1)
                    .build(PICKUP_KEY));

    public static void init() {
    }

    private ModEntities() {
    }
}
EOF

cat > "$J/registry/ModItems.java" << 'EOF'
package id.garasiku.registry;

import id.garasiku.Garasiku;
import id.garasiku.item.VehicleSpawnItem;
import java.util.function.Function;
import net.minecraft.core.Registry;
import net.minecraft.core.registries.BuiltInRegistries;
import net.minecraft.core.registries.Registries;
import net.minecraft.resources.ResourceKey;
import net.minecraft.world.item.Item;

public final class ModItems {
    public static final Item PICKUP_TRUCK = register("pickup_truck", VehicleSpawnItem::new, new Item.Properties().stacksTo(1));
    public static final Item WHEEL = register("wheel", Item::new, new Item.Properties());
    public static final Item ENGINE = register("engine", Item::new, new Item.Properties().stacksTo(16));
    public static final Item TRUCK_BODY = register("truck_body", Item::new, new Item.Properties().stacksTo(16));
    public static final Item FUEL_CAN = register("fuel_can", Item::new, new Item.Properties().stacksTo(16));
    public static final Item REPAIR_KIT = register("repair_kit", Item::new, new Item.Properties().stacksTo(16));

    private static Item register(String name, Function<Item.Properties, Item> factory, Item.Properties properties) {
        ResourceKey<Item> key = ResourceKey.create(Registries.ITEM, Garasiku.id(name));
        return Registry.register(BuiltInRegistries.ITEM, key, factory.apply(properties.setId(key)));
    }

    public static void init() {
    }

    private ModItems() {
    }
}
EOF

cat > "$J/registry/ModTabs.java" << 'EOF'
package id.garasiku.registry;

import id.garasiku.Garasiku;
import net.fabricmc.fabric.api.itemgroup.v1.FabricItemGroup;
import net.minecraft.core.Registry;
import net.minecraft.core.registries.BuiltInRegistries;
import net.minecraft.network.chat.Component;
import net.minecraft.world.item.CreativeModeTab;
import net.minecraft.world.item.ItemStack;

public final class ModTabs {
    public static void init() {
        CreativeModeTab tab = FabricItemGroup.builder()
                .title(Component.translatable("itemGroup.garasiku"))
                .icon(() -> new ItemStack(ModItems.PICKUP_TRUCK))
                .displayItems((parameters, output) -> {
                    output.accept(ModItems.PICKUP_TRUCK);
                    output.accept(ModItems.WHEEL);
                    output.accept(ModItems.ENGINE);
                    output.accept(ModItems.TRUCK_BODY);
                    output.accept(ModItems.FUEL_CAN);
                    output.accept(ModItems.REPAIR_KIT);
                })
                .build();
        Registry.register(BuiltInRegistries.CREATIVE_MODE_TAB, Garasiku.id("main"), tab);
    }

    private ModTabs() {
    }
}
EOF

cat > "$J/item/VehicleSpawnItem.java" << 'EOF'
package id.garasiku.item;

import id.garasiku.entity.PickupTruckEntity;
import id.garasiku.registry.ModEntities;
import net.minecraft.core.Direction;
import net.minecraft.network.chat.Component;
import net.minecraft.world.InteractionResult;
import net.minecraft.world.entity.EntitySpawnReason;
import net.minecraft.world.entity.player.Player;
import net.minecraft.world.item.Item;
import net.minecraft.world.item.context.UseOnContext;
import net.minecraft.world.level.Level;
import net.minecraft.world.phys.Vec3;

public class VehicleSpawnItem extends Item {
    public VehicleSpawnItem(Properties properties) {
        super(properties);
    }

    @Override
    public InteractionResult useOn(UseOnContext context) {
        if (context.getClickedFace() != Direction.UP) {
            return InteractionResult.FAIL;
        }
        Level level = context.getLevel();
        if (level.isClientSide()) {
            return InteractionResult.SUCCESS;
        }

        PickupTruckEntity truck = ModEntities.PICKUP_TRUCK.create(level, EntitySpawnReason.SPAWN_ITEM_USE);
        if (truck == null) {
            return InteractionResult.FAIL;
        }

        Player player = context.getPlayer();
        Vec3 hit = context.getClickLocation();
        float yaw = player == null ? 0.0F : player.getYRot();
        truck.snapTo(hit.x, hit.y + 0.05, hit.z, yaw, 0.0F);

        if (!level.noCollision(truck)) {
            if (player != null) {
                player.displayClientMessage(Component.translatable("message.garasiku.no_space"), true);
            }
            return InteractionResult.FAIL;
        }

        level.addFreshEntity(truck);
        context.getItemInHand().consume(1, player);
        return InteractionResult.SUCCESS;
    }
}
EOF

cat > "$J/network/VehicleKeyPayload.java" << 'EOF'
package id.garasiku.network;

import id.garasiku.Garasiku;
import net.minecraft.network.RegistryFriendlyByteBuf;
import net.minecraft.network.codec.ByteBufCodecs;
import net.minecraft.network.codec.StreamCodec;
import net.minecraft.network.protocol.common.custom.CustomPacketPayload;

public record VehicleKeyPayload(int action) implements CustomPacketPayload {
    public static final int ENGINE = 0;
    public static final int HORN = 1;
    public static final int LIGHTS = 2;

    public static final Type<VehicleKeyPayload> TYPE = new Type<>(Garasiku.id("vehicle_key"));
    public static final StreamCodec<RegistryFriendlyByteBuf, VehicleKeyPayload> CODEC =
            StreamCodec.composite(ByteBufCodecs.VAR_INT, VehicleKeyPayload::action, VehicleKeyPayload::new);

    @Override
    public Type<? extends CustomPacketPayload> type() {
        return TYPE;
    }
}
EOF

cat > "$J/network/ModNetworking.java" << 'EOF'
package id.garasiku.network;

import id.garasiku.entity.PickupTruckEntity;
import net.fabricmc.fabric.api.networking.v1.PayloadTypeRegistry;
import net.fabricmc.fabric.api.networking.v1.ServerPlayNetworking;
import net.minecraft.server.level.ServerPlayer;

public final class ModNetworking {
    public static void init() {
        PayloadTypeRegistry.playC2S().register(VehicleKeyPayload.TYPE, VehicleKeyPayload.CODEC);
        ServerPlayNetworking.registerGlobalReceiver(VehicleKeyPayload.TYPE, (payload, context) -> {
            ServerPlayer player = context.player();
            // hanya supir (penumpang pertama) yang boleh menekan tombol
            if (player.getVehicle() instanceof PickupTruckEntity truck && truck.getFirstPassenger() == player) {
                truck.handleKey(payload.action());
            }
        });
    }

    private ModNetworking() {
    }
}
EOF

echo "Bagian 1 terpasang."
# ===== AKHIR BAGIAN 1 =====
# ===== BAGIAN 2 =====
mkdir -p "$J/entity"

cat > "$J/entity/PickupTruckEntity.java" << 'EOF'
package id.garasiku.entity;

import id.garasiku.network.VehicleKeyPayload;
import id.garasiku.registry.ModItems;
import net.minecraft.network.chat.Component;
import net.minecraft.network.syncher.EntityDataAccessor;
import net.minecraft.network.syncher.EntityDataSerializers;
import net.minecraft.network.syncher.SynchedEntityData;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.server.level.ServerPlayer;
import net.minecraft.sounds.SoundEvents;
import net.minecraft.util.Mth;
import net.minecraft.world.InteractionHand;
import net.minecraft.world.InteractionResult;
import net.minecraft.world.damagesource.DamageSource;
import net.minecraft.world.entity.Entity;
import net.minecraft.world.entity.EntityDimensions;
import net.minecraft.world.entity.EntityType;
import net.minecraft.world.entity.InterpolationHandler;
import net.minecraft.world.entity.LivingEntity;
import net.minecraft.world.entity.MoverType;
import net.minecraft.world.entity.Pose;
import net.minecraft.world.entity.player.Input;
import net.minecraft.world.entity.player.Player;
import net.minecraft.world.item.ItemStack;
import net.minecraft.world.level.Level;
import net.minecraft.world.level.storage.ValueInput;
import net.minecraft.world.level.storage.ValueOutput;
import net.minecraft.world.phys.AABB;
import net.minecraft.world.phys.Vec3;

public class PickupTruckEntity extends Entity {
    public static final float MAX_FUEL = 100.0F;
    public static final float MAX_HEALTH = 100.0F;
    private static final float START_FUEL = 25.0F;

    // satuan kecepatan: blok per tick (0.7 = sekitar 50 km/jam)
    private static final float MAX_FORWARD = 0.7F;
    private static final float MAX_REVERSE = 0.25F;
    private static final float ACCELERATION = 0.014F;
    private static final float BRAKE = 0.035F;
    private static final float TURN_RATE = 4.5F;
    private static final float WHEEL_RADIUS = 0.4F;

    private static final EntityDataAccessor<Boolean> ENGINE =
            SynchedEntityData.defineId(PickupTruckEntity.class, EntityDataSerializers.BOOLEAN);
    private static final EntityDataAccessor<Boolean> LIGHTS =
            SynchedEntityData.defineId(PickupTruckEntity.class, EntityDataSerializers.BOOLEAN);
    private static final EntityDataAccessor<Float> FUEL =
            SynchedEntityData.defineId(PickupTruckEntity.class, EntityDataSerializers.FLOAT);
    private static final EntityDataAccessor<Float> HEALTH =
            SynchedEntityData.defineId(PickupTruckEntity.class, EntityDataSerializers.FLOAT);
    private static final EntityDataAccessor<Float> SPEED =
            SynchedEntityData.defineId(PickupTruckEntity.class, EntityDataSerializers.FLOAT);
    private static final EntityDataAccessor<Float> STEER =
            SynchedEntityData.defineId(PickupTruckEntity.class, EntityDataSerializers.FLOAT);

    private final InterpolationHandler interpolation = new InterpolationHandler(this, 3);
    private int hornCooldown;

    // hanya untuk animasi di client
    private float wheelSpin;
    private float wheelSpinOld;
    private float steerVisual;
    private float steerVisualOld;

    public PickupTruckEntity(EntityType<? extends PickupTruckEntity> type, Level level) {
        super(type, level);
        this.blocksBuilding = true;
    }

    @Override
    protected void defineSynchedData(SynchedEntityData.Builder builder) {
        builder.define(ENGINE, false);
        builder.define(LIGHTS, false);
        builder.define(FUEL, START_FUEL);
        builder.define(HEALTH, MAX_HEALTH);
        builder.define(SPEED, 0.0F);
        builder.define(STEER, 0.0F);
    }

    public float getFuel() {
        return entityData.get(FUEL);
    }

    private void setFuel(float value) {
        entityData.set(FUEL, Mth.clamp(value, 0.0F, MAX_FUEL));
    }

    public float getHealth() {
        return entityData.get(HEALTH);
    }

    private void setHealth(float value) {
        entityData.set(HEALTH, Mth.clamp(value, 0.0F, MAX_HEALTH));
    }

    public float getSpeed() {
        return entityData.get(SPEED);
    }

    public boolean isEngineOn() {
        return entityData.get(ENGINE);
    }

    public boolean isLightsOn() {
        return entityData.get(LIGHTS);
    }

    public float getSteer(float partialTick) {
        return Mth.lerp(partialTick, steerVisualOld, steerVisual);
    }

    public float getWheelSpin(float partialTick) {
        return Mth.lerp(partialTick, wheelSpinOld, wheelSpin);
    }

    @Override
    public InterpolationHandler getInterpolation() {
        return interpolation;
    }

    @Override
    public void tick() {
        super.tick();
        if (level().isClientSide()) {
            interpolation.interpolate();
            wheelSpinOld = wheelSpin;
            wheelSpin += getSpeed() / WHEEL_RADIUS;
            steerVisualOld = steerVisual;
            steerVisual = Mth.lerp(0.5F, steerVisual, entityData.get(STEER));
        } else {
            drive((ServerLevel) level());
        }
    }

    private void drive(ServerLevel level) {
        if (hornCooldown > 0) {
            hornCooldown--;
        }

        Input input = getFirstPassenger() instanceof ServerPlayer driver ? driver.getLastClientInput() : Input.EMPTY;
        boolean engine = isEngineOn();
        float speed = getSpeed();

        if (input.forward() && !input.backward()) {
            if (speed < 0.0F) {
                speed = Math.min(0.0F, speed + BRAKE);
            } else if (engine) {
                speed = Math.min(MAX_FORWARD, speed + ACCELERATION * (1.0F - 0.6F * speed / MAX_FORWARD));
            } else {
                speed *= 0.96F;
            }
        } else if (input.backward() && !input.forward()) {
            if (speed > 0.0F) {
                speed = Math.max(0.0F, speed - BRAKE);
            } else if (engine) {
                speed = Math.max(-MAX_REVERSE, speed - ACCELERATION * 0.7F);
            } else {
                speed *= 0.96F;
            }
        } else {
            // tanpa supir dianggap rem tangan
            speed *= getFirstPassenger() == null ? 0.85F : 0.975F;
            if (Math.abs(speed) < 0.005F) {
                speed = 0.0F;
            }
        }

        if (isInWater()) {
            speed *= 0.9F;
        }
        if (isUnderWater() && engine) {
            entityData.set(ENGINE, false);
            engine = false;
        }

        float target = 0.0F;
        if (input.left()) {
            target -= 1.0F;
        }
        if (input.right()) {
            target += 1.0F;
        }
        float steer = Mth.approach(entityData.get(STEER), target, 0.15F);
        entityData.set(STEER, steer);

        if (speed != 0.0F) {
            float grip = Mth.clamp(Math.abs(speed) / 0.25F, 0.0F, 1.0F);
            float highSpeed = 1.0F - 0.4F * Math.abs(speed) / MAX_FORWARD;
            setYRot(getYRot() + steer * TURN_RATE * grip * highSpeed * Math.signum(speed));
        }

        applyGravity();
        Vec3 forward = Vec3.directionFromRotation(0.0F, getYRot());
        setDeltaMovement(forward.x * speed, getDeltaMovement().y, forward.z * speed);
        move(MoverType.SELF, getDeltaMovement());

        if (horizontalCollision) {
            if (Math.abs(speed) > 0.45F) {
                playSound(SoundEvents.ANVIL_LAND, 0.5F, 0.6F);
                damage(level, Math.abs(speed) * 12.0F);
                if (isRemoved()) {
                    return;
                }
            }
            speed *= 0.4F;
        }
        entityData.set(SPEED, speed);

        if (engine) {
            setFuel(getFuel() - 0.001F - 0.012F * Math.abs(speed) / MAX_FORWARD);
            if (getFuel() <= 0.0F) {
                entityData.set(ENGINE, false);
                message(getFirstPassenger(), "no_fuel");
            } else if (tickCount % 4 == 0) {
                playSound(SoundEvents.NOTE_BLOCK_BASS.value(), 0.25F, 0.5F + Math.abs(speed) * 0.7F);
            }
        }
    }

    public void handleKey(int action) {
        switch (action) {
            case VehicleKeyPayload.ENGINE -> toggleEngine();
            case VehicleKeyPayload.HORN -> {
                if (hornCooldown == 0) {
                    hornCooldown = 10;
                    playSound(SoundEvents.NOTE_BLOCK_DIDGERIDOO.value(), 3.0F, 1.2F);
                    playSound(SoundEvents.NOTE_BLOCK_DIDGERIDOO.value(), 3.0F, 1.5F);
                }
            }
            case VehicleKeyPayload.LIGHTS -> {
                boolean on = !isLightsOn();
                entityData.set(LIGHTS, on);
                playSound(SoundEvents.LEVER_CLICK, 0.6F, on ? 1.2F : 0.9F);
                message(getFirstPassenger(), on ? "lights_on" : "lights_off");
            }
            default -> {
            }
        }
    }

    private void toggleEngine() {
        if (isEngineOn()) {
            entityData.set(ENGINE, false);
            message(getFirstPassenger(), "engine_off");
        } else if (getFuel() <= 0.0F || isUnderWater()) {
            message(getFirstPassenger(), "no_fuel");
        } else {
            entityData.set(ENGINE, true);
            playSound(SoundEvents.FLINTANDSTEEL_USE, 1.0F, 0.6F);
            message(getFirstPassenger(), "engine_on");
        }
    }

    private static void message(Entity target, String key) {
        if (target instanceof Player player) {
            player.displayClientMessage(Component.translatable("message.garasiku." + key), true);
        }
    }

    @Override
    public InteractionResult interact(Player player, InteractionHand hand) {
        ItemStack stack = player.getItemInHand(hand);
        boolean client = level().isClientSide();

        if (stack.is(ModItems.FUEL_CAN)) {
            if (!client) {
                if (getFuel() >= MAX_FUEL - 0.5F) {
                    message(player, "fuel_full");
                } else {
                    setFuel(getFuel() + 25.0F);
                    stack.consume(1, player);
                    playSound(SoundEvents.BUCKET_EMPTY, 1.0F, 1.0F);
                    message(player, "refueled");
                }
            }
            return InteractionResult.SUCCESS;
        }

        if (stack.is(ModItems.REPAIR_KIT)) {
            if (!client) {
                if (getHealth() >= MAX_HEALTH) {
                    message(player, "health_full");
                } else {
                    setHealth(getHealth() + 25.0F);
                    stack.consume(1, player);
                    playSound(SoundEvents.ANVIL_USE, 0.7F, 1.3F);
                    message(player, "repaired");
                }
            }
            return InteractionResult.SUCCESS;
        }

        if (player.isSecondaryUseActive() || !canAddPassenger(player)) {
            return InteractionResult.PASS;
        }
        if (!client && player.startRiding(this)) {
            playSound(SoundEvents.IRON_DOOR_OPEN, 0.8F, 1.2F);
        }
        return InteractionResult.SUCCESS;
    }

    @Override
    protected boolean canAddPassenger(Entity passenger) {
        return getPassengers().size() < 2 && !isUnderWater();
    }

    @Override
    protected void removePassenger(Entity passenger) {
        super.removePassenger(passenger);
        if (!level().isClientSide() && !isRemoved()) {
            playSound(SoundEvents.IRON_DOOR_CLOSE, 0.8F, 1.2F);
        }
    }

    @Override
    protected Vec3 getPassengerAttachmentPoint(Entity passenger, EntityDimensions dimensions, float scale) {
        // indeks 0 = supir (kanan), indeks 1 = penumpang (kiri)
        double x = getPassengers().indexOf(passenger) <= 0 ? -0.45 : 0.45;
        return new Vec3(x, 0.75, 0.25).yRot(-getYRot() * Mth.DEG_TO_RAD);
    }

    @Override
    protected void positionRider(Entity passenger, Entity.MoveFunction moveFunction) {
        super.positionRider(passenger, moveFunction);
        if (level().isClientSide()) {
            float turned = Mth.wrapDegrees(getYRot() - yRotO);
            passenger.setYRot(passenger.getYRot() + turned);
            passenger.setYHeadRot(passenger.getYHeadRot() + turned);
        }
    }

    @Override
    public Vec3 getDismountLocationForPassenger(LivingEntity passenger) {
        Vec3 local = passenger.position().subtract(position()).yRot(getYRot() * Mth.DEG_TO_RAD);
        double side = local.x > 0.0 ? 1.0 : -1.0;
        for (double direction : new double[] {side, -side}) {
            Vec3 offset = new Vec3(direction * 1.8, 0.1, 0.25).yRot(-getYRot() * Mth.DEG_TO_RAD);
            Vec3 pos = position().add(offset);
            AABB box = passenger.getDimensions(Pose.STANDING).makeBoundingBox(pos);
            if (level().noCollision(passenger, box)) {
                return pos;
            }
        }
        return super.getDismountLocationForPassenger(passenger);
    }

    @Override
    public boolean hurtServer(ServerLevel level, DamageSource source, float amount) {
        if (isRemoved() || isInvulnerableToBase(source)) {
            return false;
        }
        Entity attacker = source.getEntity();
        if (attacker != null && hasPassenger(attacker)) {
            return false;
        }
        // creative + jongkok + pukul = hapus langsung
        if (attacker instanceof Player player && player.getAbilities().instabuild && player.isShiftKeyDown()) {
            ejectPassengers();
            discard();
            return true;
        }
        playSound(SoundEvents.ANVIL_LAND, 0.3F, 1.6F);
        damage(level, amount * 3.0F);
        return true;
    }

    private void damage(ServerLevel level, float amount) {
        setHealth(getHealth() - amount);
        if (getHealth() <= 0.0F) {
            ejectPassengers();
            spawnAtLocation(level, new ItemStack(ModItems.PICKUP_TRUCK));
            discard();
        }
    }

    @Override
    public boolean isPickable() {
        return !isRemoved();
    }

    @Override
    public boolean canBeCollidedWith(Entity entity) {
        return !isRemoved();
    }

    @Override
    public float maxUpStep() {
        return 1.05F;
    }

    @Override
    protected double getDefaultGravity() {
        return 0.08;
    }

    @Override
    public ItemStack getPickResult() {
        return new ItemStack(ModItems.PICKUP_TRUCK);
    }

    @Override
    protected void readAdditionalSaveData(ValueInput input) {
        setFuel(input.getFloatOr("Fuel", START_FUEL));
        setHealth(input.getFloatOr("Health", MAX_HEALTH));
        entityData.set(LIGHTS, input.getBooleanOr("Lights", false));
    }

    @Override
    protected void addAdditionalSaveData(ValueOutput output) {
        output.putFloat("Fuel", getFuel());
        output.putFloat("Health", getHealth());
        output.putBoolean("Lights", isLightsOn());
    }
}
EOF

echo "Bagian 2 terpasang."
# ===== AKHIR BAGIAN 2 =====
# ===== BAGIAN 3 =====
mkdir -p "$J/client"

cat > "$J/client/GarasikuClient.java" << 'EOF'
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
        EntityRendererRegistry.register(ModEntities.PICKUP_TRUCK, PickupTruckRenderer::new);
        VehicleKeys.init();
        HudElementRegistry.addLast(Garasiku.id("truck_hud"), TruckHud::render);
    }
}
EOF

cat > "$J/client/PickupTruckRenderState.java" << 'EOF'
package id.garasiku.client;

import net.minecraft.client.renderer.entity.state.EntityRenderState;

public class PickupTruckRenderState extends EntityRenderState {
    public float yaw;
    public float wheelSpin;
    public float steer;
    public boolean lights;
}
EOF

cat > "$J/client/PickupTruckModel.java" << 'EOF'
package id.garasiku.client;

import net.minecraft.client.model.EntityModel;
import net.minecraft.client.model.geom.ModelPart;
import net.minecraft.client.model.geom.PartPose;
import net.minecraft.client.model.geom.builders.CubeListBuilder;
import net.minecraft.client.model.geom.builders.LayerDefinition;
import net.minecraft.client.model.geom.builders.MeshDefinition;
import net.minecraft.client.model.geom.builders.PartDefinition;

/**
 * Satuan 1/16 blok. +Z = depan, -Y = atas, +X = kanan supir.
 */
public class PickupTruckModel extends EntityModel<PickupTruckRenderState> {
    private final ModelPart frontRight;
    private final ModelPart frontLeft;
    private final ModelPart rearRight;
    private final ModelPart rearLeft;

    public PickupTruckModel(ModelPart root) {
        super(root);
        this.frontRight = root.getChild("wheel_fr");
        this.frontLeft = root.getChild("wheel_fl");
        this.rearRight = root.getChild("wheel_rr");
        this.rearLeft = root.getChild("wheel_rl");
    }

    public static LayerDefinition createBodyLayer() {
        MeshDefinition mesh = new MeshDefinition();
        PartDefinition root = mesh.getRoot();

        // bodi merah
        root.addOrReplaceChild("red", CubeListBuilder.create().texOffs(0, 0)
                // kap mesin
                .addBox(-15, -22, 14, 30, 9, 16)
                // pintu, dinding belakang, sekat depan
                .addBox(-15, -22, -12, 2, 9, 26)
                .addBox(13, -22, -12, 2, 9, 26)
                .addBox(-13, -24, -12, 26, 11, 2)
                .addBox(-13, -24, 12, 26, 11, 2)
                // atap
                .addBox(-15, -38, -12, 30, 2, 24)
                // tiang kabin double cabin
                .addBox(-15, -36, 10, 2, 14, 2)
                .addBox(13, -36, 10, 2, 14, 2)
                .addBox(-15, -36, 0, 2, 14, 2)
                .addBox(13, -36, 0, 2, 14, 2)
                .addBox(-15, -36, -12, 2, 14, 2)
                .addBox(13, -36, -12, 2, 14, 2)
                // bak belakang
                .addBox(-15, -22, -32, 2, 9, 20)
                .addBox(13, -22, -32, 2, 9, 20)
                .addBox(-13, -22, -32, 26, 9, 2),
                PartPose.ZERO);

        // sasis dan detail hitam
        root.addOrReplaceChild("dark", CubeListBuilder.create().texOffs(0, 96)
                .addBox(-10, -13, -30, 20, 6, 60)
                .addBox(-13, -14, -10, 26, 1, 22)
                .addBox(-13, -15, -30, 26, 2, 18)
                .addBox(-13, -25, 10, 26, 2, 2)
                .addBox(5, -26, 8, 6, 5, 1)
                .addBox(-18, -27, 11, 3, 4, 2)
                .addBox(15, -27, 11, 3, 4, 2),
                PartPose.ZERO);

        root.addOrReplaceChild("chrome", CubeListBuilder.create().texOffs(0, 176)
                .addBox(-16, -16, 30, 32, 4, 2)
                .addBox(-16, -16, -34, 32, 4, 2)
                .addBox(-8, -20, 30, 16, 4, 1),
                PartPose.ZERO);

        root.addOrReplaceChild("headlights", CubeListBuilder.create().texOffs(224, 176)
                .addBox(-14, -20, 30, 5, 3, 1)
                .addBox(9, -20, 30, 5, 3, 1),
                PartPose.ZERO);

        root.addOrReplaceChild("taillights", CubeListBuilder.create().texOffs(224, 192)
                .addBox(-15, -21, -33, 3, 4, 1)
                .addBox(12, -21, -33, 3, 4, 1),
                PartPose.ZERO);

        root.addOrReplaceChild("seats", CubeListBuilder.create().texOffs(0, 208)
                .addBox(-12, -26, -2, 10, 12, 2)
                .addBox(2, -26, -2, 10, 12, 2)
                .addBox(-12, -15, 0, 24, 1, 8)
                .addBox(-12, -26, -10, 24, 12, 2),
                PartPose.ZERO);

        wheel(root, "wheel_fr", 14, 21, 3);
        wheel(root, "wheel_fl", -14, 21, -4);
        wheel(root, "wheel_rr", 14, -21, 3);
        wheel(root, "wheel_rl", -14, -21, -4);

        return LayerDefinition.create(mesh, 256, 256);
    }

    private static void wheel(PartDefinition root, String name, float x, float z, float hubX) {
        PartDefinition wheel = root.addOrReplaceChild(name, CubeListBuilder.create()
                .texOffs(128, 176).addBox(-3, -5, -5, 6, 10, 10),
                PartPose.offset(x, -6, z));
        // kotak kedua diputar 45 derajat supaya ban terlihat bulat
        wheel.addOrReplaceChild("round", CubeListBuilder.create()
                .texOffs(128, 176).addBox(-2.9F, -5, -5, 5.8F, 10, 10),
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
        float spin = -state.wheelSpin;
        frontRight.xRot = spin;
        frontLeft.xRot = spin;
        rearRight.xRot = spin;
        rearLeft.xRot = spin;

        float turn = state.steer * 0.5F;
        frontRight.yRot = turn;
        frontLeft.yRot = turn;
    }
}
EOF

cat > "$J/client/PickupTruckRenderer.java" << 'EOF'
package id.garasiku.client;

import com.mojang.blaze3d.vertex.PoseStack;
import com.mojang.math.Axis;
import id.garasiku.Garasiku;
import id.garasiku.entity.PickupTruckEntity;
import net.minecraft.client.renderer.LightTexture;
import net.minecraft.client.renderer.SubmitNodeCollector;
import net.minecraft.client.renderer.entity.EntityRenderer;
import net.minecraft.client.renderer.entity.EntityRendererProvider;
import net.minecraft.client.renderer.rendertype.RenderTypes;
import net.minecraft.client.renderer.state.CameraRenderState;
import net.minecraft.client.renderer.texture.OverlayTexture;
import net.minecraft.resources.Identifier;
import net.minecraft.world.phys.AABB;

public class PickupTruckRenderer extends EntityRenderer<PickupTruckEntity, PickupTruckRenderState> {
    private static final Identifier TEXTURE = Garasiku.id("textures/entity/pickup_truck.png");
    private static final Identifier LIGHTS = Garasiku.id("textures/entity/pickup_truck_lights.png");

    private final PickupTruckModel model;

    public PickupTruckRenderer(EntityRendererProvider.Context context) {
        super(context);
        this.model = new PickupTruckModel(context.bakeLayer(GarasikuClient.PICKUP_LAYER));
        this.shadowRadius = 1.4F;
    }

    @Override
    public PickupTruckRenderState createRenderState() {
        return new PickupTruckRenderState();
    }

    @Override
    public void extractRenderState(PickupTruckEntity entity, PickupTruckRenderState state, float partialTick) {
        super.extractRenderState(entity, state, partialTick);
        state.yaw = entity.getYRot(partialTick);
        state.wheelSpin = entity.getWheelSpin(partialTick);
        state.steer = entity.getSteer(partialTick);
        state.lights = entity.isLightsOn();
    }

    @Override
    public void submit(PickupTruckRenderState state, PoseStack poseStack, SubmitNodeCollector collector,
                       CameraRenderState camera) {
        poseStack.pushPose();
        poseStack.mulPose(Axis.YP.rotationDegrees(-state.yaw));
        poseStack.scale(-1.0F, -1.0F, 1.0F);

        collector.submitModel(model, state, poseStack, RenderTypes.entityCutoutNoCull(TEXTURE),
                state.lightCoords, OverlayTexture.NO_OVERLAY, state.outlineColor, null);
        if (state.lights) {
            collector.order(1).submitModel(model, state, poseStack, RenderTypes.eyes(LIGHTS),
                    LightTexture.FULL_BRIGHT, OverlayTexture.NO_OVERLAY, 0, null);
        }

        poseStack.popPose();
        super.submit(state, poseStack, collector, camera);
    }

    @Override
    protected AABB getBoundingBoxForCulling(PickupTruckEntity entity) {
        // modelnya lebih panjang dari hitbox
        return super.getBoundingBoxForCulling(entity).inflate(1.5);
    }
}
EOF

cat > "$J/client/VehicleKeys.java" << 'EOF'
package id.garasiku.client;

import com.mojang.blaze3d.platform.InputConstants;
import id.garasiku.Garasiku;
import id.garasiku.entity.PickupTruckEntity;
import id.garasiku.network.VehicleKeyPayload;
import net.fabricmc.fabric.api.client.event.lifecycle.v1.ClientTickEvents;
import net.fabricmc.fabric.api.client.keybinding.v1.KeyBindingHelper;
import net.fabricmc.fabric.api.client.networking.v1.ClientPlayNetworking;
import net.minecraft.client.KeyMapping;
import net.minecraft.client.Minecraft;
import org.lwjgl.glfw.GLFW;

public final class VehicleKeys {
    public static void init() {
        KeyMapping.Category category = KeyMapping.Category.register(Garasiku.id("main"));
        KeyMapping engine = register("key.garasiku.engine", GLFW.GLFW_KEY_R, category);
        KeyMapping horn = register("key.garasiku.horn", GLFW.GLFW_KEY_H, category);
        KeyMapping lights = register("key.garasiku.lights", GLFW.GLFW_KEY_L, category);

        ClientTickEvents.END_CLIENT_TICK.register(client -> {
            poll(client, engine, VehicleKeyPayload.ENGINE);
            poll(client, horn, VehicleKeyPayload.HORN);
            poll(client, lights, VehicleKeyPayload.LIGHTS);
        });
    }

    private static KeyMapping register(String name, int key, KeyMapping.Category category) {
        return KeyBindingHelper.registerKeyBinding(
                new KeyMapping(name, InputConstants.Type.KEYSYM, key, category));
    }

    private static void poll(Minecraft client, KeyMapping key, int action) {
        while (key.consumeClick()) {
            if (client.player != null && client.player.getVehicle() instanceof PickupTruckEntity) {
                ClientPlayNetworking.send(new VehicleKeyPayload(action));
            }
        }
    }

    private VehicleKeys() {
    }
}
EOF

cat > "$J/client/TruckHud.java" << 'EOF'
package id.garasiku.client;

import id.garasiku.entity.PickupTruckEntity;
import net.minecraft.client.DeltaTracker;
import net.minecraft.client.Minecraft;
import net.minecraft.client.gui.GuiGraphics;
import net.minecraft.network.chat.Component;

public final class TruckHud {
    public static void render(GuiGraphics graphics, DeltaTracker delta) {
        Minecraft client = Minecraft.getInstance();
        if (client.player == null
                || !(client.player.getVehicle() instanceof PickupTruckEntity truck)
                || truck.getFirstPassenger() != client.player) {
            return;
        }

        int x = graphics.guiWidth() - 118;
        int y = graphics.guiHeight() - 78;
        graphics.fill(x, y, x + 112, y + 72, 0xA0000000);

        int kmh = Math.round(Math.abs(truck.getSpeed()) * 72.0F);
        String gear = truck.getSpeed() < -0.001F ? " R" : "";
        graphics.drawString(client.font, kmh + " km/h" + gear, x + 6, y + 6, 0xFFFFFFFF, true);

        Component status = Component.translatable(
                truck.isEngineOn() ? "hud.garasiku.engine_on" : "hud.garasiku.engine_off");
        graphics.drawString(client.font, status, x + 6, y + 18,
                truck.isEngineOn() ? 0xFF55FF55 : 0xFFAAAAAA, true);

        float fuel = truck.getFuel() / PickupTruckEntity.MAX_FUEL;
        bar(graphics, client, "hud.garasiku.fuel", x + 6, y + 32, fuel, fuel < 0.2F ? 0xFFFF4040 : 0xFFFFC030);
        float health = truck.getHealth() / PickupTruckEntity.MAX_HEALTH;
        bar(graphics, client, "hud.garasiku.health", x + 6, y + 52, health, 0xFF40D060);
    }

    private static void bar(GuiGraphics graphics, Minecraft client, String key, int x, int y,
                            float ratio, int color) {
        Component label = Component.translatable(key, Math.round(ratio * 100.0F));
        graphics.drawString(client.font, label, x, y, 0xFFFFFFFF, true);
        graphics.fill(x, y + 11, x + 100, y + 15, 0xFF404040);
        graphics.fill(x, y + 11, x + Math.round(ratio * 100.0F), y + 15, color);
    }

    private TruckHud() {
    }
}
EOF

echo "Bagian 3 terpasang."
# ===== AKHIR BAGIAN 3 =====
# ===== BAGIAN 4 =====
R=src/main/resources
A=$R/assets/garasiku
D=$R/data/garasiku
mkdir -p "$A/lang" "$A/items" "$A/models/item" "$A/textures/item" "$A/textures/entity" "$D/recipe"

cat > "$A/lang/en_us.json" << 'EOF'
{
  "itemGroup.garasiku": "Garasiku Vehicles",
  "entity.garasiku.pickup_truck": "Red Pickup Truck",
  "item.garasiku.pickup_truck": "Red Pickup Truck",
  "item.garasiku.wheel": "Wheel",
  "item.garasiku.engine": "Engine",
  "item.garasiku.truck_body": "Truck Body",
  "item.garasiku.fuel_can": "Fuel Can",
  "item.garasiku.repair_kit": "Repair Kit",
  "message.garasiku.no_space": "Not enough space",
  "message.garasiku.no_fuel": "Cannot run: out of fuel or flooded",
  "message.garasiku.engine_on": "Engine started",
  "message.garasiku.engine_off": "Engine stopped",
  "message.garasiku.lights_on": "Headlights on",
  "message.garasiku.lights_off": "Headlights off",
  "message.garasiku.fuel_full": "Tank is already full",
  "message.garasiku.refueled": "Refueled +25",
  "message.garasiku.health_full": "Vehicle is not damaged",
  "message.garasiku.repaired": "Repaired +25",
  "key.category.garasiku.main": "Garasiku",
  "key.garasiku.engine": "Engine on/off",
  "key.garasiku.horn": "Horn",
  "key.garasiku.lights": "Headlights",
  "hud.garasiku.fuel": "Fuel %s%%",
  "hud.garasiku.health": "Condition %s%%",
  "hud.garasiku.engine_on": "Engine ON",
  "hud.garasiku.engine_off": "Engine OFF (R)"
}
EOF

cat > "$A/lang/id_id.json" << 'EOF'
{
  "itemGroup.garasiku": "Kendaraan Garasiku",
  "entity.garasiku.pickup_truck": "Pickup Merah",
  "item.garasiku.pickup_truck": "Pickup Merah",
  "item.garasiku.wheel": "Roda",
  "item.garasiku.engine": "Mesin",
  "item.garasiku.truck_body": "Bodi Truk",
  "item.garasiku.fuel_can": "Jeriken Bensin",
  "item.garasiku.repair_kit": "Alat Perbaikan",
  "message.garasiku.no_space": "Tempatnya tidak cukup",
  "message.garasiku.no_fuel": "Mesin tidak bisa hidup: bensin habis atau terendam",
  "message.garasiku.engine_on": "Mesin menyala",
  "message.garasiku.engine_off": "Mesin mati",
  "message.garasiku.lights_on": "Lampu depan menyala",
  "message.garasiku.lights_off": "Lampu depan mati",
  "message.garasiku.fuel_full": "Tangki sudah penuh",
  "message.garasiku.refueled": "Bensin terisi +25",
  "message.garasiku.health_full": "Kendaraan tidak rusak",
  "message.garasiku.repaired": "Diperbaiki +25",
  "key.category.garasiku.main": "Garasiku",
  "key.garasiku.engine": "Mesin nyala/mati",
  "key.garasiku.horn": "Klakson",
  "key.garasiku.lights": "Lampu depan",
  "hud.garasiku.fuel": "Bensin %s%%",
  "hud.garasiku.health": "Kondisi %s%%",
  "hud.garasiku.engine_on": "Mesin HIDUP",
  "hud.garasiku.engine_off": "Mesin MATI (R)"
}
EOF

for n in pickup_truck wheel engine truck_body fuel_can repair_kit; do
cat > "$A/items/$n.json" << EOF
{
  "model": {
    "type": "minecraft:model",
    "model": "garasiku:item/$n"
  }
}
EOF
cat > "$A/models/item/$n.json" << EOF
{
  "parent": "minecraft:item/generated",
  "textures": {
    "layer0": "garasiku:item/$n"
  }
}
EOF
done

cat > "$D/recipe/wheel.json" << 'EOF'
{
  "type": "minecraft:crafting_shaped",
  "category": "misc",
  "pattern": [" K ", "KIK", " K "],
  "key": {
    "K": "minecraft:dried_kelp",
    "I": "minecraft:iron_ingot"
  },
  "result": { "id": "garasiku:wheel", "count": 1 }
}
EOF

cat > "$D/recipe/engine.json" << 'EOF'
{
  "type": "minecraft:crafting_shaped",
  "category": "misc",
  "pattern": ["IRI", "IPI", "IFI"],
  "key": {
    "I": "minecraft:iron_ingot",
    "R": "minecraft:redstone",
    "P": "minecraft:piston",
    "F": "minecraft:furnace"
  },
  "result": { "id": "garasiku:engine", "count": 1 }
}
EOF

cat > "$D/recipe/truck_body.json" << 'EOF'
{
  "type": "minecraft:crafting_shaped",
  "category": "misc",
  "pattern": ["GGG", "IRI", "III"],
  "key": {
    "G": "minecraft:glass_pane",
    "I": "minecraft:iron_ingot",
    "R": "minecraft:red_dye"
  },
  "result": { "id": "garasiku:truck_body", "count": 1 }
}
EOF

cat > "$D/recipe/fuel_can.json" << 'EOF'
{
  "type": "minecraft:crafting_shaped",
  "category": "misc",
  "pattern": [" N ", "ICI", " I "],
  "key": {
    "N": "minecraft:iron_nugget",
    "I": "minecraft:iron_ingot",
    "C": "minecraft:coal_block"
  },
  "result": { "id": "garasiku:fuel_can", "count": 1 }
}
EOF

cat > "$D/recipe/repair_kit.json" << 'EOF'
{
  "type": "minecraft:crafting_shapeless",
  "category": "misc",
  "ingredients": [
    "minecraft:iron_ingot",
    "minecraft:iron_ingot",
    "minecraft:redstone",
    "minecraft:leather"
  ],
  "result": { "id": "garasiku:repair_kit", "count": 1 }
}
EOF

cat > "$D/recipe/pickup_truck.json" << 'EOF'
{
  "type": "minecraft:crafting_shaped",
  "category": "misc",
  "pattern": ["WBW", " E ", "W W"],
  "key": {
    "W": "garasiku:wheel",
    "B": "garasiku:truck_body",
    "E": "garasiku:engine"
  },
  "result": { "id": "garasiku:pickup_truck", "count": 1 }
}
EOF

python3 -c "import PIL" 2>/dev/null || python3 -m pip install pillow

python3 << 'EOF'
import random
from PIL import Image, ImageDraw

random.seed(7)
A = "src/main/resources/assets/garasiku"

def fill(img, box, color, noise=6):
    px = img.load()
    for y in range(box[1], box[3]):
        for x in range(box[0], box[2]):
            n = random.randint(-noise, noise)
            px[x, y] = tuple(max(0, min(255, c + n)) for c in color) + (255,)

# tekstur kendaraan
tex = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
fill(tex, (0, 0, 256, 96), (190, 30, 34))
fill(tex, (0, 96, 256, 176), (38, 38, 42))
fill(tex, (0, 176, 128, 208), (178, 184, 192))
fill(tex, (128, 176, 192, 208), (24, 24, 26))
fill(tex, (192, 176, 224, 192), (205, 208, 214))
fill(tex, (224, 176, 256, 192), (235, 232, 200), 3)
fill(tex, (224, 192, 256, 208), (120, 14, 14), 3)
fill(tex, (0, 208, 128, 256), (150, 112, 76))
tex.save(A + "/textures/entity/pickup_truck.png")

# lapisan lampu menyala
lights = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
fill(lights, (224, 176, 256, 192), (255, 250, 205), 0)
fill(lights, (224, 192, 256, 208), (255, 40, 30), 0)
lights.save(A + "/textures/entity/pickup_truck_lights.png")

BLACK = (25, 25, 28, 255)
RED = (195, 32, 36, 255)
GREY = (165, 170, 180, 255)
DARK = (80, 84, 92, 255)
GLASS = (150, 205, 235, 255)
YELLOW = (240, 190, 40, 255)

def icon(name, draw_fn):
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    draw_fn(ImageDraw.Draw(img))
    img.save(A + "/textures/item/" + name + ".png")

def pickup(d):
    d.rectangle([4, 4, 10, 8], fill=RED)
    d.rectangle([5, 5, 6, 7], fill=GLASS)
    d.rectangle([8, 5, 9, 7], fill=GLASS)
    d.rectangle([1, 8, 14, 11], fill=RED)
    d.point((14, 9), fill=YELLOW)
    for x in (2, 10):
        d.ellipse([x, 10, x + 3, 13], fill=BLACK)

def wheel(d):
    d.ellipse([1, 1, 14, 14], fill=BLACK)
    d.ellipse([4, 4, 11, 11], fill=GREY)
    d.ellipse([6, 6, 9, 9], fill=DARK)

def engine(d):
    d.rectangle([2, 6, 13, 13], fill=DARK)
    for x in (3, 7, 11):
        d.rectangle([x, 2, x + 1, 5], fill=GREY)
    d.rectangle([4, 8, 11, 10], fill=GREY)
    d.point((13, 12), fill=RED)

def body(d):
    d.polygon([(1, 13), (1, 8), (4, 8), (5, 3), (11, 3), (12, 8), (14, 9), (14, 13)], fill=RED)
    d.rectangle([6, 4, 10, 7], fill=GLASS)

def fuel(d):
    d.rectangle([3, 4, 12, 14], fill=RED)
    d.rectangle([4, 1, 8, 3], fill=DARK)
    d.rectangle([10, 2, 12, 3], fill=YELLOW)
    d.line([5, 6, 10, 12], fill=(120, 15, 18, 255))
    d.line([10, 6, 5, 12], fill=(120, 15, 18, 255))

def repair(d):
    d.rectangle([1, 5, 14, 13], fill=GREY)
    d.rectangle([5, 2, 10, 4], outline=DARK)
    d.rectangle([7, 6, 8, 12], fill=RED)
    d.rectangle([5, 8, 10, 10], fill=RED)

for name, fn in [("pickup_truck", pickup), ("wheel", wheel), ("engine", engine),
                 ("truck_body", body), ("fuel_can", fuel), ("repair_kit", repair)]:
    icon(name, fn)

Image.open(A + "/textures/item/pickup_truck.png").resize((128, 128), Image.NEAREST).save(A + "/icon.png")
EOF

cat > README.md << 'EOF'
# Garasiku

Mod Fabric untuk Minecraft Java 1.21.11. Kode dan aset original.

## Build (GitHub Actions)
1. Jalankan `bash install.sh` di root repo kosong.
2. Commit semua file (termasuk folder `.github`), lalu push.
3. Buka tab Actions, tunggu "Build Mod" selesai, unduh artifact `garasiku-jar`.
4. Pakai file `garasiku-1.0.0.jar` (bukan yang `-sources`).

## Instalasi
Butuh Java 21, Fabric Loader, dan Fabric API untuk 1.21.11. Taruh jar di folder `mods`.

## Cara main
- Klik kanan permukaan atas blok dengan item Pickup Merah untuk memunculkan.
- Klik kanan kendaraan untuk naik. Orang pertama jadi supir, kedua penumpang.
- R: mesin, H: klakson, L: lampu
- W: gas, S: rem lalu mundur, A/D: belok, Shift: turun
- Isi bensin: klik kanan kendaraan sambil pegang Jeriken Bensin (+25).
- Perbaiki: klik kanan sambil pegang Alat Perbaikan (+25).
- Kendaraan baru punya bensin 25%.
- HP habis: kendaraan hancur dan menjatuhkan itemnya.
- Creative: jongkok + pukul untuk menghapus kendaraan.

## Recipe
| Hasil | Bahan |
|---|---|
| Roda | 4 dried kelp + 1 iron ingot |
| Mesin | 6 iron ingot + redstone + piston + furnace |
| Bodi Truk | 3 glass pane + 5 iron ingot + red dye |
| Jeriken | iron nugget + 3 iron ingot + coal block |
| Alat Perbaikan | 2 iron ingot + redstone + leather |
| Pickup | 4 roda + bodi + mesin |

## Catatan versi 1
- Lampu hanya visual, belum menerangi blok.
- Area klik lebih kecil dari model. Arahkan ke bagian tengah kendaraan.
- Tombol L bawaan juga dipakai Advancements. Jika bentrok, ubah di Options > Controls.
EOF

echo "Selesai. Semua 4 bagian terpasang."
# ===== AKHIR BAGIAN 4 =====
