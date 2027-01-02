#!/usr/bin/env bash
# Mod TERPISAH "Lyric Sync": lirik melayang untuk lagu yang diputar di aplikasi lain
set -e
M=lyricsync/src/main/java/id/lyricsync
mkdir -p $M lyricsync/src/main/resources/assets/lyricsync/lang
cp settings.gradle lyricsync/settings.gradle
sed -i "s/rootProject.name = .*/rootProject.name = 'lyricsync'/" lyricsync/settings.gradle
sed -e 's/^mod_version=.*/mod_version=1.0.0/' -e 's/^maven_group=.*/maven_group=id.lyricsync/' \
    -e 's/^archives_base_name=.*/archives_base_name=lyricsync/' gradle.properties > lyricsync/gradle.properties
cat > lyricsync/build.gradle <<'EOF'
plugins {
    id 'net.fabricmc.fabric-loom-remap' version "${loom_version}"
}
version = project.mod_version
group = project.maven_group
base { archivesName = project.archives_base_name }
dependencies {
    minecraft "com.mojang:minecraft:${project.minecraft_version}"
    mappings loom.officialMojangMappings()
    modImplementation "net.fabricmc:fabric-loader:${project.loader_version}"
    modImplementation "net.fabricmc.fabric-api:fabric-api:${project.fabric_api_version}"
}
tasks.withType(JavaCompile).configureEach {
    options.release = 21
    options.encoding = 'UTF-8'
}
EOF
cat > lyricsync/src/main/resources/fabric.mod.json <<'EOF'
{
  "schemaVersion": 1,
  "id": "lyricsync",
  "version": "1.0.0",
  "name": "Lyric Sync",
  "description": "Floating synced lyrics for music you play in another app.",
  "license": "MIT",
  "environment": "client",
  "entrypoints": { "client": ["id.lyricsync.LyricSync"] },
  "depends": { "minecraft": "1.21.11", "fabricloader": "*", "fabric-api": "*" }
}
EOF
echo '{"key.lyricsync.open":"Open Lyric Sync","key.lyricsync.play":"Start / pause lyrics","key.category.lyricsync.main":"Lyric Sync"}' > lyricsync/src/main/resources/assets/lyricsync/lang/en_us.json

cat > $M/LyricSync.java <<'EOF'
package id.lyricsync;

import com.mojang.blaze3d.platform.InputConstants;
import net.fabricmc.api.ClientModInitializer;
import net.fabricmc.fabric.api.client.event.lifecycle.v1.ClientTickEvents;
import net.fabricmc.fabric.api.client.keybinding.v1.KeyBindingHelper;
import net.fabricmc.fabric.api.client.networking.v1.ClientPlayConnectionEvents;
import net.fabricmc.fabric.api.client.rendering.v1.hud.HudElementRegistry;
import net.fabricmc.fabric.api.client.screen.v1.ScreenEvents;
import net.fabricmc.fabric.api.client.screen.v1.Screens;
import net.minecraft.client.KeyMapping;
import net.minecraft.client.gui.components.Button;
import net.minecraft.client.gui.screens.PauseScreen;
import net.minecraft.network.chat.Component;
import net.minecraft.resources.Identifier;
import org.lwjgl.glfw.GLFW;

public class LyricSync implements ClientModInitializer {
    @Override
    public void onInitializeClient() {
        Settings.load();
        KeyMapping.Category category = KeyMapping.Category.register(Identifier.fromNamespaceAndPath("lyricsync", "main"));
        KeyMapping open = KeyBindingHelper.registerKeyBinding(
                new KeyMapping("key.lyricsync.open", InputConstants.Type.KEYSYM, GLFW.GLFW_KEY_O, category));
        KeyMapping play = KeyBindingHelper.registerKeyBinding(
                new KeyMapping("key.lyricsync.play", InputConstants.Type.KEYSYM, GLFW.GLFW_KEY_I, category));
        ClientTickEvents.END_CLIENT_TICK.register(client -> {
            while (open.consumeClick()) {
                if (client.screen == null) {
                    client.setScreen(new LyricScreen());
                }
            }
            while (play.consumeClick()) {
                Song.toggle();
            }
        });
        ClientPlayConnectionEvents.DISCONNECT.register((handler, client) -> Song.clear());
        ScreenEvents.AFTER_INIT.register((client, screen, width, height) -> {
            if (screen instanceof PauseScreen) {
                Screens.getButtons(screen).add(Button.builder(Component.literal("Lyric Sync"),
                        b -> client.setScreen(new LyricScreen())).bounds(6, 30, 70, 20).build());
            }
        });
        HudElementRegistry.addLast(Identifier.fromNamespaceAndPath("lyricsync", "hud"),
                (graphics, delta) -> LyricHud.render(graphics, delta.getGameTimeDeltaPartialTick(false)));
    }
}
EOF

