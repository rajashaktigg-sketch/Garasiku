#!/usr/bin/env bash
# Patch 19: beranda lagu (music disc dihapus), kartu lagu + cover di samping (3.2.0)
set -e
python3 - <<'PYEOF'
import re
C='src/main/java/id/garasiku/client/'
def read(p): return open(p,encoding='utf-8').read()
def write(p,s): open(p,'w',encoding='utf-8').write(s)
def sub(p,old,new):
    s=read(p); assert s.count(old)==1,(p,old,s.count(old)); write(p,s.replace(old,new))
assert 'class MusicPlayer' in read(C+'MusicPlayer.java')

write(C+'MusicPlayer.java','''package id.garasiku.client;

import java.util.ArrayList;
import java.util.List;
import net.fabricmc.fabric.api.client.event.lifecycle.v1.ClientTickEvents;
import net.fabricmc.fabric.api.client.networking.v1.ClientPlayConnectionEvents;

/** Antrean dan kontrol pemutar (client saja). */
public final class MusicPlayer {
    public record Song(String id, String title, String artist, int seconds, int color) { }

    private static final Song NONE = new Song("", "Belum ada lagu", "Pilih dari beranda", 0, 0xFF555555);
    private static List<Song> queue = new ArrayList<>();
    private static int index = 0;
    private static float volume = 1.0F;

    /** lagu dari folder musik_hp */
    public static List<Song> all() {
        List<Song> list = new ArrayList<>();
        for (String name : LocalAudio.files()) {
            list.add(new Song("file:" + name, name.substring(0, name.lastIndexOf('.')), "File saya", 0, 0xFF1DB954));
        }
        return list;
    }

    public static void init() {
        Settings.load();
        ClientTickEvents.END_CLIENT_TICK.register(client -> {
            if (LocalAudio.active()) {
                client.getMusicManager().stopPlaying();
                if (LocalAudio.tick(client.isPaused())) {
                    skip(1);
                }
            }
        });
        ClientPlayConnectionEvents.DISCONNECT.register((handler, client) -> stop());
    }

    public static Song current() {
        return queue.isEmpty() ? NONE : queue.get(index);
    }

    public static boolean isPlaying() {
        return LocalAudio.active();
    }

    public static float progress() {
        return LocalAudio.progress();
    }

    public static float volume() {
        return volume;
    }

    public static void setVolume(float value) {
        volume = Math.max(0.05F, Math.min(1.0F, value));
    }

    public static void play(List<Song> list, int start) {
        queue = new ArrayList<>(list);
        index = start;
        start();
    }

    public static void toggle() {
        if (isPlaying()) {
            stop();
        } else {
            start();
        }
    }

    public static void skip(int step) {
        if (!queue.isEmpty()) {
            index = Math.floorMod(index + step, queue.size());
            start();
        }
    }

    private static void start() {
        stop();
        if (!queue.isEmpty()) {
            LocalAudio.play(current());
            Lyrics.load(current());
        }
    }

    public static void stop() {
        LocalAudio.stop();
        Lyrics.clear();
    }

    private MusicPlayer() {
    }
}
''')

# ---------- beranda dari Audius ----------
p=C+'OnlineSearch.java'
sub(p,'private static HttpURLConnection connect(','static HttpURLConnection connect(')
sub(p,'    static void search(String text) {','''    static List<MusicPlayer.Song> home = null;
    private static boolean loadingHome = false;

    /** lagu yang sedang populer, dipakai sebagai beranda */
    static void loadHome() {
        if (home != null || loadingHome) {
            return;
        }
        loadingHome = true;
        Thread thread = new Thread(() -> {
            List<MusicPlayer.Song> found = new ArrayList<>();
            String error = "";
            try (InputStreamReader in = new InputStreamReader(
                    connect(API + "trending?app_name=MyVehicles").getInputStream(), StandardCharsets.UTF_8)) {
                for (JsonElement element : JsonParser.parseReader(in).getAsJsonObject().getAsJsonArray("data")) {
                    try {
                        JsonObject track = element.getAsJsonObject();
                        found.add(new MusicPlayer.Song("net:" + track.get("id").getAsString(),
                                track.get("title").getAsString(),
                                track.getAsJsonObject("user").get("name").getAsString(),
                                track.get("duration").getAsInt(), 0xFF7E1BCC));
                    } catch (RuntimeException skipped) {
                        // data lagu tidak lengkap
                    }
                }
            } catch (Exception e) {
                error = "Beranda gagal: " + e.getMessage();
            }
            String message = error;
            Minecraft client = Minecraft.getInstance();
            client.execute(() -> {
                loadingHome = false;
                home = message.isEmpty() ? found : null;
                status = message;
                if (client.screen instanceof PhoneScreen phone) {
                    phone.refresh();
                }
            });
        }, "garasiku-beranda");
        thread.setDaemon(true);
        thread.start();
    }

    static void search(String text) {''')
