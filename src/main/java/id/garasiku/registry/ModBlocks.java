package id.garasiku.registry;

import id.garasiku.Garasiku;
import id.garasiku.block.PartBlock;
import net.minecraft.core.Registry;
import net.minecraft.core.registries.BuiltInRegistries;
import net.minecraft.core.registries.Registries;
import net.minecraft.resources.ResourceKey;
import net.minecraft.world.level.block.Block;
import net.minecraft.world.level.block.SoundType;
import net.minecraft.world.level.block.state.BlockBehaviour;

public final class ModBlocks {
    public static final Block WHEEL = register("wheel");
    public static final Block ENGINE = register("engine");
    public static final Block TRUCK_BODY = register("truck_body");
    public static final Block FUEL_CAN = register("fuel_can");
    public static final Block REPAIR_KIT = register("repair_kit");

    private static Block register(String name) {
        ResourceKey<Block> key = ResourceKey.create(Registries.BLOCK, Garasiku.id(name));
        BlockBehaviour.Properties properties = BlockBehaviour.Properties.of()
                .setId(key).strength(0.6F).sound(SoundType.METAL).noOcclusion();
        return Registry.register(BuiltInRegistries.BLOCK, key, new PartBlock(properties));
    }

    private ModBlocks() {
    }
}
