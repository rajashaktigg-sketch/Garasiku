package id.garasiku.registry;

import id.garasiku.Garasiku;
import id.garasiku.item.VehicleSpawnItem;
import java.util.function.Function;
import net.minecraft.core.Registry;
import net.minecraft.core.registries.BuiltInRegistries;
import net.minecraft.core.registries.Registries;
import net.minecraft.resources.ResourceKey;
import net.minecraft.world.item.BlockItem;
import net.minecraft.world.item.Item;
import net.minecraft.world.level.block.Block;

public final class ModItems {
    public static final Item PICKUP_TRUCK = register("pickup_truck", VehicleSpawnItem::new, new Item.Properties().stacksTo(1));
    public static final Item WHEEL = block("wheel", ModBlocks.WHEEL, 64);
    public static final Item ENGINE = block("engine", ModBlocks.ENGINE, 16);
    public static final Item TRUCK_BODY = block("truck_body", ModBlocks.TRUCK_BODY, 16);
    public static final Item FUEL_CAN = block("fuel_can", ModBlocks.FUEL_CAN, 16);
    public static final Item REPAIR_KIT = block("repair_kit", ModBlocks.REPAIR_KIT, 16);

    private static Item block(String name, Block block, int stack) {
        return register(name, properties -> new BlockItem(block, properties), new Item.Properties().stacksTo(stack));
    }

    private static Item register(String name, Function<Item.Properties, Item> factory, Item.Properties properties) {
        ResourceKey<Item> key = ResourceKey.create(Registries.ITEM, Garasiku.id(name));
        return Registry.register(BuiltInRegistries.ITEM, key, factory.apply(properties.setId(key)));
    }

    public static void init() {
    }

    private ModItems() {
    }
}
