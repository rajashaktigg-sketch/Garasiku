#!/usr/bin/env bash
# Garasiku 1.2.0: rakit mobil, alat bengkel, pom bensin
set -euo pipefail
J=src/main/java/id/garasiku
[ -f "$J/registry/ModBlocks.java" ] || { echo "Jalankan di ~/garasiku setelah update 1.1.0"; exit 1; }
if grep -q LIFTED "$J/entity/PickupTruckEntity.java"; then echo "Update 1.2.0 sudah terpasang"; exit 0; fi

cat > patch.py << 'EOF'
J = "src/main/java/id/garasiku/"
files = {}
def edit(f, old, new):
    s = files.get(f) or open(J + f).read()
    if s.count(old) != 1:
        raise SystemExit("GAGAL di " + f + ": " + old.strip()[:50])
    files[f] = s.replace(old, new)

E = "entity/PickupTruckEntity.java"
edit(E, "    private int hornCooldown;\n", """    private int hornCooldown;

    private static final EntityDataAccessor<Integer> WHEELS =
            SynchedEntityData.defineId(PickupTruckEntity.class, EntityDataSerializers.INT);
    // 0 = kosong, 1 = longgar, 2 = kencang
    private static final EntityDataAccessor<Integer> MOTOR =
            SynchedEntityData.defineId(PickupTruckEntity.class, EntityDataSerializers.INT);
    private static final EntityDataAccessor<Boolean> LIFTED =
            SynchedEntityData.defineId(PickupTruckEntity.class, EntityDataSerializers.BOOLEAN);

    public int getWheels() {
        return entityData.get(WHEELS);
    }

    public int getMotor() {
        return entityData.get(MOTOR);
    }

    public boolean isLifted() {
        return entityData.get(LIFTED);
    }

    public boolean isReady() {
        return getWheels() == 4 && getMotor() == 2 && !isLifted();
    }

    public void makeFrame() {
        entityData.set(WHEELS, 0);
        entityData.set(MOTOR, 0);
        entityData.set(FUEL, 0.0F);
    }

    public void addFuel(float amount) {
        setFuel(getFuel() + amount);
    }

    private void drop(net.minecraft.world.item.Item item, int count) {
        if (count > 0) {
            spawnAtLocation((ServerLevel) level(), new ItemStack(item, count));
        }
    }

    private void dropSelf() {
        if (isReady()) {
            drop(ModItems.PICKUP_TRUCK, 1);
        } else {
            drop(ModItems.TRUCK_BODY, 1);
            drop(ModItems.WHEEL, getWheels());
            drop(ModItems.ENGINE, getMotor() > 0 ? 1 : 0);
        }
    }

    private InteractionResult workshop(Player player, ItemStack stack, boolean client) {
        boolean jack = stack.is(ModItems.JACK);
        boolean wrench = stack.is(ModItems.WRENCH);
        boolean wheel = stack.is(ModItems.WHEEL);
        boolean motor = stack.is(ModItems.ENGINE);
        if (!(jack || wrench || wheel || motor)) {
            return null;
        }
        if (client) {
            return InteractionResult.SUCCESS;
        }
        if (!getPassengers().isEmpty() || isEngineOn()) {
            message(player, "busy");
        } else if (jack) {
            entityData.set(LIFTED, !isLifted());
            playSound(SoundEvents.ANVIL_USE, 0.4F, 0.6F);
            message(player, isLifted() ? "jack_up" : isReady() ? "ready" : "jack_down");
        } else if (wheel) {
            if (!isLifted()) {
                message(player, "need_jack");
            } else if (getWheels() < 4) {
                entityData.set(WHEELS, getWheels() + 1);
                stack.consume(1, player);
                playSound(SoundEvents.IRON_DOOR_CLOSE, 0.7F, 1.6F);
                message(player, "wheel_in");
            }
        } else if (motor) {
            if (getMotor() == 0) {
                entityData.set(MOTOR, 1);
                stack.consume(1, player);
                playSound(SoundEvents.IRON_DOOR_CLOSE, 0.9F, 0.7F);
                message(player, "engine_in");
            }
        } else if (player.isSecondaryUseActive()) {
            // jongkok + kunci = bongkar
            if (getMotor() > 0) {
                entityData.set(MOTOR, 0);
                drop(ModItems.ENGINE, 1);
            } else if (getWheels() > 0) {
                if (!isLifted()) {
                    message(player, "need_jack");
                    return InteractionResult.SUCCESS;
                }
                entityData.set(WHEELS, getWheels() - 1);
                drop(ModItems.WHEEL, 1);
            } else {
                drop(ModItems.TRUCK_BODY, 1);
                discard();
            }
            playSound(SoundEvents.ANVIL_USE, 0.5F, 1.4F);
        } else if (getMotor() == 1) {
            entityData.set(MOTOR, 2);
            playSound(SoundEvents.ANVIL_USE, 0.6F, 1.5F);
            message(player, "engine_tight");
        }
        return InteractionResult.SUCCESS;
    }
""")
edit(E, "        builder.define(STEER, 0.0F);\n", """        builder.define(STEER, 0.0F);
        builder.define(WHEELS, 4);
        builder.define(MOTOR, 2);
        builder.define(LIFTED, false);
""")
edit(E, "        ItemStack stack = player.getItemInHand(hand);\n        boolean client = level().isClientSide();\n",
"""        ItemStack stack = player.getItemInHand(hand);
        boolean client = level().isClientSide();
        InteractionResult workshop = workshop(player, stack, client);
        if (workshop != null) {
            return workshop;
        }
""")
edit(E, "        if (player.isSecondaryUseActive() || !canAddPassenger(player)) {",
"""        if (!isReady()) {
            if (!client) {
                message(player, "not_assembled");
            }
            return InteractionResult.SUCCESS;
        }

        if (player.isSecondaryUseActive() || !canAddPassenger(player)) {""")
