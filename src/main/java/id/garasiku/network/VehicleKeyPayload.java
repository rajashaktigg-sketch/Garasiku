package id.garasiku.network;

import id.garasiku.Garasiku;
import net.minecraft.network.RegistryFriendlyByteBuf;
import net.minecraft.network.codec.ByteBufCodecs;
import net.minecraft.network.codec.StreamCodec;
import net.minecraft.network.protocol.common.custom.CustomPacketPayload;

public record VehicleKeyPayload(int action) implements CustomPacketPayload {
    public static final int ENGINE = 0;
    public static final int HORN = 1;
    public static final int LIGHTS = 2;

    public static final Type<VehicleKeyPayload> TYPE = new Type<>(Garasiku.id("vehicle_key"));
    public static final StreamCodec<RegistryFriendlyByteBuf, VehicleKeyPayload> CODEC =
            StreamCodec.composite(ByteBufCodecs.VAR_INT, VehicleKeyPayload::action, VehicleKeyPayload::new);

    @Override
    public Type<? extends CustomPacketPayload> type() {
        return TYPE;
    }
}