p=C+'PhoneScreen.java'
sub(p,'        for (MusicPlayer.Song song : songs) {\n','''        List<MusicPlayer.Song> pool = new ArrayList<>(songs);
        if (OnlineSearch.home != null) {
            pool.addAll(OnlineSearch.home);
        }
        for (MusicPlayer.Song song : pool) {
''')
sub(p,'    private void initMusic(int left, int top) {\n','    private void initMusic(int left, int top) {\n        OnlineSearch.loadHome();\n')
sub(p,'"No songs found"','OnlineSearch.home == null ? "Memuat beranda..." : "Tidak ada lagu"')

# ---------- pengaturan tampilan, cover, kartu lagu ----------
write(C+'Settings.java','''package id.garasiku.client;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;

/** Pengaturan tampilan, disimpan di musik_hp/tampilan.txt */
final class Settings {
    static final String[] CARD = {"Kiri", "Kanan", "Off"};
    static final String[] SIZE = {"Kecil", "Normal", "Besar"};
    static final String[] COLOR = {"Hijau", "Putih", "Biru", "Pink", "Kuning"};
    static final int[] RGB = {0x40FF80, 0xDDDDDD, 0x40A0FF, 0xFF60C0, 0xFFD030};
    static final float[] SCALE = {0.75F, 1.0F, 1.35F};

    static int card = 0;
    static int cardSize = 1;
    static int lyricColor = 0;
    static int lyricSize = 1;
    static int theme = 0;

    private static Path file() {
        return LocalAudio.folder().resolve("tampilan.txt");
    }

    private static int pick(List<String> lines, int row, int count, int fallback) {
        try {
            return Math.floorMod(Integer.parseInt(lines.get(row).trim()), count);
        } catch (RuntimeException e) {
            return fallback;
        }
    }

    static void load() {
        try {
            if (Files.exists(file())) {
                List<String> lines = Files.readAllLines(file());
                card = pick(lines, 0, CARD.length, 0);
                cardSize = pick(lines, 1, SIZE.length, 1);
                lyricColor = pick(lines, 2, COLOR.length, 0);
                lyricSize = pick(lines, 3, SIZE.length, 1);
                theme = pick(lines, 4, COLOR.length, 0);
                Lyrics.mode = pick(lines, 5, Lyrics.MODES.length, 0);
            }
        } catch (Exception ignored) {
            // pakai bawaan
        }
    }

    static void save() {
        try {
            Files.createDirectories(LocalAudio.folder());
            Files.write(file(), List.of("" + card, "" + cardSize, "" + lyricColor, "" + lyricSize, "" + theme,
                    "" + Lyrics.mode));
        } catch (Exception ignored) {
            // tidak tersimpan, tetap berlaku selama game terbuka
        }
    }

    private Settings() {
    }
}
''')
write(C+'CoverArt.java','''package id.garasiku.client;

import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.nio.ByteBuffer;
import java.nio.IntBuffer;
import java.nio.charset.StandardCharsets;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import net.minecraft.client.gui.GuiGraphics;
import org.lwjgl.stb.STBImage;
import org.lwjgl.system.MemoryStack;
import org.lwjgl.system.MemoryUtil;

/** Cover lagu: diunduh sekali, dikecilkan, lalu digambar per piksel. */
final class CoverArt {
    private static final int SIZE = 28;
    private static final int[] EMPTY = new int[0];
    private static final Map<String, int[]> CACHE = new ConcurrentHashMap<>();

    static void draw(GuiGraphics g, MusicPlayer.Song song, int x, int y) {
        int[] pixels = CACHE.get(song.id());
        if (pixels == null && song.id().startsWith("net:")) {
            CACHE.put(song.id(), EMPTY);
            load(song.id());
        }
        if (pixels == null || pixels.length == 0) {
            g.fill(x, y, x + SIZE, y + SIZE, song.color());
            g.fill(x + 10, y + 10, x + 18, y + 18, 0xFF121212);
            return;
        }
        for (int row = 0; row < SIZE; row++) {
            for (int col = 0; col < SIZE; col++) {
                g.fill(x + col, y + row, x + col + 1, y + row + 1, pixels[row * SIZE + col]);
            }
        }
    }

    private static void load(String id) {
        Thread thread = new Thread(() -> {
            try {
                String url;
                try (InputStreamReader in = new InputStreamReader(OnlineSearch.connect(
                        "https://api.audius.co/v1/tracks/" + id.substring(4) + "?app_name=MyVehicles")
                        .getInputStream(), StandardCharsets.UTF_8)) {
                    JsonObject data = JsonParser.parseReader(in).getAsJsonObject().getAsJsonObject("data");
                    url = data.getAsJsonObject("artwork").get("150x150").getAsString();
                }
                byte[] bytes;
                try (InputStream in = OnlineSearch.connect(url).getInputStream()) {
                    bytes = in.readNBytes(2_000_000);
                }
                decode(id, bytes);
            } catch (Exception ignored) {
                // tanpa cover: tetap kotak warna
            }
        }, "garasiku-cover");
        thread.setDaemon(true);
        thread.start();
    }

    private static void decode(String id, byte[] bytes) {
        ByteBuffer in = MemoryUtil.memAlloc(bytes.length);
        try (MemoryStack stack = MemoryStack.stackPush()) {
            in.put(bytes).flip();
            IntBuffer w = stack.mallocInt(1);
            IntBuffer h = stack.mallocInt(1);
            IntBuffer n = stack.mallocInt(1);
            ByteBuffer image = STBImage.stbi_load_from_memory(in, w, h, n, 4);
            if (image == null) {
                return;
            }
            try {
                int[] pixels = new int[SIZE * SIZE];
                for (int row = 0; row < SIZE; row++) {
                    for (int col = 0; col < SIZE; col++) {
                        int at = (row * h.get(0) / SIZE * w.get(0) + col * w.get(0) / SIZE) * 4;
                        pixels[row * SIZE + col] = 0xFF000000 | (image.get(at) & 255) << 16
                                | (image.get(at + 1) & 255) << 8 | image.get(at + 2) & 255;
                    }
                }
                CACHE.put(id, pixels);
            } finally {
                STBImage.stbi_image_free(image);
            }
        } finally {
            MemoryUtil.memFree(in);
        }
    }

    private CoverArt() {
    }
}
''')
write(C+'NowPlaying.java','''package id.garasiku.client;

import net.minecraft.client.Minecraft;
import net.minecraft.client.gui.GuiGraphics;

/** Kartu lagu di samping layar: cover, judul, penyanyi, progres. */
final class NowPlaying {
    static void render(GuiGraphics g) {
        Minecraft client = Minecraft.getInstance();
        if (client.player == null || client.screen != null || Settings.card == 2 || !LocalAudio.active()) {
            return;
        }
        MusicPlayer.Song song = MusicPlayer.current();
        float scale = Settings.SCALE[Settings.cardSize];
        float x = Settings.card == 0 ? 6.0F : g.guiWidth() - 140.0F * scale - 6.0F;
        float y = g.guiHeight() * 0.22F;
        g.pose().pushMatrix();
        g.pose().translate(x, y);
        g.pose().scale(scale, scale);
        g.fill(0, 0, 140, 38, 0xC0101014);
        g.fill(0, 0, 2, 38, 0xFF000000 | Settings.RGB[Settings.theme]);
        CoverArt.draw(g, song, 6, 5);
        g.drawString(client.font, client.font.plainSubstrByWidth(song.title(), 98), 39, 5, 0xFFFFFFFF, false);
        g.drawString(client.font, client.font.plainSubstrByWidth(song.artist(), 98), 39, 15, 0xFFB3B3B3, false);
        g.fill(39, 29, 109, 31, 0xFF404040);
        g.fill(39, 29, 39 + Math.round(70 * LocalAudio.progress()), 31, 0xFF000000 | Settings.RGB[Settings.theme]);
        int now = (int) Math.max(0, LocalAudio.position());
        g.drawString(client.font, String.format("%d:%02d", now / 60, now % 60), 113, 26, 0xFFB3B3B3, false);
        g.pose().popMatrix();
    }

    private NowPlaying() {
    }
}
''')
sub(C+'TruckHud.java','        LyricsHud.render(graphics, delta.getGameTimeDeltaPartialTick(false));\n',
    '        LyricsHud.render(graphics, delta.getGameTimeDeltaPartialTick(false));\n        NowPlaying.render(graphics);\n')
