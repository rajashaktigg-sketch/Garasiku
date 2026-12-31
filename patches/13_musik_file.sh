#!/usr/bin/env bash
# Patch 13: app Musik HP memutar MP3/OGG milik sendiri dari folder musik_hp - 2.6.0
set -e
python3 - <<'PYEOF'
J='src/main/java/id/garasiku/client/'
def read(p): return open(p,encoding='utf-8').read()
def write(p,s): open(p,'w',encoding='utf-8').write(s)
def sub(p,old,new):
    s=read(p)
    assert old in s, 'anchor tidak ketemu di %s: %s' % (p,old)
    write(p,s.replace(old,new,1))

write(J+'LocalAudio.java','''package id.garasiku.client;

import java.io.InputStream;
import java.nio.ByteBuffer;
import java.nio.IntBuffer;
import java.nio.ShortBuffer;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;
import java.util.stream.Stream;
import javazoom.jl.decoder.Bitstream;
import javazoom.jl.decoder.Decoder;
import javazoom.jl.decoder.Header;
import javazoom.jl.decoder.SampleBuffer;
import net.fabricmc.loader.api.FabricLoader;
import net.minecraft.client.Minecraft;
import org.lwjgl.openal.AL10;
import org.lwjgl.stb.STBVorbis;
import org.lwjgl.system.MemoryStack;
import org.lwjgl.system.MemoryUtil;
import org.lwjgl.system.libc.LibCStdlib;

/** Memutar file MP3/OGG dari folder musik_hp lewat OpenAL (client saja). */
final class LocalAudio {
    private static final int MAX_SAMPLES = 44100 * 2 * 600; // sekitar 10 menit stereo

    private record Pcm(short[] data, int length, int channels, int rate) { }

    private static int source = 0;
    private static int buffer = 0;
    private static int request = 0;
    private static boolean loading = false;
    private static float seconds = 0;
    static String status = "";

    static Path folder() {
        return FabricLoader.getInstance().getGameDir().resolve("musik_hp");
    }

    static List<String> files() {
        List<String> names = new ArrayList<>();
        try {
            Files.createDirectories(folder());
            try (Stream<Path> list = Files.list(folder())) {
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
        return loading || source != 0;
    }

    static void play(String name) {
        stop();
        int mine = ++request;
        loading = true;
        status = "Loading...";
        Path path = folder().resolve(name);
        Thread thread = new Thread(() -> {
            try {
                Pcm pcm = name.toLowerCase(Locale.ROOT).endsWith(".mp3") ? mp3(path) : ogg(path);
                Minecraft.getInstance().execute(() -> start(mine, pcm));
            } catch (Throwable e) {
                Minecraft.getInstance().execute(() -> fail(mine, e.getClass().getSimpleName()));
            }
        }, "garasiku-musik");
        thread.setDaemon(true);
        thread.start();
    }

    private static void fail(int mine, String reason) {
        if (mine == request) {
            stop();
            status = "Gagal: " + reason;
        }
    }

    private static void start(int mine, Pcm pcm) {
        if (mine != request) {
            return;
        }
        loading = false;
        if (pcm.length() == 0 || pcm.channels() < 1 || pcm.channels() > 2) {
            fail(mine, "format");
            return;
        }
        ShortBuffer data = MemoryUtil.memAllocShort(pcm.length());
        try {
            data.put(pcm.data(), 0, pcm.length()).flip();
            AL10.alGetError();
            buffer = AL10.alGenBuffers();
            AL10.alBufferData(buffer, pcm.channels() == 1 ? AL10.AL_FORMAT_MONO16 : AL10.AL_FORMAT_STEREO16,
                    data, pcm.rate());
            source = AL10.alGenSources();
            AL10.alSourcei(source, AL10.AL_BUFFER, buffer);
            AL10.alSourcei(source, AL10.AL_SOURCE_RELATIVE, AL10.AL_TRUE);
            AL10.alSource3f(source, AL10.AL_POSITION, 0F, 0F, 0F);
            AL10.alSourcef(source, AL10.AL_ROLLOFF_FACTOR, 0F);
            AL10.alSourcef(source, AL10.AL_GAIN, MusicPlayer.volume());
            AL10.alSourcePlay(source);
            if (AL10.alGetError() != AL10.AL_NO_ERROR) {
                fail(mine, "audio");
                return;
            }
            seconds = pcm.length() / (float) (pcm.channels() * pcm.rate());
            status = "";
        } finally {
            MemoryUtil.memFree(data);
        }
    }

    /** dipanggil tiap tick; true kalau lagu sudah habis */
    static boolean tick(boolean paused) {
        if (source == 0) {
            return false;
        }
        int state = AL10.alGetSourcei(source, AL10.AL_SOURCE_STATE);
        if (paused) {
            if (state == AL10.AL_PLAYING) {
                AL10.alSourcePause(source);
            }
            return false;
        }
        if (state == AL10.AL_PAUSED) {
            AL10.alSourcePlay(source);
        }
        AL10.alSourcef(source, AL10.AL_GAIN, MusicPlayer.volume());
        return state == AL10.AL_STOPPED;
    }

    static float progress() {
        if (source == 0 || seconds <= 0) {
            return 0F;
        }
        return Math.min(1F, AL10.alGetSourcef(source, 0x1024) / seconds); // 0x1024 = AL_SEC_OFFSET
    }

    static void stop() {
        request++;
        loading = false;
        status = "";
        if (source != 0) {
            AL10.alSourceStop(source);
            AL10.alSourcei(source, AL10.AL_BUFFER, 0);
            AL10.alDeleteSources(source);
            source = 0;
        }
        if (buffer != 0) {
            AL10.alDeleteBuffers(buffer);
            buffer = 0;
        }
    }

    private static Pcm mp3(Path path) throws Exception {
        short[] all = new short[1 << 20];
        int length = 0;
        int channels = 0;
        int rate = 0;
        try (InputStream in = Files.newInputStream(path)) {
            Bitstream stream = new Bitstream(in);
            Decoder decoder = new Decoder();
            Header header;
            while (length < MAX_SAMPLES && (header = stream.readFrame()) != null) {
                SampleBuffer out = (SampleBuffer) decoder.decodeFrame(header, stream);
                channels = out.getChannelCount();
                rate = out.getSampleFrequency();
                int n = out.getBufferLength();
                if (length + n > all.length) {
                    all = Arrays.copyOf(all, all.length * 2);
                }
                System.arraycopy(out.getBuffer(), 0, all, length, n);
                length += n;
                stream.closeFrame();
            }
        }
        return new Pcm(all, length, channels, rate);
    }

    private static Pcm ogg(Path path) throws Exception {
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
                int length = Math.min(out.remaining(), MAX_SAMPLES);
                short[] data = new short[length];
                out.get(data);
                return new Pcm(data, length, channels.get(0), rate.get(0));
            } finally {
                LibCStdlib.free(out);
            }
        } finally {
            MemoryUtil.memFree(in);
        }
    }

    private LocalAudio() {
    }
}
''')

