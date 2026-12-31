#!/usr/bin/env bash
# Patch 14: tombol "Cari online" di app Musik (katalog Audius) - 2.7.0 (butuh patch 13)
set -e
python3 - <<'PYEOF'
import re
J='src/main/java/id/garasiku/client/'
def read(p): return open(p,encoding='utf-8').read()
def write(p,s): open(p,'w',encoding='utf-8').write(s)
def sub(p,old,new):
    s=read(p)
    assert old in s, 'anchor tidak ketemu di %s: %s' % (p,old)
    write(p,s.replace(old,new,1))

write(J+'OnlineSearch.java','''package id.garasiku.client;

import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import java.io.IOException;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.net.HttpURLConnection;
import java.net.URI;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.util.ArrayList;
import java.util.List;
import net.minecraft.client.Minecraft;

/** Cari dan unduh lagu dari Audius (client saja). */
final class OnlineSearch {
    private static final String API = "https://api.audius.co/v1/tracks/";

    static List<MusicPlayer.Song> results = null;
    static String query = "";
    static String status = "";
    private static int request = 0;

    private static HttpURLConnection connect(String url) throws IOException {
        HttpURLConnection c = (HttpURLConnection) URI.create(url).toURL().openConnection();
        c.setConnectTimeout(10000);
        c.setReadTimeout(30000);
        c.setRequestProperty("User-Agent", "MyVehicles");
        // kunci API opsional: taruh di musik_hp/audius_key.txt
        Path key = LocalAudio.folder().resolve("audius_key.txt");
        if (Files.exists(key)) {
            c.setRequestProperty("x-api-key", Files.readString(key).trim());
        }
        if (c.getResponseCode() != 200) {
            throw new IOException("HTTP " + c.getResponseCode());
        }
        return c;
    }

    static void search(String text) {
        if (text.isBlank()) {
            return;
        }
        int mine = ++request;
        results = null;
        query = text;
        status = "Mencari...";
        Thread thread = new Thread(() -> {
            List<MusicPlayer.Song> found = new ArrayList<>();
            String error = "";
            try {
                String url = API + "search?app_name=MyVehicles&query="
                        + URLEncoder.encode(text.trim(), StandardCharsets.UTF_8);
                try (InputStreamReader in = new InputStreamReader(connect(url).getInputStream(), StandardCharsets.UTF_8)) {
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
                }
            } catch (Exception e) {
                error = "Gagal: " + e.getMessage();
            }
            String message = error;
            Minecraft client = Minecraft.getInstance();
            client.execute(() -> {
                if (mine != request) {
                    return;
                }
                results = message.isEmpty() ? found : null;
                status = message;
                if (client.screen instanceof PhoneScreen phone) {
                    phone.refresh();
                }
            });
        }, "garasiku-cari");
        thread.setDaemon(true);
        thread.start();
    }

    static Path download(String id) throws IOException {
        Path file = Files.createTempFile("garasiku", ".mp3");
        try (InputStream in = connect(API + id + "/stream?app_name=MyVehicles").getInputStream()) {
            Files.copy(in, file, StandardCopyOption.REPLACE_EXISTING);
        } catch (IOException e) {
            Files.deleteIfExists(file);
            throw e;
        }
        return file;
    }

    private OnlineSearch() {
    }
}
''')

L=J+'LocalAudio.java'
sub(L,'        Path path = folder().resolve(name);\n','')
sub(L,'                Pcm pcm = name.toLowerCase(Locale.ROOT).endsWith(".mp3") ? mp3(path) : ogg(path);\n','''                Pcm pcm;
                if (name.startsWith("net:")) {
                    Path temp = OnlineSearch.download(name.substring(4));
                    try {
                        pcm = mp3(temp);
                    } finally {
                        Files.deleteIfExists(temp);
                    }
                } else {
                    Path path = folder().resolve(name.substring(5));
                    pcm = name.toLowerCase(Locale.ROOT).endsWith(".mp3") ? mp3(path) : ogg(path);
                }
''')

M=J+'MusicPlayer.java'
sub(M,'if (current().id().startsWith("file:")) {','if (current().id().startsWith("file:") || current().id().startsWith("net:")) {')
sub(M,'LocalAudio.play(current().id().substring(5));','LocalAudio.play(current().id());')

P=J+'PhoneScreen.java'
sub(P,'    private List<MusicPlayer.Song> results() {\n','''    void refresh() {
        if (app == MUSIC) {
            page = 0;
            rebuildWidgets();
        }
    }

    private List<MusicPlayer.Song> results() {
        if (OnlineSearch.results != null && query.equals(OnlineSearch.query)) {
            return OnlineSearch.results;
        }
''')
sub(P,'        add("<", left + 6, top + 121, 30, 16,','        add("Cari online", left + 38, top + 121, 64, 16, () -> OnlineSearch.search(query));\n        add("<", left + 6, top + 121, 30, 16,')
s=read(P)
s,n=re.subn(r'        g\.drawCenteredString\(font, \(page \+ 1\) \+ " / ".*?;\n',
    '        if (!OnlineSearch.status.isEmpty()) {\n            g.drawCenteredString(font, font.plainSubstrByWidth(OnlineSearch.status, 128), width / 2, top + 110, 0xFFFFDD55);\n        }\n',s,flags=re.S)
assert n==1, 'anchor nomor halaman tidak ketemu'
write(P,s)
g=read('gradle.properties'); write('gradle.properties',re.sub(r'mod_version=.*','mod_version=2.7.0',g))
print('Patch 14 OK')
PYEOF
# SELESAI-PENUH
