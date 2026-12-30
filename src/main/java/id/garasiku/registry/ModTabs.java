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