edit(E, "                    stack.consume(1, player);\n                    playSound(SoundEvents.BUCKET_EMPTY, 1.0F, 1.0F);",
"""                    stack.consume(1, player);
                    if (!player.getAbilities().instabuild) {
                        player.getInventory().placeItemBackInInventory(new ItemStack(ModItems.EMPTY_CAN));
                    }
                    playSound(SoundEvents.BUCKET_EMPTY, 1.0F, 1.0F);""")
edit(E, "    private void toggleEngine() {\n", """    private void toggleEngine() {
        if (!isReady()) {
            message(getFirstPassenger(), "not_assembled");
            return;
        }
""")
edit(E, "            spawnAtLocation(level, new ItemStack(ModItems.PICKUP_TRUCK));\n", "            dropSelf();\n")
edit(E, '        entityData.set(LIGHTS, input.getBooleanOr("Lights", false));\n',
"""        entityData.set(LIGHTS, input.getBooleanOr("Lights", false));
        entityData.set(WHEELS, input.getIntOr("Wheels", 4));
        entityData.set(MOTOR, input.getIntOr("Motor", 2));
        entityData.set(LIFTED, input.getBooleanOr("Lifted", false));
""")
edit(E, '        output.putBoolean("Lights", isLightsOn());\n', """        output.putBoolean("Lights", isLightsOn());
        output.putInt("Wheels", getWheels());
        output.putInt("Motor", getMotor());
        output.putBoolean("Lifted", isLifted());
""")

