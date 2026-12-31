#!/usr/bin/env bash
# Membuat mod percobaan musik online (TERPISAH dari My Vehicles)
set -e
repo=https://maven.lavalink.dev/snapshots/dev/arbjerg

# cari snapshot LavaPlayer terbaru yang sudah memuat native Android (commit a6adfcc atau sesudahnya)
LP=""
for sha in $(gh api "repos/lavalink-devs/lavaplayer/commits?per_page=40" --jq '.[].sha'); do
  if curl -sfL -o /dev/null "$repo/lavaplayer/$sha-SNAPSHOT/maven-metadata.xml" \
     && curl -sfL -o /dev/null "$repo/lavaplayer-natives/$sha-SNAPSHOT/maven-metadata.xml"; then
    LP="$sha-SNAPSHOT"; break
  fi
  case $sha in a6adfcc*) break;; esac
done
[ -n "$LP" ] || { echo "GAGAL: belum ada snapshot LavaPlayer dengan native Android"; exit 1; }
# youtube-source: pakai commit terbaru (perbaikan YouTube sering belum dirilis)
YT=""
for sha in $(gh api "repos/lavalink-devs/youtube-source/commits?per_page=15" --jq '.[].sha'); do
  if curl -sfL -o /dev/null "https://maven.lavalink.dev/snapshots/dev/lavalink/youtube/v2/$sha-SNAPSHOT/maven-metadata.xml"; then
    YT="$sha-SNAPSHOT"; break
  fi
done
[ -n "$YT" ] || YT=$(gh api repos/lavalink-devs/youtube-source/releases/latest --jq .tag_name)
echo "LavaPlayer $LP / youtube-source $YT"

mkdir -p musictest/src/main/java/id/musictest musictest/src/main/resources
cp settings.gradle musictest/settings.gradle
sed -i "s/rootProject.name = .*/rootProject.name = 'musictest'/" musictest/settings.gradle
grep -v -e '^mod_version=' -e '^maven_group=' -e '^archives_base_name=' gradle.properties > musictest/gradle.properties
printf '\nlava_version=%s\nyoutube_version=%s\n' "$LP" "$YT" >> musictest/gradle.properties

cat > musictest/build.gradle <<'EOF'
plugins {
    id 'net.fabricmc.fabric-loom-remap' version "${loom_version}"
}
version = '0.1.0'
group = 'id.musictest'

repositories {
    mavenCentral()
    maven { url = 'https://maven.lavalink.dev/releases' }
    maven { url = 'https://maven.lavalink.dev/snapshots' }
    maven { url = 'https://jitpack.io' }
}

configurations {
    bundle {
        exclude group: 'org.slf4j'
    }
    implementation.extendsFrom(bundle)
}

dependencies {
    minecraft "com.mojang:minecraft:${project.minecraft_version}"
    mappings loom.officialMojangMappings()
    modImplementation "net.fabricmc:fabric-loader:${project.loader_version}"
    modImplementation "net.fabricmc.fabric-api:fabric-api:${project.fabric_api_version}"
    bundle "dev.arbjerg:lavaplayer:${project.lava_version}"
    bundle "dev.lavalink.youtube:v2:${project.youtube_version}"
}

// semua library (termasuk turunannya) ditanam di dalam jar
afterEvaluate {
    configurations.bundle.resolvedConfiguration.resolvedArtifacts.each {
        def id = it.moduleVersion.id
        def classifier = it.classifier ? ":${it.classifier}" : ''
        dependencies.add('include', "${id.group}:${id.name}:${id.version}${classifier}")
    }
}

tasks.withType(JavaCompile).configureEach {
    options.release = 21
    options.encoding = 'UTF-8'
}
EOF

cat > musictest/src/main/resources/fabric.mod.json <<'EOF'
{
  "schemaVersion": 1,
  "id": "musictest",
  "version": "0.1.0",
  "name": "Music Test",
  "environment": "client",
  "entrypoints": { "client": ["id.musictest.MusicTest"] },
  "depends": { "minecraft": "1.21.11", "fabric-api": "*" }
}
EOF