cat > $M/Song.java <<'EOF'
package id.lyricsync;

import java.util.List;

/** Lagu yang dipilih dan "jam"-nya. */
final class Song {
    record Line(double time, String text) { }

    record Found(String title, String artist, int seconds, List<Line> lines) { }

    static Found current;
    private static double base = 0;
    private static long started = 0;
    static boolean running = false;

    static void select(Found found) {
        current = found;
        base = 0;
        running = false;
    }

    static void clear() {
        select(null);
    }

    static double position() {
        return base + (running ? (System.nanoTime() - started) / 1.0e9 : 0);
    }

    static void jump(double seconds) {
        base = Math.max(0, seconds);
        started = System.nanoTime();
    }

    /** langsung sinkron ke baris yang sedang dinyanyikan */
    static void sync(double seconds) {
        jump(seconds);
        running = true;
    }

    static void toggle() {
        if (current == null) {
            return;
        }
        double now = position();
        running = !running;
        jump(now);
    }

    /** indeks baris aktif, -1 sebelum baris pertama */
    static int line() {
        if (current == null) {
            return -1;
        }
        double now = position();
        int active = -1;
        while (active + 1 < current.lines().size() && current.lines().get(active + 1).time() <= now) {
            active++;
        }
        return active;
    }

    private Song() {
    }
}
EOF

cat > $M/Search.java <<'EOF'
package id.lyricsync;

import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import java.io.InputStreamReader;
import java.net.HttpURLConnection;
import java.net.URI;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import net.minecraft.client.Minecraft;

/** Pencarian lirik tersinkron di LRCLIB. */
final class Search {
    private static final Pattern STAMP = Pattern.compile("^\\[(\\d+):(\\d+(?:\\.\\d+)?)\\](.*)$");
    static List<Song.Found> results = new ArrayList<>();
    static String query = "";
    static String status = "Ketik judul dan penyanyi, lalu Cari";
    private static int request = 0;

    static void run(String text) {
        if (text.isBlank()) {
            return;
        }
        int mine = ++request;
        status = "Mencari...";
        results = new ArrayList<>();
        Thread thread = new Thread(() -> {
            List<Song.Found> found = new ArrayList<>();
            String error = "";
            try {
                HttpURLConnection c = (HttpURLConnection) URI.create("https://lrclib.net/api/search?q="
                        + URLEncoder.encode(text.trim(), StandardCharsets.UTF_8)).toURL().openConnection();
                c.setConnectTimeout(8000);
                c.setReadTimeout(20000);
                c.setRequestProperty("User-Agent", "LyricSync (Minecraft mod)");
                try (InputStreamReader in = new InputStreamReader(c.getInputStream(), StandardCharsets.UTF_8)) {
                    for (JsonElement element : JsonParser.parseReader(in).getAsJsonArray()) {
                        try {
                            JsonObject entry = element.getAsJsonObject();
                            if (entry.get("syncedLyrics").isJsonNull()) {
                                continue;
                            }
                            List<Song.Line> lines = new ArrayList<>();
                            for (String row : entry.get("syncedLyrics").getAsString().split("\n")) {
                                Matcher m = STAMP.matcher(row.trim());
                                if (m.matches()) {
                                    lines.add(new Song.Line(Integer.parseInt(m.group(1)) * 60
                                            + Double.parseDouble(m.group(2)), m.group(3).trim()));
                                }
                            }
                            found.add(new Song.Found(entry.get("trackName").getAsString(),
                                    entry.get("artistName").getAsString(),
                                    (int) entry.get("duration").getAsDouble(), lines));
                        } catch (RuntimeException skipped) {
                            // data tidak lengkap
                        }
                    }
                }
            } catch (Exception e) {
                error = "Gagal: " + e.getClass().getSimpleName();
            }
            String message = !error.isEmpty() ? error : found.isEmpty() ? "Lirik tidak ditemukan" : "";
            Minecraft client = Minecraft.getInstance();
            client.execute(() -> {
                if (mine != request) {
                    return;
                }
                results = found;
                status = message;
                if (client.screen instanceof LyricScreen screen) {
                    screen.refresh();
                }
            });
        }, "lyricsync-cari");
        thread.setDaemon(true);
        thread.start();
    }

