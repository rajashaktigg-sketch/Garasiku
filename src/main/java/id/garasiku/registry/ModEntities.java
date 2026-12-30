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
