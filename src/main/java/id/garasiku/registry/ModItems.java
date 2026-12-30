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
