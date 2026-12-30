#!/usr/bin/env bash
set -euo pipefail
J=src/main/java/id/garasiku
sed -i 's/^mod_version=.*/mod_version=1.3.0/' gradle.properties

python3 - << 'EOF'
p = "src/main/java/id/garasiku/entity/PickupTruckEntity.java"
s = open(p).read()
old = "        InteractionResult workshop = workshop(player, stack, client);\n"
if s.count(old) != 1:
    raise SystemExit("GAGAL selang")
s = s.replace(old, """        if (FuelHoseEntity.tryAttach(this, player)) {
            return InteractionResult.SUCCESS;
        }
""" + old)
open(p, "w").write(s)
EOF

cat > $J/entity/FuelHoseEntity.java << 'EOF'
package id.garasiku.entity;

import id.garasiku.block.FuelPumpBlock;
import id.garasiku.registry.ModEntities;
import net.minecraft.core.BlockPos;
import net.minecraft.core.Direction;
import net.minecraft.network.chat.Component;
import net.minecraft.network.syncher.EntityDataAccessor;
import net.minecraft.network.syncher.EntityDataSerializers;
import net.minecraft.network.syncher.SynchedEntityData;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.sounds.SoundEvents;
import net.minecraft.world.damagesource.DamageSource;
import net.minecraft.world.entity.Entity;
import net.minecraft.world.entity.EntitySpawnReason;
import net.minecraft.world.entity.EntityType;
import net.minecraft.world.entity.player.Player;
import net.minecraft.world.level.Level;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.level.storage.ValueInput;
import net.minecraft.world.level.storage.ValueOutput;
import net.minecraft.world.phys.AABB;

public class FuelHoseEntity extends Entity {
    private static final EntityDataAccessor<Integer> HOLDER =
            SynchedEntityData.defineId(FuelHoseEntity.class, EntityDataSerializers.INT);
    private static final EntityDataAccessor<Integer> TARGET =
            SynchedEntityData.defineId(FuelHoseEntity.class, EntityDataSerializers.INT);
    private static final EntityDataAccessor<Boolean> FLOWING =
            SynchedEntityData.defineId(FuelHoseEntity.class, EntityDataSerializers.BOOLEAN);

    private BlockPos pump = BlockPos.ZERO;
    private int credit;

    public FuelHoseEntity(EntityType<? extends FuelHoseEntity> type, Level level) {
        super(type, level);
        this.noPhysics = true;
    }

    @Override
    protected void defineSynchedData(SynchedEntityData.Builder builder) {
        builder.define(HOLDER, -1);
        builder.define(TARGET, -1);
        builder.define(FLOWING, false);
    }

    public int getHolderId() {
        return entityData.get(HOLDER);
    }

    public int getTargetId() {
        return entityData.get(TARGET);
    }

    public boolean isFlowing() {
        return entityData.get(FLOWING);
    }

    public static void spawn(ServerLevel level, BlockPos pos, Direction facing, Player holder) {
        FuelHoseEntity hose = ModEntities.FUEL_HOSE.create(level, EntitySpawnReason.TRIGGERED);
        if (hose == null) {
            return;
        }
        hose.snapTo(pos.getX() + 0.5 + facing.getStepX() * 0.4, pos.getY() + 1.1,
                pos.getZ() + 0.5 + facing.getStepZ() * 0.4, 0.0F, 0.0F);
        hose.pump = pos.immutable();
        hose.entityData.set(HOLDER, holder.getId());
        level.addFreshEntity(hose);
    }

    public static FuelHoseEntity ofPump(Level level, BlockPos pos) {
        for (FuelHoseEntity hose : level.getEntitiesOfClass(FuelHoseEntity.class, new AABB(pos).inflate(2.0))) {
            if (hose.pump.equals(pos)) {
                return hose;
            }
        }
        return null;
    }

