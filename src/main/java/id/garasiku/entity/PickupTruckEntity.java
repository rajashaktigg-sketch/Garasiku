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