cat > musictest/src/main/java/id/musictest/MusicTest.java <<'EOF'
package id.musictest;

import com.mojang.brigadier.arguments.StringArgumentType;
import com.sedmelluq.discord.lavaplayer.format.StandardAudioDataFormats;
import com.sedmelluq.discord.lavaplayer.player.AudioLoadResultHandler;
import com.sedmelluq.discord.lavaplayer.player.AudioPlayer;
import com.sedmelluq.discord.lavaplayer.player.AudioPlayerManager;
import com.sedmelluq.discord.lavaplayer.player.DefaultAudioPlayerManager;
import com.sedmelluq.discord.lavaplayer.player.event.AudioEventAdapter;
import com.sedmelluq.discord.lavaplayer.tools.FriendlyException;
import com.sedmelluq.discord.lavaplayer.track.AudioPlaylist;
import com.sedmelluq.discord.lavaplayer.track.AudioTrack;
import com.sedmelluq.discord.lavaplayer.track.playback.AudioFrame;
import dev.lavalink.youtube.YoutubeAudioSourceManager;
import dev.lavalink.youtube.clients.skeleton.Client;
import java.nio.ByteBuffer;
import java.util.ArrayDeque;
import net.fabricmc.api.ClientModInitializer;
import net.fabricmc.fabric.api.client.command.v2.ClientCommandManager;
import net.fabricmc.fabric.api.client.command.v2.ClientCommandRegistrationCallback;
import net.fabricmc.fabric.api.client.event.lifecycle.v1.ClientTickEvents;
import net.minecraft.client.Minecraft;
import net.minecraft.network.chat.Component;
import org.lwjgl.BufferUtils;
import org.lwjgl.openal.AL10;

public class MusicTest implements ClientModInitializer {
    private static AudioPlayerManager manager;
    private static AudioPlayer player;
    private static int source;
    private static final ArrayDeque<Integer> FREE = new ArrayDeque<>();
    private static boolean heard;

    @Override
    public void onInitializeClient() {
        ClientCommandRegistrationCallback.EVENT.register((dispatcher, access) -> {
            dispatcher.register(ClientCommandManager.literal("mtest")
                    .then(ClientCommandManager.argument("judul", StringArgumentType.greedyString())
                            .executes(context -> {
                                search(StringArgumentType.getString(context, "judul"));
                                return 1;
                            })));
            dispatcher.register(ClientCommandManager.literal("mstop").executes(context -> {
                if (player != null) {
                    player.stopTrack();
                }
                return 1;
            }));
        });
        ClientTickEvents.END_CLIENT_TICK.register(client -> pump());
    }

    private static void say(String text) {
        System.out.println("[musictest] " + text);
        Minecraft client = Minecraft.getInstance();
        client.execute(() -> {
            if (client.player != null) {
                client.player.displayClientMessage(Component.literal("[musik] " + text), false);
            }
        });
    }

    private static void fail(String step, Throwable error) {
        error.printStackTrace();
        Throwable cause = error;
        while (cause.getCause() != null) {
            cause = cause.getCause();
        }
        say("GAGAL di " + step + ": " + cause.getClass().getSimpleName());
        // ringkas: hanya baris alasan, tanpa stacktrace
        int shown = 0;
        for (String line : String.valueOf(cause.getMessage()).split("\n")) {
            String text = line.trim();
            if (!text.isEmpty() && !text.startsWith("at ") && shown++ < 8) {
                say(text.length() > 120 ? text.substring(0, 120) : text);
            }
        }
    }

    private static final ArrayDeque<AudioTrack> NEXT = new ArrayDeque<>();

    private static void next() {
        AudioTrack track = NEXT.poll();
        if (track != null) {
            say("coba hasil berikutnya...");
            start(track);
        } else {
            say("selesai: tidak ada lagi yang dicoba");
        }
    }