    public static boolean tryAttach(PickupTruckEntity truck, Player player) {
        Level level = truck.level();
        for (FuelHoseEntity hose : level.getEntitiesOfClass(FuelHoseEntity.class, truck.getBoundingBox().inflate(10.0))) {
            if (hose.getTargetId() == truck.getId()) {
                if (!level.isClientSide()) {
                    hose.discard();
                    say(player, "hose_back");
                }
                return true;
            }
            if (hose.getHolderId() == player.getId()) {
                if (!level.isClientSide()) {
                    hose.entityData.set(TARGET, truck.getId());
                    hose.entityData.set(HOLDER, -1);
                    hose.playSound(SoundEvents.IRON_DOOR_CLOSE, 0.6F, 1.8F);
                    say(player, "pumping");
                }
                return true;
            }
        }
        return false;
    }

    private static void say(Player player, String key) {
        player.displayClientMessage(Component.translatable("message.garasiku." + key), true);
    }

    @Override
    public void tick() {
        super.tick();
        if (level().isClientSide()) {
            return;
        }
        BlockState state = level().getBlockState(pump);
        if (!(state.getBlock() instanceof FuelPumpBlock)) {
            discard();
            return;
        }
        Entity end = level().getEntity(getTargetId() >= 0 ? getTargetId() : getHolderId());
        if (end == null || !end.isAlive() || end.distanceToSqr(position()) > 64.0) {
            discard();
            return;
        }
        if (tickCount % 10 == 0 && end instanceof PickupTruckEntity truck) {
            int stock = state.getValue(FuelPumpBlock.FUEL);
            boolean flow = truck.getFuel() < PickupTruckEntity.MAX_FUEL && (credit > 0 || stock > 0);
            if (flow) {
                if (credit <= 0) {
                    level().setBlockAndUpdate(pump, state.setValue(FuelPumpBlock.FUEL, stock - 1));
                    credit = 25;
                }
                truck.addFuel(5.0F);
                credit -= 5;
                playSound(SoundEvents.BUCKET_FILL, 0.4F, 1.6F);
            }
            entityData.set(FLOWING, flow);
        }
    }

    @Override
    public boolean hurtServer(ServerLevel level, DamageSource source, float amount) {
        return false;
    }

    @Override
    protected void readAdditionalSaveData(ValueInput input) {
    }

    @Override
    protected void addAdditionalSaveData(ValueOutput output) {
    }
}
EOF

cat > $J/block/FuelPumpBlock.java << 'EOF'
package id.garasiku.block;

import com.mojang.serialization.MapCodec;
import id.garasiku.entity.FuelHoseEntity;
import id.garasiku.registry.ModItems;
import net.minecraft.core.BlockPos;
import net.minecraft.core.Direction;
import net.minecraft.network.chat.Component;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.sounds.SoundEvents;
import net.minecraft.sounds.SoundSource;
import net.minecraft.world.InteractionHand;
import net.minecraft.world.InteractionResult;
import net.minecraft.world.entity.player.Player;
import net.minecraft.world.item.ItemStack;
import net.minecraft.world.item.Items;
import net.minecraft.world.item.context.BlockPlaceContext;
import net.minecraft.world.level.BlockGetter;
import net.minecraft.world.level.Level;
import net.minecraft.world.level.block.Block;
import net.minecraft.world.level.block.HorizontalDirectionalBlock;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.level.block.state.StateDefinition;
import net.minecraft.world.level.block.state.properties.IntegerProperty;
import net.minecraft.world.phys.BlockHitResult;
import net.minecraft.world.phys.shapes.CollisionContext;
import net.minecraft.world.phys.shapes.VoxelShape;

public class FuelPumpBlock extends HorizontalDirectionalBlock {
    public static final MapCodec<FuelPumpBlock> CODEC = simpleCodec(FuelPumpBlock::new);
    public static final IntegerProperty FUEL = IntegerProperty.create("fuel", 0, 8);
    private static final VoxelShape SHAPE = Block.box(3, 0, 3, 13, 30, 13);

    public FuelPumpBlock(Properties properties) {
        super(properties);
        registerDefaultState(stateDefinition.any().setValue(FACING, Direction.NORTH).setValue(FUEL, 8));
    }

    @Override
    protected MapCodec<? extends HorizontalDirectionalBlock> codec() {
        return CODEC;
    }

    @Override
    protected void createBlockStateDefinition(StateDefinition.Builder<Block, BlockState> builder) {
        builder.add(FACING, FUEL);
    }

