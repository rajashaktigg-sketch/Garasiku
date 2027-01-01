#!/usr/bin/env bash
# Mod musik TERPISAH (My Music). Dijalankan SESUDAH semua patch.
set -e
S=src/main/java/id/garasiku/client
M=mymusic/src/main/java/id/mymusic
mkdir -p $M mymusic/src/main/resources
for f in MusicPlayer LocalAudio OnlineSearch Playlist Lyrics LyricsHud NowPlaying CoverArt Settings; do
  test -f $S/$f.java || { echo "GAGAL: $f.java tidak ada (patch 19 sudah diupload?)"; exit 1; }
  sed -e 's/id\.garasiku\.client/id.mymusic/g' -e 's/PhoneScreen phone/MusicScreen phone/g' -e 's/garasiku-/mymusic-/g' \
      $S/$f.java > $M/$f.java
done
cp settings.gradle mymusic/settings.gradle
sed -i "s/rootProject.name = .*/rootProject.name = 'mymusic'/" mymusic/settings.gradle
sed -e 's/^mod_version=.*/mod_version=1.0.0/' -e 's/^maven_group=.*/maven_group=id.mymusic/' \
    -e 's/^archives_base_name=.*/archives_base_name=mymusic/' gradle.properties > mymusic/gradle.properties
cp build.gradle mymusic/build.gradle
cat > mymusic/src/main/resources/fabric.mod.json <<'EOF'
{
  "schemaVersion": 1,
  "id": "mymusic",
  "version": "${version}",
  "name": "My Music",
  "description": "In-game music player with search, playlists, floating lyrics and UI customization.",
  "license": "MIT",
  "environment": "client",
  "entrypoints": { "client": ["id.mymusic.MyMusic"] },
  "depends": { "minecraft": "1.21.11", "fabricloader": "*", "fabric-api": "*" }
}
EOF
cat > $M/MyMusic.java <<'EOF'
package id.mymusic;

import com.mojang.blaze3d.platform.InputConstants;
import net.fabricmc.api.ClientModInitializer;
import net.fabricmc.fabric.api.client.event.lifecycle.v1.ClientTickEvents;
import net.fabricmc.fabric.api.client.keybinding.v1.KeyBindingHelper;
import net.fabricmc.fabric.api.client.rendering.v1.hud.HudElementRegistry;
import net.fabricmc.fabric.api.client.screen.v1.ScreenEvents;
import net.fabricmc.fabric.api.client.screen.v1.Screens;
import net.minecraft.client.KeyMapping;
import net.minecraft.client.gui.components.Button;
import net.minecraft.client.gui.screens.PauseScreen;
import net.minecraft.network.chat.Component;
import net.minecraft.resources.Identifier;
import org.lwjgl.glfw.GLFW;

public class MyMusic implements ClientModInitializer {
    @Override
    public void onInitializeClient() {
        MusicPlayer.init();
        KeyMapping.Category category = KeyMapping.Category.register(Identifier.fromNamespaceAndPath("mymusic", "main"));
        KeyMapping open = KeyBindingHelper.registerKeyBinding(
                new KeyMapping("key.mymusic.open", InputConstants.Type.KEYSYM, GLFW.GLFW_KEY_M, category));
        ClientTickEvents.END_CLIENT_TICK.register(client -> {
            while (open.consumeClick()) {
                if (client.screen == null) {
                    client.setScreen(new MusicScreen());
                }
            }
        });
        // tombol di menu jeda
        ScreenEvents.AFTER_INIT.register((client, screen, width, height) -> {
            if (screen instanceof PauseScreen) {
                Screens.getButtons(screen).add(Button.builder(Component.literal("My Music"),
                        b -> client.setScreen(new MusicScreen())).bounds(6, 6, 70, 20).build());
            }
        });
        HudElementRegistry.addLast(Identifier.fromNamespaceAndPath("mymusic", "hud"), (graphics, delta) -> {
            LyricsHud.render(graphics, delta.getGameTimeDeltaPartialTick(false));
            NowPlaying.render(graphics);
        });
    }
}
EOF
mkdir -p mymusic/src/main/resources/assets/mymusic/lang
echo '{"key.mymusic.open":"Open My Music","key.category.mymusic.main":"My Music"}' > mymusic/src/main/resources/assets/mymusic/lang/en_us.json
cat > $M/MusicScreen.java <<'EOF'
package id.mymusic;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import net.minecraft.client.gui.GuiGraphics;
import net.minecraft.client.gui.components.AbstractSliderButton;
import net.minecraft.client.gui.components.Button;
import net.minecraft.client.gui.components.EditBox;
import net.minecraft.client.gui.screens.Screen;
import net.minecraft.network.chat.Component;