p=C+'LyricsHud.java'
sub(p,'g.pose().scale(scale, scale);','scale *= Settings.SCALE[Settings.lyricSize];\n        g.pose().scale(scale, scale);')
sub(p,'0x5040FF80','0x50000000 | Settings.RGB[Settings.lyricColor]')
p=C+'Lyrics.java'
sub(p,'        LyricsHud.reset();\n','        LyricsHud.reset();\n        Settings.save();\n')
sub(p,'    static void load(MusicPlayer.Song song) {','''    /** baris di sekitar posisi sekarang; elemen tengah adalah baris aktif */
    static List<String> around(double seconds, int each) {
        List<Line> all = lines;
        List<String> result = new ArrayList<>();
        if (all.isEmpty()) {
            return result;
        }
        int active = -1;
        while (active + 1 < all.size() && all.get(active + 1).time() <= seconds) {
            active++;
        }
        for (int i = active - each; i <= active + each; i++) {
            result.add(i >= 0 && i < all.size() ? all.get(i).text() : "");
        }
        return result;
    }

    static void load(MusicPlayer.Song song) {''')
s=read('gradle.properties'); write('gradle.properties',re.sub(r'(?m)^mod_version=.*','mod_version=3.2.0',s))
print('patch 19 selesai')
PYEOF
# SELESAI-PENUH
