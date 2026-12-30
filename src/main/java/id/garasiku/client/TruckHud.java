package id.garasiku.client;

import id.garasiku.entity.PickupTruckEntity;
import net.minecraft.client.DeltaTracker;
import net.minecraft.client.Minecraft;
import net.minecraft.client.gui.GuiGraphics;
import net.minecraft.network.chat.Component;

public final class TruckHud {
    public static void render(GuiGraphics graphics, DeltaTracker delta) {
        Minecraft client = Minecraft.getInstance();
        if (client.player == null
                || !(client.player.getVehicle() instanceof PickupTruckEntity truck)
                || truck.getFirstPassenger() != client.player) {
            return;
        }

        int x = graphics.guiWidth() - 118;
        int y = graphics.guiHeight() - 78;
        graphics.fill(x, y, x + 112, y + 72, 0xA0000000);

        int kmh = Math.round(Math.abs(truck.getSpeed()) * 72.0F);
        String gear = truck.getSpeed() < -0.001F ? " R" : "";
        graphics.drawString(client.font, kmh + " km/h" + gear, x + 6, y + 6, 0xFFFFFFFF, true);

        Component status = Component.translatable(
                truck.isEngineOn() ? "hud.garasiku.engine_on" : "hud.garasiku.engine_off");
        graphics.drawString(client.font, status, x + 6, y + 18,
                truck.isEngineOn() ? 0xFF55FF55 : 0xFFAAAAAA, true);

        float fuel = truck.getFuel() / PickupTruckEntity.MAX_FUEL;
        bar(graphics, client, "hud.garasiku.fuel", x + 6, y + 32, fuel, fuel < 0.2F ? 0xFFFF4040 : 0xFFFFC030);
        float health = truck.getHealth() / PickupTruckEntity.MAX_HEALTH;
        bar(graphics, client, "hud.garasiku.health", x + 6, y + 52, health, 0xFF40D060);
    }

    private static void bar(GuiGraphics graphics, Minecraft client, String key, int x, int y,
                            float ratio, int color) {
        Component label = Component.translatable(key, Math.round(ratio * 100.0F));
        graphics.drawString(client.font, label, x, y, 0xFFFFFFFF, true);
        graphics.fill(x, y + 11, x + 100, y + 15, 0xFF404040);
        graphics.fill(x, y + 11, x + Math.round(ratio * 100.0F), y + 15, color);
    }

    private TruckHud() {
    }
}
