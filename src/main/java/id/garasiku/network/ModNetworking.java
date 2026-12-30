package id.garasiku.network;

import id.garasiku.entity.PickupTruckEntity;
import net.fabricmc.fabric.api.networking.v1.PayloadTypeRegistry;
import net.fabricmc.fabric.api.networking.v1.ServerPlayNetworking;
import net.minecraft.server.level.ServerPlayer;

public final class ModNetworking {
    public static void init() {
        PayloadTypeRegistry.playC2S().register(VehicleKeyPayload.TYPE, VehicleKeyPayload.CODEC);
        ServerPlayNetworking.registerGlobalReceiver(VehicleKeyPayload.TYPE, (payload, context) -> {
            ServerPlayer player = context.player();
            // hanya supir (penumpang pertama) yang boleh menekan tombol
            if (player.getVehicle() instanceof PickupTruckEntity truck && truck.getFirstPassenger() == player) {
                truck.handleKey(payload.action());
            }
        });
    }

    private ModNetworking() {
    }
}