    private Search() {
    }
}
EOF

cat > $M/Settings.java <<'EOF'
package id.lyricsync;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import net.fabricmc.loader.api.FabricLoader;

final class Settings {
    static final String[] POSITION = {"Depan", "Kanan", "Kiri", "Atas", "Bawah", "Diam"};
    static final String[] COLOR = {"Hijau", "Putih", "Biru", "Pink", "Kuning"};
    static final int[] RGB = {0x40FF80, 0xDDDDDD, 0x40A0FF, 0xFF60C0, 0xFFD030};
    static final String[] SIZE = {"Kecil", "Normal", "Besar"};
    static final float[] SCALE = {0.75F, 1.0F, 1.4F};
    static int position = 0;
    static int color = 0;
    static int size = 1;

    private static Path file() {
        return FabricLoader.getInstance().getConfigDir().resolve("lyricsync.txt");
    }

    static void load() {
        try {
            List<String> lines = Files.readAllLines(file());
            position = Math.floorMod(Integer.parseInt(lines.get(0)), POSITION.length);
            color = Math.floorMod(Integer.parseInt(lines.get(1)), COLOR.length);
            size = Math.floorMod(Integer.parseInt(lines.get(2)), SIZE.length);
        } catch (Exception ignored) {
            // belum ada file: pakai bawaan
        }
    }

    static void save() {
        try {
            Files.write(file(), List.of("" + position, "" + color, "" + size));
        } catch (Exception ignored) {
            // tidak tersimpan
        }
    }

    private Settings() {
    }
}
EOF

cat > $M/LyricScreen.java <<'EOF'
package id.lyricsync;

import java.util.List;
import net.minecraft.client.gui.GuiGraphics;
import net.minecraft.client.gui.components.Button;
import net.minecraft.client.gui.components.EditBox;
import net.minecraft.client.gui.screens.Screen;
import net.minecraft.network.chat.Component;

public class LyricScreen extends Screen {
    private boolean searching = Song.current == null;
    private int page = 0;
    private int shown = -2;

    public LyricScreen() {
        super(Component.literal("Lyric Sync"));
    }

    void refresh() {
        page = 0;
        rebuildWidgets();
    }

    private int panel() {
        return Math.min(320, width - 12);
    }

    private int left() {
        return (width - panel()) / 2;
    }

    private Button add(String label, int x, int y, int w, Runnable action) {
        return addRenderableWidget(Button.builder(Component.literal(label), b -> action.run()).bounds(x, y, w, 20).build());
    }