S = "client/PickupTruckRenderState.java"
edit(S, "    public boolean lights;\n", """    public boolean lights;
    public boolean lifted;
    public int wheels;
    public int motor;
""")
R = "client/PickupTruckRenderer.java"
edit(R, "        state.lights = entity.isLightsOn();\n", """        state.lights = entity.isLightsOn();
        state.lifted = entity.isLifted();
        state.wheels = entity.getWheels();
        state.motor = entity.getMotor();
""")
edit(R, "        poseStack.pushPose();\n", """        poseStack.pushPose();
        poseStack.translate(0.0F, state.lifted ? 0.25F : 0.0F, 0.0F);
""")
M = "client/PickupTruckModel.java"
edit(M, "    private final ModelPart rearLeft;\n", """    private final ModelPart rearLeft;
    private final ModelPart hood;
    private final ModelPart motorBlock;
""")
edit(M, '        this.rearLeft = root.getChild("wheel_rl");\n', """        this.rearLeft = root.getChild("wheel_rl");
        this.hood = root.getChild("hood");
        this.motorBlock = root.getChild("motor");
""")
edit(M, "                // kap mesin\n                .addBox(-15, -22, 14, 30, 9, 16)\n",
"                .addBox(-14.9F, -21.9F, 28, 29.8F, 8.9F, 1.9F)\n")
edit(M, "        // sasis dan detail hitam\n", """        root.addOrReplaceChild("hood", CubeListBuilder.create().texOffs(0, 0)
                .addBox(-15, -22, 14, 30, 9, 16), PartPose.ZERO);
        root.addOrReplaceChild("motor", CubeListBuilder.create().texOffs(0, 176)
                .addBox(-8, -20, 17, 16, 7, 9)
                .addBox(-6, -21.5F, 19, 3, 2, 5)
                .addBox(3, -21.5F, 19, 3, 2, 5), PartPose.ZERO);

        // sasis dan detail hitam
""")
edit(M, "        frontLeft.yRot = turn;\n", """        frontLeft.yRot = turn;

        frontRight.visible = state.wheels > 0;
        frontLeft.visible = state.wheels > 1;
        rearRight.visible = state.wheels > 2;
        rearLeft.visible = state.wheels > 3;
        hood.visible = state.motor == 2;
        motorBlock.visible = state.motor > 0;
""")
for f, s in files.items():
    open(J + f, "w").write(s)
EOF
python3 patch.py
rm patch.py
sed -i 's/^mod_version=.*/mod_version=1.2.0/' gradle.properties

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
    private final boolean frame;

    public VehicleSpawnItem(Properties properties, boolean frame) {
        super(properties);
        this.frame = frame;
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
        if (frame) {
            truck.makeFrame();
        }
        level.addFreshEntity(truck);
        context.getItemInHand().consume(1, player);
        return InteractionResult.SUCCESS;
    }
}
EOF

cat > "$J/item/GasStationItem.java" << 'EOF'
package id.garasiku.item;

import id.garasiku.block.FuelPumpBlock;
import id.garasiku.registry.ModBlocks;
import java.util.LinkedHashMap;
import java.util.Map;
import net.minecraft.core.BlockPos;
import net.minecraft.core.Direction;
import net.minecraft.network.chat.Component;
import net.minecraft.world.InteractionResult;
import net.minecraft.world.entity.player.Player;
import net.minecraft.world.item.Item;
import net.minecraft.world.item.context.UseOnContext;
import net.minecraft.world.level.Level;
import net.minecraft.world.level.block.Blocks;
import net.minecraft.world.level.block.state.BlockState;

public class GasStationItem extends Item {
    public GasStationItem(Properties properties) {
        super(properties);
    }

