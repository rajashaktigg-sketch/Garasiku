#!/usr/bin/env bash
# Patch 15: musik streaming, playlist, lirik melayang, pintu per sisi, part kursi (2.8.0)
set -e
python3 - <<'PYEOF'
import json, os, re, glob
J='src/main/java/id/garasiku/'; C=J+'client/'; A='src/main/resources/assets/garasiku/'; D='src/main/resources/data/garasiku/'
def read(p): return open(p,encoding='utf-8').read()
def write(p,s):
    os.makedirs(os.path.dirname(p) or '.',exist_ok=True); open(p,'w',encoding='utf-8').write(s)
def sub(p,old,new,n=1):
    s=read(p); assert s.count(old)==n,(p,old,s.count(old)); write(p,s.replace(old,new))

# ================= 1. musik diputar sambil diunduh =================
p=C+'OnlineSearch.java'
s=read(p); a=s.index('    static Path download(String id)'); b=s.index('    private OnlineSearch()')
s=s[:a]+'''    /** aliran MP3, dibaca sambil diputar */
    static InputStream open(String id) throws IOException {
        return connect(API + id + "/stream?app_name=MyVehicles").getInputStream();
    }

'''+s[b:]
s=s.replace('import java.nio.file.StandardCopyOption;\n','')
write(p,s)
assert 'class LocalAudio' in read(C+'LocalAudio.java')
write(C+'LocalAudio.java','''package id.garasiku.client;

import java.io.BufferedInputStream;
import java.io.InputStream;
import java.nio.ByteBuffer;
import java.nio.IntBuffer;
import java.nio.ShortBuffer;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;
import java.util.concurrent.LinkedBlockingDeque;
import java.util.concurrent.TimeUnit;
import javazoom.jl.decoder.Bitstream;
import javazoom.jl.decoder.Decoder;
import javazoom.jl.decoder.Header;
import javazoom.jl.decoder.SampleBuffer;
import net.fabricmc.loader.api.FabricLoader;
import org.lwjgl.openal.AL10;
import org.lwjgl.stb.STBVorbis;
import org.lwjgl.system.MemoryStack;
import org.lwjgl.system.MemoryUtil;
import org.lwjgl.system.libc.LibCStdlib;

/** Pemutar MP3/OGG streaming lewat OpenAL (client saja). */
final class LocalAudio {
    /** satu lagu: diisi thread decoder, dibaca thread client */
    private static final class Feed {
        final LinkedBlockingDeque<short[]> chunks = new LinkedBlockingDeque<>(1200);
        volatile int channels;
        volatile int rate;
        volatile boolean done;
        volatile boolean cancelled;
        volatile String error;
    }

    private static final int AHEAD = 12;
    private static Feed feed;
    private static int source = 0;
    private static final ArrayDeque<int[]> QUEUED = new ArrayDeque<>();
    private static double played = 0;
    private static int duration = 0;
    static String status = "";

    static Path folder() {
        return FabricLoader.getInstance().getGameDir().resolve("musik_hp");
    }

    static List<String> files() {
        List<String> names = new ArrayList<>();
        try {
            Files.createDirectories(folder());
            try (java.util.stream.Stream<Path> list = Files.list(folder())) {
                list.filter(Files::isRegularFile).forEach(p -> {
                    String name = p.getFileName().toString();
                    String low = name.toLowerCase(Locale.ROOT);
                    if (low.endsWith(".mp3") || low.endsWith(".ogg")) {
                        names.add(name);
                    }
                });
            }
        } catch (Exception e) {
            status = "Folder error";
        }
        names.sort(String.CASE_INSENSITIVE_ORDER);
        return names;
    }

    static boolean active() {
        return feed != null;
    }

    static void play(MusicPlayer.Song song) {
        stop();
        Feed mine = new Feed();
        feed = mine;
        duration = song.seconds();
        status = "Memuat...";
        String id = song.id();
        Thread thread = new Thread(() -> {
            try {
                if (id.startsWith("net:")) {
                    mp3(mine, OnlineSearch.open(id.substring(4)));
                } else {
                    Path path = folder().resolve(id.substring(5));
                    if (id.toLowerCase(Locale.ROOT).endsWith(".mp3")) {
                        mp3(mine, Files.newInputStream(path));
                    } else {
                        ogg(mine, path);
                    }
                }
            } catch (Throwable e) {
                mine.error = e.getClass().getSimpleName();
            }
            mine.done = true;
        }, "garasiku-musik");
        thread.setDaemon(true);
        thread.start();
    }

    private static boolean put(Feed target, short[] chunk) throws InterruptedException {
        while (!target.cancelled) {
            if (target.chunks.offer(chunk, 200, TimeUnit.MILLISECONDS)) {
                return true;
            }
        }
        return false;
    }

    private static void mp3(Feed target, InputStream raw) throws Exception {
        try (InputStream in = new BufferedInputStream(raw, 1 << 16)) {
            Bitstream stream = new Bitstream(in);
            Decoder decoder = new Decoder();
            short[] chunk = null;
            int length = 0;
            Header header;
            while (!target.cancelled && (header = stream.readFrame()) != null) {
                SampleBuffer out = (SampleBuffer) decoder.decodeFrame(header, stream);
                target.channels = out.getChannelCount();
                target.rate = out.getSampleFrequency();
                int n = out.getBufferLength();
                if (chunk == null) {
                    // potongan sekitar seperempat detik
                    chunk = new short[target.rate * target.channels / 4 + 4608];
                    length = 0;
                }
                System.arraycopy(out.getBuffer(), 0, chunk, length, n);
                length += n;
                stream.closeFrame();
                if (length >= target.rate * target.channels / 4) {
                    if (!put(target, Arrays.copyOf(chunk, length))) {
                        return;
                    }
                    chunk = null;
                }
            }
            if (chunk != null && length > 0) {
                put(target, Arrays.copyOf(chunk, length));
            }
        }
    }

    private static void ogg(Feed target, Path path) throws Exception {
        byte[] bytes = Files.readAllBytes(path);
        ByteBuffer in = MemoryUtil.memAlloc(bytes.length);
        try (MemoryStack stack = MemoryStack.stackPush()) {
            in.put(bytes).flip();
            IntBuffer channels = stack.mallocInt(1);
            IntBuffer rate = stack.mallocInt(1);
            ShortBuffer out = STBVorbis.stb_vorbis_decode_memory(in, channels, rate);
            if (out == null) {
                throw new IllegalStateException("ogg");
            }
            try {
                target.channels = channels.get(0);
                target.rate = rate.get(0);
                int step = target.rate * target.channels / 4;
                while (out.hasRemaining()) {
                    short[] chunk = new short[Math.min(step, out.remaining())];
                    out.get(chunk);
                    if (!put(target, chunk)) {
                        return;
                    }
                }
            } finally {
                LibCStdlib.free(out);
            }
        } finally {
            MemoryUtil.memFree(in);
        }
    }

    /** dipanggil tiap tick; true kalau lagu sudah habis */
    static boolean tick(boolean paused) {
        if (feed == null) {
            return false;
        }
        if (source == 0) {
            if (feed.done && feed.chunks.isEmpty()) {
                String error = feed.error;
                stop();
                status = "Gagal: " + (error == null ? "kosong" : error);
                return false;
            }
            if (paused || feed.chunks.size() < 2 && !feed.done) {
                return false;
            }
            if (feed.channels < 1 || feed.channels > 2) {
                stop();
                status = "Gagal: format";
                return false;
            }
            source = AL10.alGenSources();
            AL10.alSourcei(source, AL10.AL_SOURCE_RELATIVE, AL10.AL_TRUE);
            AL10.alSource3f(source, AL10.AL_POSITION, 0F, 0F, 0F);
            AL10.alSourcef(source, AL10.AL_ROLLOFF_FACTOR, 0F);
        }
        for (int done = AL10.alGetSourcei(source, AL10.AL_BUFFERS_PROCESSED); done > 0; done--) {
            AL10.alSourceUnqueueBuffers(source);
            int[] finished = QUEUED.poll();
            if (finished != null) {
                played += finished[1] / (double) (feed.channels * feed.rate);
                AL10.alDeleteBuffers(finished[0]);
            }
        }
        while (QUEUED.size() < AHEAD && !feed.chunks.isEmpty()) {
            short[] chunk = feed.chunks.poll();
            ShortBuffer data = MemoryUtil.memAllocShort(chunk.length);
            try {
                data.put(chunk).flip();
                int buffer = AL10.alGenBuffers();
                AL10.alBufferData(buffer, feed.channels == 1 ? AL10.AL_FORMAT_MONO16 : AL10.AL_FORMAT_STEREO16,
                        data, feed.rate);
                AL10.alSourceQueueBuffers(source, buffer);
                QUEUED.add(new int[] {buffer, chunk.length});
            } finally {
                MemoryUtil.memFree(data);
            }
        }
        AL10.alSourcef(source, AL10.AL_GAIN, MusicPlayer.volume());
        int state = AL10.alGetSourcei(source, AL10.AL_SOURCE_STATE);
        if (paused) {
            if (state == AL10.AL_PLAYING) {
                AL10.alSourcePause(source);
            }
        } else if (state != AL10.AL_PLAYING && !QUEUED.isEmpty()) {
            AL10.alSourcePlay(source);
            status = "";
        }
        if (feed.done && feed.chunks.isEmpty() && QUEUED.isEmpty()) {
            stop();
            return true;
        }
        return false;
    }

    /** posisi lagu dalam detik, -1 kalau belum bunyi */
    static double position() {
        if (source == 0) {
            return -1;
        }
        return played + AL10.alGetSourcef(source, 0x1024); // 0x1024 = AL_SEC_OFFSET
    }

    static float progress() {
        double now = position();
        return now < 0 || duration <= 0 ? 0F : (float) Math.min(1.0, now / duration);
    }

    static void stop() {
        if (feed != null) {
            feed.cancelled = true;
            feed = null;
        }
        status = "";
        played = 0;
        if (source != 0) {
            AL10.alSourceStop(source);
            AL10.alSourcei(source, AL10.AL_BUFFER, 0);
            AL10.alDeleteSources(source);
            source = 0;
        }
        for (int[] queued : QUEUED) {
            AL10.alDeleteBuffers(queued[0]);
        }
        QUEUED.clear();
    }

    private LocalAudio() {
    }
}
''')
p=C+'MusicPlayer.java'
sub(p,'''            LocalAudio.play(current().id());
            return;''','''            LocalAudio.play(current());
            Lyrics.load(current());
            return;''')