    @Override
    protected void init() {
        int left = left();
        int w = panel();
        add(searching ? "Lirik" : "Cari lagu", left, 4, 70, () -> {
            searching = !searching || Song.current == null;
            rebuildWidgets();
        });
        add(Settings.POSITION[Settings.position], left + 74, 4, 60, () -> {
            Settings.position = (Settings.position + 1) % Settings.POSITION.length;
            LyricHud.reset();
            save();
        });
        add(Settings.COLOR[Settings.color], left + 136, 4, 60, () -> {
            Settings.color = (Settings.color + 1) % Settings.COLOR.length;
            save();
        });
        add(Settings.SIZE[Settings.size], left + 198, 4, 60, () -> {
            Settings.size = (Settings.size + 1) % Settings.SIZE.length;
            save();
        });
        if (searching) {
            EditBox box = new EditBox(font, left, 28, w - 50, 18, Component.literal("Cari"));
            box.setHint(Component.literal("Judul + penyanyi"));
            box.setValue(Search.query);
            box.setResponder(text -> Search.query = text);
            addRenderableWidget(box);
            setInitialFocus(box);
            add("Cari", left + w - 46, 27, 46, () -> {
                Search.run(Search.query);
                rebuildWidgets();
            });
            int rows = Math.max(1, (height - 80) / 22);
            int pages = Math.max(1, (Search.results.size() + rows - 1) / rows);
            page = Math.max(0, Math.min(page, pages - 1));
            for (int row = 0; row < rows && page * rows + row < Search.results.size(); row++) {
                Song.Found found = Search.results.get(page * rows + row);
                String label = found.title() + " - " + found.artist() + String.format(" (%d:%02d)",
                        found.seconds() / 60, found.seconds() % 60);
                add(font.plainSubstrByWidth(label, w - 10), left, 50 + row * 22, w, () -> {
                    Song.select(found);
                    searching = false;
                    rebuildWidgets();
                });
            }
            add("<", left, height - 24, 30, () -> {
                page--;
                rebuildWidgets();
            });
            add(">", left + w - 30, height - 24, 30, () -> {
                page++;
                rebuildWidgets();
            });
        } else {
            // daftar baris: ketuk baris yang sedang dinyanyikan untuk menyamakan
            List<Song.Line> lines = Song.current.lines();
            int rows = Math.max(1, (height - 80) / 20);
            shown = Song.line();
            int first = Math.max(0, Math.min(shown - rows / 3, lines.size() - rows));
            if (!Song.running && shown < 0) {
                first = Math.max(0, Math.min(page * rows, lines.size() - 1));
            }
            for (int row = 0; row < rows && first + row < lines.size(); row++) {
                Song.Line line = lines.get(first + row);
                String text = (first + row == shown ? "> " : "") + (line.text().isEmpty() ? "..." : line.text());
                add(font.plainSubstrByWidth(text, w - 10), left, 28 + row * 20, w, () -> {
                    Song.sync(line.time());
                    rebuildWidgets();
                });
            }
            int y = height - 24;
            if (!Song.running && shown < 0) {
                add("v", left + w - 30, y - 22, 30, () -> {
                    page = (page + 1) * rows >= lines.size() ? 0 : page + 1;
                    rebuildWidgets();
                });
            }
            add(Song.running ? "Jeda" : "Mulai", left, y, 50, () -> {
                Song.toggle();
                rebuildWidgets();
            });
            add("Ulang", left + 52, y, 44, () -> {
                Song.jump(0);
                rebuildWidgets();
            });
            add("-0.5s", left + 98, y, 44, () -> Song.jump(Song.position() - 0.5));
            add("+0.5s", left + 144, y, 44, () -> Song.jump(Song.position() + 0.5));
            add("Tutup", left + w - 50, y, 50, this::onClose);
        }
    }

    private void save() {
        Settings.save();
        rebuildWidgets();
    }

    @Override
    public void tick() {
        if (!searching && Song.current != null && Song.line() != shown) {
            rebuildWidgets();
        }
    }

    @Override
    public void render(GuiGraphics g, int mouseX, int mouseY, float delta) {
        g.fill(left() - 4, 0, left() + panel() + 4, height, 0xD0101014);
        super.render(g, mouseX, mouseY, delta);
        if (searching) {
            g.drawCenteredString(font, Search.status, width / 2, height - 18, 0xFFFFDD55);
        } else {
            int now = (int) Song.position();
            g.drawCenteredString(font, String.format("%d:%02d  Ketuk baris yang sedang dinyanyikan", now / 60, now % 60),
                    width / 2, height - 38, 0xFFB3B3B3);
        }
    }

    @Override
    public boolean isPauseScreen() {
        return false;
    }
}
EOF

cat > $M/LyricHud.java <<'EOF'
package id.lyricsync;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import net.minecraft.client.Minecraft;
import net.minecraft.client.gui.GuiGraphics;
import net.minecraft.world.phys.Vec3;