    private static boolean setup() {
        if (manager != null) {
            return true;
        }
        say("sistem: " + System.getProperty("os.name") + " " + System.getProperty("os.arch"));
        try {
            Class<?> loader = Class.forName("com.sedmelluq.discord.lavaplayer.natives.ConnectorNativeLibLoader");
            java.lang.reflect.Method load = loader.getDeclaredMethod("loadConnectorLibrary");
            load.setAccessible(true);
            load.invoke(null);
            say("1/4 library native OK");
        } catch (Throwable error) {
            fail("library native", error);
            return false;
        }
        try {
            AudioPlayerManager created = new DefaultAudioPlayerManager();
            created.getConfiguration().setOutputFormat(StandardAudioDataFormats.COMMON_PCM_S16_LE);
            java.util.List<Client> clients = new java.util.ArrayList<>();
            for (String name : new String[] {"Music", "AndroidVr", "Ios", "Web", "WebEmbedded"}) {
                try {
                    clients.add((Client) Class.forName("dev.lavalink.youtube.clients." + name)
                            .getDeclaredConstructor().newInstance());
                } catch (Throwable missing) {
                    say("client " + name + " tidak tersedia");
                }
            }
            created.registerSourceManager(new YoutubeAudioSourceManager(true, clients.toArray(new Client[0])));
            player = created.createPlayer();
            player.addListener(new AudioEventAdapter() {
                @Override
                public void onTrackException(AudioPlayer p, AudioTrack track, FriendlyException error) {
                    fail("memutar", error);
                    Minecraft.getInstance().execute(() -> next());
                }
            });
            manager = created;
            return true;
        } catch (Throwable error) {
            fail("persiapan", error);
            return false;
        }
    }

    private static void search(String query) {
        if (!setup()) {
            return;
        }
        say("mencari: " + query);
        manager.loadItem("ytsearch:" + query, new AudioLoadResultHandler() {
            @Override
            public void trackLoaded(AudioTrack track) {
                start(track);
            }

            @Override
            public void playlistLoaded(AudioPlaylist playlist) {
                say("2/4 pencarian OK, " + playlist.getTracks().size() + " hasil");
                NEXT.clear();
                playlist.getTracks().stream().limit(3).forEach(NEXT::add);
                AudioTrack first = NEXT.poll();
                if (first != null) {
                    start(first);
                }
            }

            @Override
            public void noMatches() {
                say("tidak ada hasil");
            }

            @Override
            public void loadFailed(FriendlyException error) {
                fail("pencarian", error);
            }
        });
    }

    private static void start(AudioTrack track) {
        say("memutar: " + track.getInfo().title + " - " + track.getInfo().author);
        heard = false;
        player.playTrack(track);
    }

    private static void pump() {
        if (player == null) {
            return;
        }
        if (source == 0) {
            source = AL10.alGenSources();
            AL10.alSourcei(source, AL10.AL_SOURCE_RELATIVE, AL10.AL_TRUE);
            for (int i = 0; i < 50; i++) {
                FREE.add(AL10.alGenBuffers());
            }
        }
        for (int done = AL10.alGetSourcei(source, AL10.AL_BUFFERS_PROCESSED); done > 0; done--) {
            FREE.add(AL10.alSourceUnqueueBuffers(source));
        }
        while (!FREE.isEmpty()) {
            AudioFrame frame = player.provide();
            if (frame == null) {
                break;
            }
            byte[] data = frame.getData();
            ByteBuffer pcm = BufferUtils.createByteBuffer(data.length);
            pcm.put(data).flip();
            int buffer = FREE.poll();
            AL10.alBufferData(buffer, AL10.AL_FORMAT_STEREO16, pcm, 48000);
            AL10.alSourceQueueBuffers(source, buffer);
            if (!heard) {
                heard = true;
                say("3/4 suara berhasil diolah. 4/4: kedengaran tidak?");
            }
        }
        if (AL10.alGetSourcei(source, AL10.AL_SOURCE_STATE) != AL10.AL_PLAYING
                && AL10.alGetSourcei(source, AL10.AL_BUFFERS_QUEUED) > 0) {
            AL10.alSourcePlay(source);
        }
    }
}
EOF
# SELESAI-PENUH