sub(p,'        LocalAudio.stop();\n','        LocalAudio.stop();\n        Lyrics.clear();\n')
sub(p,'                if (LocalAudio.tick(client.isPaused())) {','                if (LocalAudio.tick(client.isPaused())) {')

# ================= 2. playlist =================
write(C+'Playlist.java','''package id.garasiku.client;

import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;

/** Playlist disimpan di musik_hp/playlist.txt */
final class Playlist {
    private static List<MusicPlayer.Song> songs;

    private static Path file() {
        return LocalAudio.folder().resolve("playlist.txt");
    }

    static List<MusicPlayer.Song> songs() {
        if (songs == null) {
            songs = new ArrayList<>();
            try {
                if (Files.exists(file())) {
                    for (String line : Files.readAllLines(file(), StandardCharsets.UTF_8)) {
                        String[] v = line.split("\\t");
                        if (v.length == 5) {
                            songs.add(new MusicPlayer.Song(v[0], v[1], v[2], Integer.parseInt(v[3]),
                                    Integer.parseInt(v[4])));
                        }
                    }
                }
            } catch (Exception ignored) {
                // file rusak: mulai dari playlist kosong
            }
        }
        return songs;
    }

    static boolean contains(MusicPlayer.Song song) {
        return songs().stream().anyMatch(s -> s.id().equals(song.id()));
    }

    static void add(MusicPlayer.Song song) {
        if (!contains(song)) {
            songs().add(song);
            save();
        }
    }

    static void remove(MusicPlayer.Song song) {
        songs().removeIf(s -> s.id().equals(song.id()));
        save();
    }

    private static void save() {
        List<String> lines = new ArrayList<>();
        for (MusicPlayer.Song s : songs()) {
            lines.add(s.id() + "\\t" + clean(s.title()) + "\\t" + clean(s.artist()) + "\\t" + s.seconds() + "\\t" + s.color());
        }
        try {
            Files.createDirectories(LocalAudio.folder());
            Files.write(file(), lines, StandardCharsets.UTF_8);
        } catch (Exception ignored) {
            // gagal menyimpan: playlist tetap ada selama game terbuka
        }
    }

    private static String clean(String text) {
        return text.replace('\\t', ' ').replace('\\n', ' ').replace('\\r', ' ');
    }

    private Playlist() {
    }
}
''')
p=C+'PhoneScreen.java'
sub(p,'    private int page = 0;\n','    private int page = 0;\n    private boolean showPlaylist = false;\n')
sub(p,'    private List<MusicPlayer.Song> results() {\n','''    private List<MusicPlayer.Song> results() {
        if (showPlaylist) {
            return new ArrayList<>(Playlist.songs());
        }
''')
sub(p,'add("", left + 6, top + 36 + row * 21, 128, 20, () -> MusicPlayer.play(found, number));','''add("", left + 6, top + 36 + row * 21, 110, 20, () -> MusicPlayer.play(found, number));
            MusicPlayer.Song song = found.get(number);
            String mark = showPlaylist ? "-" : Playlist.contains(song) ? "*" : "+";
            add(mark, left + 117, top + 36 + row * 21, 17, 20, () -> {
                if (showPlaylist) {
                    Playlist.remove(song);
                } else {
                    Playlist.add(song);
                }
                rebuildWidgets();
            });''')