public class MusicScreen extends Screen {
    private static final String[] TABS = {"Beranda", "Playlist", "Lirik", "Tampilan"};
    private static int tab = 0;
    private static String query = "";
    private int page = 0;
    private List<MusicPlayer.Song> files;

    public MusicScreen() {
        super(Component.literal("My Music"));
    }

    void refresh() {
        page = 0;
        rebuildWidgets();
    }

    private int panel() {
        return Math.min(300, width - 12);
    }

    private int left() {
        return (width - panel()) / 2;
    }

    private int rows() {
        return Math.max(1, (height - 54 - 70) / 22);
    }

    private List<MusicPlayer.Song> list() {
        if (tab == 1) {
            return new ArrayList<>(Playlist.songs());
        }
        if (OnlineSearch.results != null && query.equals(OnlineSearch.query)) {
            return OnlineSearch.results;
        }
        if (files == null) {
            files = MusicPlayer.all();
        }
        List<MusicPlayer.Song> pool = new ArrayList<>(files);
        if (OnlineSearch.home != null) {
            pool.addAll(OnlineSearch.home);
        }
        String needle = query.trim().toLowerCase(Locale.ROOT);
        pool.removeIf(s -> !needle.isEmpty() && !s.title().toLowerCase(Locale.ROOT).contains(needle)
                && !s.artist().toLowerCase(Locale.ROOT).contains(needle));
        return pool;
    }

    private Button add(String label, int x, int y, int w, int h, Runnable action) {
        return addRenderableWidget(Button.builder(Component.literal(label), b -> action.run()).bounds(x, y, w, h).build());
    }

    @Override
    protected void init() {
        OnlineSearch.loadHome();
        int left = left();
        int w = panel();
        for (int i = 0; i < TABS.length; i++) {
            int target = i;
            add(TABS[i], left + i * (w / 4), 4, w / 4 - 2, 18, () -> {
                tab = target;
                page = 0;
                rebuildWidgets();
            }).active = tab != i;
        }
        if (tab == 0) {
            EditBox search = new EditBox(font, left, 28, w - 50, 16, Component.literal("Cari"));
            search.setHint(Component.literal("Judul atau penyanyi..."));
            search.setValue(query);
            search.setResponder(text -> {
                if (!text.equals(query)) {
                    query = text;
                    page = 0;
                    rebuildWidgets();
                }
            });
            addRenderableWidget(search);
            setInitialFocus(search);
            add("Cari", left + w - 46, 27, 46, 18, () -> {
                OnlineSearch.search(query);
                rebuildWidgets();
            });
        }
        if (tab < 2) {
            List<MusicPlayer.Song> found = list();
            int rows = rows();
            int pages = Math.max(1, (found.size() + rows - 1) / rows);
            page = Math.max(0, Math.min(page, pages - 1));
            for (int row = 0; row < rows && page * rows + row < found.size(); row++) {
                int number = page * rows + row;
                MusicPlayer.Song song = found.get(number);
                String label = font.plainSubstrByWidth(song.title() + " - " + song.artist(), w - 60);
                add(label, left, 50 + row * 22, w - 24, 20, () -> MusicPlayer.play(found, number));
                add(tab == 1 ? "-" : Playlist.contains(song) ? "*" : "+", left + w - 22, 50 + row * 22, 22, 20, () -> {
                    if (tab == 1) {
                        Playlist.remove(song);
                    } else {
                        Playlist.add(song);
                    }
                    rebuildWidgets();
                });
            }
            add("<", left, height - 68, 30, 16, () -> {
                page--;
                rebuildWidgets();
            });
            add(">", left + w - 30, height - 68, 30, 16, () -> {
                page++;
                rebuildWidgets();
            });
        }
        if (tab == 3) {
            String[] labels = {"Kartu lagu: " + Settings.CARD[Settings.card],
                    "Ukuran kartu: " + Settings.SIZE[Settings.cardSize],
                    "Posisi lirik: " + Lyrics.MODES[Lyrics.mode],
                    "Warna lirik: " + Settings.COLOR[Settings.lyricColor],
                    "Ukuran lirik: " + Settings.SIZE[Settings.lyricSize],
                    "Warna tema: " + Settings.COLOR[Settings.theme]};
            for (int i = 0; i < labels.length; i++) {
                int which = i;
                int columns = w / 2;
                add(labels[i], left + (i % 2) * columns, 32 + (i / 2) * 24, columns - 2, 20, () -> cycle(which));
            }
        }
        int y = height - 26;
        add("|<", left, y, 24, 20, () -> MusicPlayer.skip(-1));
        add("Play/Stop", left + 26, y, 60, 20, MusicPlayer::toggle);
        add(">|", left + 88, y, 24, 20, () -> MusicPlayer.skip(1));
        addRenderableWidget(new AbstractSliderButton(left + w - 90, y, 90, 20, Component.empty(), MusicPlayer.volume()) {
            {
                updateMessage();
            }

            @Override
            protected void updateMessage() {
                setMessage(Component.literal("Volume " + Math.round(value * 100) + "%"));
            }

            @Override
            protected void applyValue() {
                MusicPlayer.setVolume((float) value);
            }
        });
    }