final class LyricHud {
    private static Vec3 anchor;
    private static long last;

    static void reset() {
        anchor = null;
    }

    static void render(GuiGraphics g, float partialTick) {
        Minecraft client = Minecraft.getInstance();
        String mode = Settings.POSITION[Settings.position];
        boolean still = mode.equals("Diam");
        if (client.player == null || client.screen != null || Song.current == null) {
            return;
        }
        int index = Song.line();
        String text = index < 0 ? "" : Song.current.lines().get(index).text();
        Vec3 eye = client.player.getEyePosition(partialTick);
        Vec3 ahead = Vec3.directionFromRotation(0.0F, client.player.getViewYRot(partialTick));
        Vec3 side = ahead.yRot((float) (-Math.PI / 2));
        Vec3 target = eye.add(ahead.scale(6.0))
                .add(side.scale(mode.equals("Kanan") ? 5.0 : mode.equals("Kiri") ? -5.0 : 0.0))
                .add(0.0, mode.equals("Atas") ? 3.2 : 0.8, 0.0);
        long now = System.nanoTime();
        double step = Math.min(0.1, (now - last) / 1.0e9);
        last = now;
        if (anchor == null || !still && anchor.distanceTo(target) > 14.0) {
            anchor = target;
        } else if (!still) {
            anchor = anchor.add(target.subtract(anchor).scale(1.0 - Math.exp(-step * 2.5)));
        }
        if (text.isEmpty()) {
            return;
        }
        float x = g.guiWidth() / 2.0F;
        float y = g.guiHeight() - 75.0F;
        float scale = 1.0F;
        if (!mode.equals("Bawah")) {
            Vec3 forward = client.player.getViewVector(partialTick);
            Vec3 camera = eye;
            if (!client.options.getCameraType().isFirstPerson()) {
                if (client.options.getCameraType().isMirrored()) {
                    forward = forward.scale(-1.0);
                }
                camera = eye.subtract(forward.scale(4.0));
            }
            Vec3 right = forward.cross(new Vec3(0.0, 1.0, 0.0));
            if (right.lengthSqr() < 1.0e-4) {
                return;
            }
            right = right.normalize();
            Vec3 up = right.cross(forward);
            Vec3 relative = anchor.subtract(camera);
            double depth = relative.dot(forward);
            if (depth < 1.0) {
                return;
            }
            double focal = g.guiHeight() / 2.0 / Math.tan(Math.toRadians(client.options.fov().get()) / 2.0);
            x = (float) (g.guiWidth() / 2.0 + relative.dot(right) / depth * focal);
            y = (float) (g.guiHeight() / 2.0 - relative.dot(up) / depth * focal);
            scale = (float) Math.max(0.8, Math.min(2.2, 10.0 / depth));
        }
        scale *= Settings.SCALE[Settings.size];

        List<String> rows = new ArrayList<>();
        String row = "";
        for (String word : text.toUpperCase(Locale.ROOT).split(" ")) {
            if (!row.isEmpty() && client.font.width(row + " " + word) > 110) {
                rows.add(row);
                row = word;
            } else {
                row = row.isEmpty() ? word : row + " " + word;
            }
        }
        rows.add(row);
        g.pose().pushMatrix();
        g.pose().translate(x, y);
        g.pose().scale(scale, scale);
        for (int i = 0; i < rows.size(); i++) {
            String line = rows.get(i);
            int left = -client.font.width(line) / 2;
            int top = -rows.size() * 5 + i * 10;
            for (int dx = -1; dx <= 1; dx++) {
                for (int dy = -1; dy <= 1; dy++) {
                    if (dx != 0 || dy != 0) {
                        g.drawString(client.font, line, left + dx, top + dy, 0x50000000 | Settings.RGB[Settings.color], false);
                    }
                }
            }
            g.drawString(client.font, line, left, top, 0xFFF0FFE8, false);
        }
        g.pose().popMatrix();
    }

    private LyricHud() {
    }
}
EOF
echo "lyricsync siap"
# SELESAI-PENUH