sub(p,'add("Cari online", left + 38, top + 121, 64, 16, () -> OnlineSearch.search(query));','''add("Cari", left + 38, top + 121, 30, 16, () -> {
            showPlaylist = false;
            page = 0;
            OnlineSearch.search(query);
            rebuildWidgets();
        });
        add(showPlaylist ? "Semua" : "Playlist", left + 70, top + 121, 32, 16, () -> {
            showPlaylist = !showPlaylist;
            page = 0;
            rebuildWidgets();
        });
        add(Lyrics.enabled ? "Lirik" : "Off", left + 101, top + 180, 33, 16, () -> {
            Lyrics.enabled = !Lyrics.enabled;
            rebuildWidgets();
        });''')
sub(p,'new AbstractSliderButton(left + 6, top + 180, 128, 16,','new AbstractSliderButton(left + 6, top + 180, 93, 16,')
sub(p,'font.plainSubstrByWidth(song.title(), 100)','font.plainSubstrByWidth(song.title(), 82)')
sub(p,'g.drawString(font, song.artist(), left + 28, y + 11, 0xFFB3B3B3, false);','g.drawString(font, font.plainSubstrByWidth(song.artist(), 56), left + 28, y + 11, 0xFFB3B3B3, false);')
sub(p,'left + 108, y + 11, 0xFFB3B3B3, false);','left + 91, y + 11, 0xFFB3B3B3, false);')
sub(p,'"No songs found"','showPlaylist ? "Playlist kosong (+)" : "No songs found"')