    @Override
    public InteractionResult useOn(UseOnContext context) {
        Player player = context.getPlayer();
        if (player == null || context.getClickedFace() != Direction.UP) {
            return InteractionResult.FAIL;
        }
        Level level = context.getLevel();
        if (level.isClientSide()) {
            return InteractionResult.SUCCESS;
        }
        Direction forward = player.getDirection();
        Direction right = forward.getClockWise();
        BlockPos origin = context.getClickedPos().above();
        Map<BlockPos, BlockState> plan = new LinkedHashMap<>();

        for (int side = -3; side <= 3; side++) {
            for (int depth = 1; depth <= 5; depth++) {
                boolean edge = Math.abs(side) == 3 || depth == 1 || depth == 5;
                BlockState roof = edge ? Blocks.RED_CONCRETE.defaultBlockState()
                        : side == 0 && depth == 3 ? Blocks.SEA_LANTERN.defaultBlockState()
                        : Blocks.SMOOTH_QUARTZ.defaultBlockState();
                plan.put(origin.relative(forward, depth).relative(right, side).above(4), roof);
            }
        }
        for (int side : new int[] {-3, 3}) {
            for (int y = 0; y < 4; y++) {
                plan.put(origin.relative(forward, 3).relative(right, side).above(y),
                        Blocks.SMOOTH_QUARTZ.defaultBlockState());
            }
        }
        for (int side : new int[] {-2, 2}) {
            plan.put(origin.relative(forward, 3).relative(right, side), ModBlocks.FUEL_PUMP.defaultBlockState()
                    .setValue(FuelPumpBlock.FACING, forward.getOpposite()));
        }

        for (BlockPos pos : plan.keySet()) {
            if (!level.getBlockState(pos).canBeReplaced()) {
                player.displayClientMessage(Component.translatable("message.garasiku.no_space"), true);
                return InteractionResult.FAIL;
            }
        }
        plan.forEach(level::setBlockAndUpdate);
        context.getItemInHand().consume(1, player);
        return InteractionResult.SUCCESS;
    }
}
EOF

cat > "$J/block/FuelPumpBlock.java" << 'EOF'
package id.garasiku.block;

import com.mojang.serialization.MapCodec;
import id.garasiku.entity.PickupTruckEntity;
import id.garasiku.registry.ModItems;
import net.minecraft.core.BlockPos;
import net.minecraft.core.Direction;
import net.minecraft.network.chat.Component;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.sounds.SoundEvents;
import net.minecraft.sounds.SoundSource;
import net.minecraft.util.RandomSource;
import net.minecraft.world.InteractionHand;
import net.minecraft.world.InteractionResult;
import net.minecraft.world.entity.player.Player;
import net.minecraft.world.item.ItemStack;
import net.minecraft.world.item.context.BlockPlaceContext;
import net.minecraft.world.level.BlockGetter;
import net.minecraft.world.level.Level;
import net.minecraft.world.level.block.Block;
import net.minecraft.world.level.block.HorizontalDirectionalBlock;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.level.block.state.StateDefinition;
import net.minecraft.world.phys.AABB;
import net.minecraft.world.phys.BlockHitResult;
import net.minecraft.world.phys.shapes.CollisionContext;
import net.minecraft.world.phys.shapes.VoxelShape;

public class FuelPumpBlock extends HorizontalDirectionalBlock {
    public static final MapCodec<FuelPumpBlock> CODEC = simpleCodec(FuelPumpBlock::new);
    private static final VoxelShape SHAPE = Block.box(3, 0, 3, 13, 30, 13);

    public FuelPumpBlock(Properties properties) {
        super(properties);
        registerDefaultState(stateDefinition.any().setValue(FACING, Direction.NORTH));
    }

    @Override
    protected MapCodec<? extends HorizontalDirectionalBlock> codec() {
        return CODEC;
    }

    @Override
    protected void createBlockStateDefinition(StateDefinition.Builder<Block, BlockState> builder) {
        builder.add(FACING);
    }

    @Override
    public BlockState getStateForPlacement(BlockPlaceContext context) {
        return defaultBlockState().setValue(FACING, context.getHorizontalDirection().getOpposite());
    }

    @Override
    protected VoxelShape getShape(BlockState state, BlockGetter level, BlockPos pos, CollisionContext context) {
        return SHAPE;
    }