M=J+'MusicPlayer.java'
sub(M,'    private static List<Song> queue','''    /** lagu dari folder musik_hp, lalu lagu bawaan */
    public static List<Song> all() {
        List<Song> list = new ArrayList<>();
        for (String name : LocalAudio.files()) {
            list.add(new Song("file:" + name, name.substring(0, name.lastIndexOf('.')), "File saya", 0, 0xFF1DB954));
        }
        list.addAll(SONGS);
        return list;
    }

    private static List<Song> queue''')
sub(M,'            if (playing == null || client.isPaused()) {','''            if (LocalAudio.active()) {
                client.getMusicManager().stopPlaying();
                if (LocalAudio.tick(client.isPaused())) {
                    skip(1);
                }
                return;
            }
            if (playing == null || client.isPaused()) {''')
sub(M,'return playing != null;','return playing != null || LocalAudio.active();')
sub(M,'return playing == null ? 0.0F :','return LocalAudio.active() ? LocalAudio.progress() : playing == null ? 0.0F :')
sub(M,'        if (playing == null) {\n            start();','        if (!isPlaying()) {\n            start();')
sub(M,'        ticks = 0;\n        playing = new Track(','''        ticks = 0;
        if (current().id().startsWith("file:")) {
            LocalAudio.play(current().id().substring(5));
            return;
        }
        playing = new Track(''')
sub(M,'    public static void stop() {\n','    public static void stop() {\n        LocalAudio.stop();\n')

P=J+'PhoneScreen.java'
sub(P,'    private int page = 0;\n','    private int page = 0;\n    private List<MusicPlayer.Song> songs;\n')
sub(P,'for (MusicPlayer.Song song : MusicPlayer.SONGS) {','if (songs == null) {\n            songs = MusicPlayer.all();\n        }\n        for (MusicPlayer.Song song : songs) {')
sub(P,'        app = target;\n','        app = target;\n        songs = null;\n')
sub(P,'g.drawString(font, song.title(),','g.drawString(font, font.plainSubstrByWidth(song.title(), 100),')
sub(P,'g.drawString(font, String.format("%d:%02d", song.seconds() / 60, song.seconds() % 60),','g.drawString(font, song.seconds() == 0 ? "" : String.format("%d:%02d", song.seconds() / 60, song.seconds() % 60),')
sub(P,'g.drawString(font, now.title(),','g.drawString(font, font.plainSubstrByWidth(now.title(), 108),')
sub(P,'g.drawString(font, now.artist(),','g.drawString(font, LocalAudio.status.isEmpty() ? now.artist() : LocalAudio.status,')

sub('build.gradle','dependencies {\n','dependencies {\n    include(implementation("javazoom:jlayer:1.0.1"))\n')
import re
g=read('gradle.properties'); write('gradle.properties',re.sub(r'mod_version=.*','mod_version=2.6.0',g))
print('Patch 13 OK')
PYEOF
# SELESAI-PENUH