# ================= 3. lirik melayang =================
write(C+'Lyrics.java','''package id.garasiku.client;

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
import java.util.Locale;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import net.minecraft.client.Minecraft;

/** Lirik tersinkron dari LRCLIB, diambil terpisah supaya lagu tidak menunggu. */
final class Lyrics {
    private record Line(double time, String text) { }

    private static final Pattern STAMP = Pattern.compile("^\\\\[(\\\\d+):(\\\\d+(?:\\\\.\\\\d+)?)\\\\](.*)$");
    static boolean enabled = true;
    private static volatile List<Line> lines = List.of();
    private static volatile int request = 0;

    static void clear() {
        request++;
        lines = List.of();
    }

    static String at(double seconds) {
        String text = "";
        for (Line line : lines) {
            if (line.time() > seconds) {
                break;
            }
            text = line.text();
        }
        return text;
    }

    static void load(MusicPlayer.Song song) {
        int mine = ++request;
        lines = List.of();
        Thread thread = new Thread(() -> {
            String title = tidy(song.title());
            String artist = song.artist();
            int dash = title.indexOf(" - ");
            if (dash > 0) {
                artist = title.substring(0, dash).trim();
                title = title.substring(dash + 3).trim();
            }
            List<Line> found = search(title + " " + artist, title, song.seconds());
            if (found.isEmpty()) {
                found = search(title, title, song.seconds());
            }
            if (mine == request) {
                lines = found;
            }
        }, "garasiku-lirik");
        thread.setDaemon(true);
        thread.start();
    }

    private static String tidy(String title) {
        return title.replaceAll("\\\\([^)]*\\\\)|\\\\[[^\\\\]]*\\\\]", "")
                .replaceAll("(?i)\\\\b(feat|ft)\\\\.? .*$", "")
                .replaceAll("(?i)\\\\.(mp3|ogg)$", "")
                .trim();
    }

    private static String plain(String text) {
        return text.toLowerCase(Locale.ROOT).replaceAll("[^\\\\p{L}\\\\p{N}]", "");
    }

    private static List<Line> search(String query, String title, int seconds) {
        try {
            HttpURLConnection c = (HttpURLConnection) URI.create("https://lrclib.net/api/search?q="
                    + URLEncoder.encode(query, StandardCharsets.UTF_8)).toURL().openConnection();
            c.setConnectTimeout(6000);
            c.setReadTimeout(12000);
            c.setRequestProperty("User-Agent", "MyVehicles (Minecraft mod)");
            try (InputStreamReader in = new InputStreamReader(c.getInputStream(), StandardCharsets.UTF_8)) {
                for (JsonElement element : JsonParser.parseReader(in).getAsJsonArray()) {
                    JsonObject entry = element.getAsJsonObject();
                    if (!entry.has("syncedLyrics") || entry.get("syncedLyrics").isJsonNull()) {
                        continue;
                    }
                    String name = plain(entry.get("trackName").getAsString());
                    String wanted = plain(title);
                    if (wanted.isEmpty() || !(name.contains(wanted) || wanted.contains(name))) {
                        continue;
                    }
                    // durasi harus mirip supaya liriknya pas
                    if (seconds > 0 && Math.abs(entry.get("duration").getAsDouble() - seconds) > 8) {
                        continue;
                    }
                    List<Line> result = new ArrayList<>();
                    for (String row : entry.get("syncedLyrics").getAsString().split("\\n")) {
                        Matcher m = STAMP.matcher(row.trim());
                        if (m.matches()) {
                            result.add(new Line(Integer.parseInt(m.group(1)) * 60 + Double.parseDouble(m.group(2)),
                                    m.group(3).trim()));
                        }
                    }
                    return result;
                }
            }
        } catch (Exception e) {
            // tanpa lirik, lagu tetap jalan
        }
        return List.of();
    }

    private Lyrics() {
    }
}
''')
write(C+'LyricsHud.java','''package id.garasiku.client;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import net.minecraft.client.Minecraft;
import net.minecraft.client.gui.GuiGraphics;
import net.minecraft.world.phys.Vec3;

/** Lirik "melayang" di dunia: posisinya mengikuti pemain dengan halus, digambar di HUD. */
final class LyricsHud {
    private static Vec3 anchor;
    private static long last;

    static void render(GuiGraphics g, float partialTick) {
        Minecraft client = Minecraft.getInstance();
        if (client.player == null || client.screen != null || !Lyrics.enabled || !LocalAudio.active()) {
            anchor = null;
            return;
        }
        double seconds = LocalAudio.position();
        String text = seconds < 0 ? "" : Lyrics.at(seconds);
        Vec3 eye = client.player.getEyePosition(partialTick);
        float yaw = client.player.getViewYRot(partialTick);
        Vec3 ahead = Vec3.directionFromRotation(0.0F, yaw);
        Vec3 side = ahead.yRot((float) (-Math.PI / 2));
        Vec3 target = eye.add(ahead.scale(6.0)).add(side.scale(2.0)).add(0.0, 0.8, 0.0);
        long now = System.nanoTime();
        double step = Math.min(0.1, (now - last) / 1.0e9);
        last = now;
        if (anchor == null || anchor.distanceTo(target) > 14.0) {
            anchor = target;
        } else {
            anchor = anchor.add(target.subtract(anchor).scale(1.0 - Math.exp(-step * 2.5)));
        }
        if (text.isEmpty()) {
            return;
        }

        // proyeksi posisi dunia ke layar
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
        float x = (float) (g.guiWidth() / 2.0 + relative.dot(right) / depth * focal);
        float y = (float) (g.guiHeight() / 2.0 - relative.dot(up) / depth * focal);
        float scale = (float) Math.max(0.8, Math.min(2.2, 10.0 / depth));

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
        int top = -rows.size() * 5;
        for (int i = 0; i < rows.size(); i++) {
            String line = rows.get(i);
            int left = -client.font.width(line) / 2;
            int lineTop = top + i * 10;
            for (int dx = -1; dx <= 1; dx++) {
                for (int dy = -1; dy <= 1; dy++) {
                    if (dx != 0 || dy != 0) {
                        g.drawString(client.font, line, left + dx, lineTop + dy, 0x5040FF80, false);
                    }
                }
            }
            g.drawString(client.font, line, left, lineTop, 0xFFF0FFE8, false);
        }
        g.pose().popMatrix();
    }

    private LyricsHud() {
    }
}
''')
sub(C+'TruckHud.java','        Minecraft client = Minecraft.getInstance();\n','        Minecraft client = Minecraft.getInstance();\n        LyricsHud.render(graphics, delta.getGameTimeDeltaPartialTick(false));\n')