    @Override
    public BlockState getStateForPlacement(BlockPlaceContext context) {
        Player player = context.getPlayer();
        boolean creative = player != null && player.getAbilities().instabuild;
        return defaultBlockState().setValue(FACING, context.getHorizontalDirection().getOpposite())
                .setValue(FUEL, creative ? 8 : 0);
    }

    @Override
    protected VoxelShape getShape(BlockState state, BlockGetter level, BlockPos pos, CollisionContext context) {
        return SHAPE;
    }

    @Override
    protected InteractionResult useItemOn(ItemStack stack, BlockState state, Level level, BlockPos pos,
                                          Player player, InteractionHand hand, BlockHitResult hit) {
        int stock = state.getValue(FUEL);
        int change;
        ItemStack back = ItemStack.EMPTY;
        if (stack.is(ModItems.EMPTY_CAN) && stock > 0) {
            change = -1;
            back = new ItemStack(ModItems.FUEL_CAN);
        } else if (stack.is(ModItems.FUEL_CAN) && stock < 8) {
            change = 1;
            back = new ItemStack(ModItems.EMPTY_CAN);
        } else if (stack.is(Items.COAL_BLOCK) && stock < 8) {
            change = 4;
        } else {
            return InteractionResult.TRY_WITH_EMPTY_HAND;
        }
        if (!level.isClientSide()) {
            stack.consume(1, player);
            if (!back.isEmpty()) {
                player.getInventory().placeItemBackInInventory(back);
            }
            int now = Math.min(8, Math.max(0, stock + change));
            level.setBlockAndUpdate(pos, state.setValue(FUEL, now));
            level.playSound(null, pos, SoundEvents.BUCKET_FILL, SoundSource.BLOCKS, 1.0F, 1.2F);
            player.displayClientMessage(Component.translatable("message.garasiku.stock", now), true);
        }
        return InteractionResult.SUCCESS;
    }

    @Override
    protected InteractionResult useWithoutItem(BlockState state, Level level, BlockPos pos,
                                               Player player, BlockHitResult hit) {
        if (level instanceof ServerLevel server) {
            FuelHoseEntity hose = FuelHoseEntity.ofPump(level, pos);
            String key;
            if (hose != null) {
                hose.discard();
                key = "hose_back";
            } else {
                FuelHoseEntity.spawn(server, pos, state.getValue(FACING), player);
                key = "hose_taken";
            }
            player.displayClientMessage(Component.translatable("message.garasiku." + key)
                    .append(" ").append(Component.translatable("message.garasiku.stock", state.getValue(FUEL))), true);
        }
        return InteractionResult.SUCCESS;
    }
}
EOF

cat > $J/registry/ModEntities.java << 'EOF'
package id.garasiku.registry;

import id.garasiku.Garasiku;
import id.garasiku.entity.FuelHoseEntity;
import id.garasiku.entity.PickupTruckEntity;
import net.minecraft.core.Registry;
import net.minecraft.core.registries.BuiltInRegistries;
import net.minecraft.core.registries.Registries;
import net.minecraft.resources.ResourceKey;
import net.minecraft.world.entity.EntityType;
import net.minecraft.world.entity.MobCategory;

public final class ModEntities {
    public static final EntityType<PickupTruckEntity> PICKUP_TRUCK = register("pickup_truck",
            EntityType.Builder.<PickupTruckEntity>of(PickupTruckEntity::new, MobCategory.MISC)
                    .sized(2.2F, 1.9F).clientTrackingRange(10).updateInterval(1));
    public static final EntityType<FuelHoseEntity> FUEL_HOSE = register("fuel_hose",
            EntityType.Builder.<FuelHoseEntity>of(FuelHoseEntity::new, MobCategory.MISC)
                    .sized(0.8F, 0.8F).noSave().clientTrackingRange(8).updateInterval(2));

    private static <T extends net.minecraft.world.entity.Entity> EntityType<T> register(
            String name, EntityType.Builder<T> builder) {
        ResourceKey<EntityType<?>> key = ResourceKey.create(Registries.ENTITY_TYPE, Garasiku.id(name));
        return Registry.register(BuiltInRegistries.ENTITY_TYPE, key, builder.build(key));
    }

    public static void init() {
    }

    private ModEntities() {
    }
}
EOF

echo "Selang A terpasang."
# SELESAI-PENUH
