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