# ================= 4. pintu per sisi =================
p=J+'entity/PickupTruckEntity.java'
sub(p,'''    private static final EntityDataAccessor<Boolean> DOOR =
            SynchedEntityData.defineId(PickupTruckEntity.class, EntityDataSerializers.BOOLEAN);''','''    private static final EntityDataAccessor<Integer> DOOR =
            SynchedEntityData.defineId(PickupTruckEntity.class, EntityDataSerializers.INT);''')
sub(p,'builder.define(DOOR, false);','builder.define(DOOR, 0);\n        builder.define(SEAT_PART, true);')
sub(p,'    private boolean doorHeld;\n    private int doorTimer;\n','    private int doorHeld;\n    private final int[] doorTimer = new int[2];\n')
sub(p,'    private float door;\n    private float doorOld;\n','    private final float[] door = new float[2];\n    private final float[] doorOld = new float[2];\n')
sub(p,'            doorOld = door;\n            door = Mth.approach(door, entityData.get(DOOR) ? 1.0F : 0.0F, 0.12F);\n','''            for (int side = 0; side < 2; side++) {
                doorOld[side] = door[side];
                door[side] = Mth.approach(door[side], (entityData.get(DOOR) >> side & 1) == 1 ? 1.0F : 0.0F, 0.12F);
            }
''')
s=read(p); a=s.index('    public void toggleDoor() {'); b=s.index('    public boolean isBeaconOn()')
s=s[:a]+'''    /** 0 = sisi pintu pertama, 1 = sisi seberang; dihitung dari posisi relatif kendaraan */
    private int sideAt(Vec3 where) {
        if (getVariant() == 6) {
            return 0; // bus: satu pintu
        }
        return where.subtract(position()).yRot(getYRot() * Mth.DEG_TO_RAD).x > 0 ? 0 : 1;
    }

    private int sideOf(Entity who) {
        int seat = who.getVehicle() == this ? seatOf(who) : -1;
        if (seat >= 0 && getVariant() != 6) {
            return seats()[seat][0] >= 0 ? 0 : 1;
        }
        return sideAt(who.position());
    }

    public void toggleDoor(Player player) {
        int side = sideOf(player);
        doorHeld ^= 1 << side;
        doorTimer[side] = 0;
        playSound((doorHeld >> side & 1) == 1 ? SoundEvents.IRON_DOOR_OPEN : SoundEvents.IRON_DOOR_CLOSE, 0.7F, 1.3F);
    }

    public float getDoorAmount(float partialTick, int side) {
        return Mth.lerp(partialTick, doorOld[side], door[side]);
    }

'''+s[b:]
write(p,s)
sub(p,'''        if (doorTimer > 0) {
            doorTimer--;
        }
        entityData.set(DOOR, doorHeld || doorTimer > 0);''','''        int open = doorHeld;
        for (int side = 0; side < 2; side++) {
            if (doorTimer[side] > 0) {
                doorTimer[side]--;
                open |= 1 << side;
            }
        }
        entityData.set(DOOR, open);''')
