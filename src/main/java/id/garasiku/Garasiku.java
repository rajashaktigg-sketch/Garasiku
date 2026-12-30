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