    private void cycle(int which) {
        switch (which) {
            case 0 -> Settings.card = (Settings.card + 1) % Settings.CARD.length;
            case 1 -> Settings.cardSize = (Settings.cardSize + 1) % Settings.SIZE.length;
            case 2 -> Lyrics.nextMode();
            case 3 -> Settings.lyricColor = (Settings.lyricColor + 1) % Settings.COLOR.length;
            case 4 -> Settings.lyricSize = (Settings.lyricSize + 1) % Settings.SIZE.length;
            default -> Settings.theme = (Settings.theme + 1) % Settings.COLOR.length;
        }
        Settings.save();
        rebuildWidgets();
    }

    @Override
    public void render(GuiGraphics g, int mouseX, int mouseY, float delta) {
        int left = left();
        int w = panel();
        int accent = 0xFF000000 | Settings.RGB[Settings.theme];
        g.fill(left - 4, 0, left + w + 4, height, 0xE0101014);
        super.render(g, mouseX, mouseY, delta);
        if (tab < 2) {
            String info = !OnlineSearch.status.isEmpty() ? OnlineSearch.status
                    : list().isEmpty() ? (tab == 1 ? "Playlist kosong, tekan +" : "Memuat / tidak ada lagu") : "Halaman " + (page + 1);
            g.drawCenteredString(font, font.plainSubstrByWidth(info, w - 70), width / 2, height - 64, 0xFFB3B3B3);
        } else if (tab == 2) {
            List<String> lines = Lyrics.around(LocalAudio.position(), 3);
            if (lines.isEmpty()) {
                g.drawCenteredString(font, "Tidak ada lirik untuk lagu ini", width / 2, height / 2 - 20, 0xFFB3B3B3);
            }
            for (int i = 0; i < lines.size(); i++) {
                g.drawCenteredString(font, font.plainSubstrByWidth(lines.get(i), w - 8), width / 2, 40 + i * 16,
                        i == 3 ? accent : 0xFF808080);
            }
        }
        MusicPlayer.Song now = MusicPlayer.current();
        CoverArt.draw(g, now, left + 118, height - 30);
        int textWidth = Math.max(20, w - 244);
        g.drawString(font, font.plainSubstrByWidth(now.title(), textWidth), left + 150, height - 26, 0xFFFFFFFF, false);
        g.drawString(font, font.plainSubstrByWidth(LocalAudio.status.isEmpty() ? now.artist() : LocalAudio.status, textWidth),
                left + 150, height - 16, 0xFFB3B3B3, false);
        g.fill(left, height - 40, left + w, height - 38, 0xFF404040);
        g.fill(left, height - 40, left + Math.round(w * MusicPlayer.progress()), height - 38, accent);
    }

    @Override
    public boolean isPauseScreen() {
        return false;
    }
}
EOF
echo "mymusic siap"
# SELESAI-PENUH
