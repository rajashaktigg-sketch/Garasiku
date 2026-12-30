package id.garasiku.client;

import id.garasiku.Garasiku;
import id.garasiku.registry.ModEntities;
import net.fabricmc.api.ClientModInitializer;
import net.fabricmc.fabric.api.client.rendering.v1.EntityModelLayerRegistry;
import net.fabricmc.fabric.api.client.rendering.v1.EntityRendererRegistry;
import net.fabricmc.fabric.api.client.rendering.v1.hud.HudElementRegistry;
import net.minecraft.client.model.geom.ModelLayerLocation;

public class GarasikuClient implements ClientModInitializer {
    public static final ModelLayerLocation PICKUP_LAYER =
            new ModelLayerLocation(Garasiku.id("pickup_truck"), "main");

    @Override
    public void onInitializeClient() {
        EntityModelLayerRegistry.registerModelLayer(PICKUP_LAYER, PickupTruckModel::createBodyLayer);
        EntityRendererRegistry.register(ModEntities.PICKUP_TRUCK, PickupTruckRenderer::new);
        VehicleKeys.init();
        HudElementRegistry.addLast(Garasiku.id("truck_hud"), TruckHud::render);
    }
}