sub(p,'        super.addPassenger(passenger);\n        doorTimer = 20;\n','        int entry = sideAt(passenger.position());\n        super.addPassenger(passenger);\n        doorTimer[entry] = 20;\n')
sub(p,'        super.removePassenger(passenger);\n        doorTimer = 20;\n','        int exit = sideOf(passenger);\n        int seated = seatOf(passenger);\n        if (seated >= 0 && getVariant() != 6) {\n            exit = seats()[seated][0] >= 0 ? 0 : 1;\n        }\n        super.removePassenger(passenger);\n        doorTimer[exit] = 20;\n')
sub(J+'network/ModNetworking.java','truck.toggleDoor();','truck.toggleDoor(player);',2)
sub(C+'PickupTruckRenderState.java','public float door;','public float door;\n    public float door2;\n    public boolean seat;')
sub(C+'PickupTruckRenderer.java','state.door = entity.getDoorAmount(partialTick);','state.door = entity.getDoorAmount(partialTick, 0);\n        state.door2 = entity.getDoorAmount(partialTick, 1);\n        state.seat = entity.hasSeat();')

# ================= 5. part kursi =================
p=C+'PickupTruckModel.java'
sub(p,'doors[i][s].yRot = state.door * (s == 0 ? 1.15F : -1.15F);','doors[i][s].yRot = (s == 0 ? state.door : -state.door2) * 1.15F;')
s=read(p); made=[]
for i in range(24):
    start=s.index('        root.addOrReplaceChild("body_%d", '%i); end=s.index(', PartPose.ZERO);',start)
    body=s[start:end]
    cushions=re.findall(r'\n                \.texOffs\(0, 208\)\.addBox\([^)]*\)',body)
    if not cushions: continue
    for c in cushions: body=body.replace(c,'',1)
    extra='        root.addOrReplaceChild("seats_%d", CubeListBuilder.create()%s, PartPose.ZERO);\n'%(i,''.join(cushions))
    s=s[:start]+extra+body+s[end:]; made.append(i)
