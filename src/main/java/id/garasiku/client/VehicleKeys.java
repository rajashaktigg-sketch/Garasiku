package id.garasiku.client;

import com.mojang.blaze3d.platform.InputConstants;
import id.garasiku.Garasiku;
import id.garasiku.entity.PickupTruckEntity;
import id.garasiku.network.VehicleKeyPayload;
import net.fabricmc.fabric.api.client.event.lifecycle.v1.ClientTickEvents;
import net.fabricmc.fabric.api.client.keybinding.v1.KeyBindingHelper;
import net.fabricmc.fabric.api.client.networking.v1.ClientPlayNetworking;
import net.minecraft.client.KeyMapping;
import net.minecraft.client.Minecraft;
import org.lwjgl.glfw.GLFW;

public final class VehicleKeys {
    public static void init() {
        KeyMapping.Category category = KeyMapping.Category.register(Garasiku.id("main"));
        KeyMapping engine = register("key.garasiku.engine", GLFW.GLFW_KEY_R, category);
        KeyMapping horn = register("key.garasiku.horn", GLFW.GLFW_KEY_H, category);
        KeyMapping lights = register("key.garasiku.lights", GLFW.GLFW_KEY_L, category);

        ClientTickEvents.END_CLIENT_TICK.register(client -> {
            poll(client, engine, VehicleKeyPayload.ENGINE);
            poll(client, horn, VehicleKeyPayload.HORN);
            poll(client, lights, VehicleKeyPayload.LIGHTS);
        });
    }

    private static KeyMapping register(String name, int key, KeyMapping.Category category) {
        return KeyBindingHelper.registerKeyBinding(
                new KeyMapping(name, InputConstants.Type.KEYSYM, key, category));
    }

    private static void poll(Minecraft client, KeyMapping key, int action) {
        while (key.consumeClick()) {
            if (client.player != null && client.player.getVehicle() instanceof PickupTruckEntity) {
                ClientPlayNetworking.send(new VehicleKeyPayload(action));
            }
        }
    }

    private VehicleKeys() {
    }
}