    @Override
    protected InteractionResult useItemOn(ItemStack stack, BlockState state, Level level, BlockPos pos,
                                          Player player, InteractionHand hand, BlockHitResult hit) {
        if (!stack.is(ModItems.EMPTY_CAN)) {
            return InteractionResult.TRY_WITH_EMPTY_HAND;
        }
        if (!level.isClientSide()) {
            stack.consume(1, player);
            player.getInventory().placeItemBackInInventory(new ItemStack(ModItems.FUEL_CAN));
            level.playSound(null, pos, SoundEvents.BUCKET_FILL, SoundSource.BLOCKS, 1.0F, 1.2F);
        }
        return InteractionResult.SUCCESS;
    }

    @Override
    protected InteractionResult useWithoutItem(BlockState state, Level level, BlockPos pos,
                                               Player player, BlockHitResult hit) {
        if (!level.isClientSide()) {
            boolean found = findTruck(level, pos) != null;
            if (found) {
                level.scheduleTick(pos, this, 10);
            }
            player.displayClientMessage(Component.translatable(
                    found ? "message.garasiku.pumping" : "message.garasiku.no_vehicle"), true);
        }
        return InteractionResult.SUCCESS;
    }

    @Override
    protected void tick(BlockState state, ServerLevel level, BlockPos pos, RandomSource random) {
        PickupTruckEntity truck = findTruck(level, pos);
        if (truck != null) {
            truck.addFuel(5.0F);
            level.playSound(null, pos, SoundEvents.BUCKET_FILL, SoundSource.BLOCKS, 0.5F, 1.5F);
            level.scheduleTick(pos, this, 10);
        }
    }

    // kendaraan terdekat (radius 5) yang tangkinya belum penuh
    private static PickupTruckEntity findTruck(Level level, BlockPos pos) {
        PickupTruckEntity best = null;
        double bestDistance = Double.MAX_VALUE;
        for (PickupTruckEntity truck : level.getEntitiesOfClass(PickupTruckEntity.class, new AABB(pos).inflate(5.0))) {
            double distance = truck.distanceToSqr(pos.getCenter());
            if (truck.getFuel() < PickupTruckEntity.MAX_FUEL && distance < bestDistance) {
                best = truck;
                bestDistance = distance;
            }
        }
        return best;
    }
}
EOF

cat > "$J/registry/ModBlocks.java" << 'EOF'
package id.garasiku.registry;

import id.garasiku.Garasiku;
import id.garasiku.block.FuelPumpBlock;
import id.garasiku.block.PartBlock;
import java.util.function.Function;
import net.minecraft.core.Registry;
import net.minecraft.core.registries.BuiltInRegistries;
import net.minecraft.core.registries.Registries;
import net.minecraft.resources.ResourceKey;
import net.minecraft.world.level.block.Block;
import net.minecraft.world.level.block.SoundType;
import net.minecraft.world.level.block.state.BlockBehaviour;

public final class ModBlocks {
    public static final Block WHEEL = register("wheel", PartBlock::new);
    public static final Block ENGINE = register("engine", PartBlock::new);
    public static final Block FUEL_CAN = register("fuel_can", PartBlock::new);
    public static final Block REPAIR_KIT = register("repair_kit", PartBlock::new);
    public static final Block FUEL_PUMP = register("fuel_pump", FuelPumpBlock::new);

    private static Block register(String name, Function<BlockBehaviour.Properties, Block> factory) {
        ResourceKey<Block> key = ResourceKey.create(Registries.BLOCK, Garasiku.id(name));
        BlockBehaviour.Properties properties = BlockBehaviour.Properties.of()
                .setId(key).strength(0.6F).sound(SoundType.METAL).noOcclusion();
        return Registry.register(BuiltInRegistries.BLOCK, key, factory.apply(properties));
    }

    private ModBlocks() {
    }
}
EOF

cat > "$J/registry/ModItems.java" << 'EOF'
package id.garasiku.registry;

import id.garasiku.Garasiku;
import id.garasiku.item.Ga