assert len(made)>=15, made
def rep(old,new):
    global s; assert s.count(old)==1,old; s=s.replace(old,new)
rep('    private final ModelPart phone;\n','    private final ModelPart phone;\n    private final ModelPart[] seatParts = new ModelPart[24];\n')
rep('        phone = root.getChild("phone");\n','''        phone = root.getChild("phone");
        for (int i = 0; i < 24; i++) {
            seatParts[i] = root.hasChild("seats_" + i) ? root.getChild("seats_" + i) : null;
        }
''')
rep('        jacks.visible = state.lifted;\n','''        jacks.visible = state.lifted;
        for (int i = 0; i < 24; i++) {
            if (seatParts[i] != null) {
                seatParts[i].visible = i == v && state.seat;
            }
        }
''')
write(p,s)
p=J+'entity/PickupTruckEntity.java'
sub(p,'    public boolean isReady() {\n        return getWheels() == neededWheels() && getMotor() == 2 && !isLifted();','''    private static final EntityDataAccessor<Boolean> SEAT_PART =
            SynchedEntityData.defineId(PickupTruckEntity.class, EntityDataSerializers.BOOLEAN);

    public boolean hasSeat() {
        return entityData.get(SEAT_PART);
    }

    public boolean isReady() {
        return getWheels() == neededWheels() && getMotor() == 2 && hasSeat() && !isLifted();''')
sub(p,'        entityData.set(MOTOR, 0);\n        entityData.set(FUEL, 0.0F);\n','        entityData.set(MOTOR, 0);\n        entityData.set(SEAT_PART, false);\n        entityData.set(FUEL, 0.0F);\n')
sub(p,'        boolean motor = stack.is(ModItems.ENGINE);\n        if (!(jack || wrench || wheel || motor)) {','        boolean motor = stack.is(ModItems.ENGINE);\n        boolean seat = stack.is(ModItems.CAR_SEAT);\n        if (!(jack || wrench || wheel || motor || seat)) {')
sub(p,'        } else if (motor) {\n','''        } else if (seat) {
            if (!hasSeat()) {
                entityData.set(SEAT_PART, true);
                stack.consume(1, player);
                playSound(SoundEvents.IRON_DOOR_CLOSE, 0.7F, 1.2F);
                message(player, "seat_in");
            }
        } else if (motor) {
''')
sub(p,'                drop(ModItems.ENGINE, 1);\n            } else if (getWheels() > 0) {','''                drop(ModItems.ENGINE, 1);
            } else if (hasSeat()) {
                entityData.set(SEAT_PART, false);
                drop(ModItems.CAR_SEAT, 1);
            } else if (getWheels() > 0) {''')
sub(p,'            message(player, "engine_tight");\n','            message(player, hasSeat() ? "engine_tight" : "need_seat");\n')
sub(p,'            drop(ModItems.ENGINE, getMotor() > 0 ? 1 : 0);\n','            drop(ModItems.ENGINE, getMotor() > 0 ? 1 : 0);\n            drop(ModItems.CAR_SEAT, hasSeat() ? 1 : 0);\n')
sub(p,'entityData.set(PHONE, input.getBooleanOr("Phone", false));','entityData.set(PHONE, input.getBooleanOr("Phone", false));\n        entityData.set(SEAT_PART, input.getBooleanOr("SeatPart", true));')
sub(p,'output.putBoolean("Phone", hasPhone());','output.putBoolean("Phone", hasPhone());\n        output.putBoolean("SeatPart", hasSeat());')
sub(J+'registry/ModItems.java','    private static Item frame(','    public static final Item CAR_SEAT = register("car_seat", Item::new, new Item.Properties().stacksTo(16));\n\n    private static Item frame(')
sub(J+'registry/ModTabs.java','output.accept(ModItems.WRENCH);\n','output.accept(ModItems.WRENCH);\n                    output.accept(ModItems.CAR_SEAT);\n')
write(D+'recipe/car_seat.json',json.dumps({'type':'minecraft:crafting_shaped','category':'misc','pattern':['L ','LL','II'],
    'key':{'L':'minecraft:leather','I':'minecraft:iron_nugget'},'result':{'id':'garasiku:car_seat','count':1}}))
# resep kendaraan jadi juga butuh kursi
count=0
for f in glob.glob(D+'recipe/*.json'):
    d=json.loads(read(f))
    if 'garasiku:engine' not in d.get('key',{}).values() or d['result']['id']=='garasiku:engine': continue
    rows=[r.ljust(3) for r in d['pattern']]
    if len(rows)<3: rows.append(' S ')
    else:
        r=rows[2]; i=1 if r[1]==' ' else r.index(' '); rows[2]=r[:i]+'S'+r[i+1:]
    d['pattern']=rows; d['key']['S']='garasiku:car_seat'; write(f,json.dumps(d)); count+=1
assert count>=24, count
def face(c):
    u,v=c%4*4+1,c//4*4+1
    return {k:{'uv':[u,v,u+2,v+2],'texture':'#p'} for k in ('north','south','east','west','up','down')}
els=[{'from':a,'to':b,'faces':face(c)} for a,b,c in (([3,4,3],[13,7,13],6),([3,7,10],[13,16,13],6),([7,0,7],[9,4,9],3),([4,0,4],[12,1,12],2))]
write(A+'models/item/car_seat.json',json.dumps({'parent':'minecraft:block/block','textures':{'p':'garasiku:block/veh','particle':'garasiku:block/veh'},'elements':els}))
write(A+'items/car_seat.json',json.dumps({'model':{'type':'minecraft:model','model':'garasiku:item/car_seat'}}))
for lang,vals in (('id_id',('Kursi Kendaraan','Kursi terpasang','Pasang kursi dulu')),('en_us',('Vehicle Seat','Seat installed','Install a seat'))):
    p=A+'lang/%s.json'%lang; d=json.loads(read(p))
    d['item.garasiku.car_seat'],d['message.garasiku.seat_in'],d['message.garasiku.need_seat']=vals
    write(p,json.dumps(d,ensure_ascii=False,indent=1))
s=read('gradle.properties'); write('gradle.properties',re.sub(r'(?m)^mod_version=.*','mod_version=2.8.0',s))
print('patch 15 selesai')
PYEOF
# SELESAI-PENUH
