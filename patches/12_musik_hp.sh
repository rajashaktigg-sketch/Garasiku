#!/usr/bin/env bash
# Patch 12: UI HP baru + app Musik bergaya Spotify (lagu bawaan Minecraft, client saja) - 2.5.0
set -e
python3 - <<'PYEOF'
import re
J='src/main/java/id/garasiku/client/'
def read(p): return open(p,encoding='utf-8').read()
def write(p,s): open(p,'w',encoding='utf-8').write(s)
# anchor: file HP dari patch 9/10/11 harus ada
assert 'class PhoneScreen extends Screen' in read(J+'PhoneScreen.java'), 'PhoneScreen tidak ditemukan'
assert 'class MusicPlayer' in read(J+'MusicPlayer.java'), 'MusicPlayer tidak ditemukan'
assert 'public static void draw(GuiGraphics g, Minecraft client, int x, int y, int cell)' in read(J+'GpsMap.java'), 'GpsMap.draw tidak ditemukan'
assert 'new PhoneScreen()' in read(J+'GarasikuClient.java'), 'pembuka HP tidak ditemukan'

write(J+'MusicPlayer.java','''package id.garasiku.client;

import java.util.ArrayList;
import java.util.List;
import net.fabricmc.fabric.api.client.event.lifecycle.v1.ClientTickEvents;
import net.fabricmc.fabric.api.client.networking.v1.ClientPlayConnectionEvents;
import net.minecraft.client.Minecraft;
import net.minecraft.client.resources.sounds.AbstractTickableSoundInstance;
import net.minecraft.client.resources.sounds.SoundInstance;
import net.minecraft.resources.Identifier;
import net.minecraft.sounds.SoundEvent;
import net.minecraft.sounds.SoundSource;

/** Pemutar lagu HP (client saja), memakai lagu music disc bawaan Minecraft. */
public final class MusicPlayer {
    public record Song(String id, String title, String artist, int seconds, int color) { }

    public static final List<Song> SONGS = List.of(
            new Song("cat", "Cat", "C418", 185, 0xFF55CC55), new Song("blocks", "Blocks", "C418", 345, 0xFFDD6633),
            new Song("chirp", "Chirp", "C418", 185, 0xFFCC3333), new Song("far", "Far", "C418", 174, 0xFFAACC33),
            new Song("mall", "Mall", "C418", 197, 0xFF8855CC), new Song("mellohi", "Mellohi", "C418", 96, 0xFFCC55AA),
            new Song("stal", "Stal", "C418", 150, 0xFF888888), new Song("strad", "Strad", "C418", 188, 0xFFEEEEEE),
            new Song("ward", "Ward", "C418", 251, 0xFF228855), new Song("wait", "Wait", "C418", 238, 0xFF55AADD),
            new Song("13", "13", "C418", 178, 0xFFDDBB33), new Song("11", "11", "C418", 71, 0xFF444444),
            new Song("otherside", "Otherside", "Lena Raine", 195, 0xFF3377CC),
            new Song("pigstep", "Pigstep", "Lena Raine", 148, 0xFFCC7733),
            new Song("5", "5", "Samuel Aberg", 178, 0xFF226666),
            new Song("relic", "Relic", "Aaron Cherof", 218, 0xFF66CCBB));

    private static List<Song> queue = new ArrayList<>(SONGS);
    private static int index = 0;
    private static int ticks = 0;
    private static float volume = 1.0F;
    private static Track playing;

    private static final class Track extends AbstractTickableSoundInstance {
        Track(SoundEvent event) {
            super(event, SoundSource.RECORDS, SoundInstance.createUnseededRandom());
            this.relative = true;
            this.attenuation = SoundInstance.Attenuation.NONE;
            this.volume = MusicPlayer.volume;
        }

        @Override
        public void tick() {
            this.volume = MusicPlayer.volume;
        }
    }

    public static void init() {
        ClientTickEvents.END_CLIENT_TICK.register(client -> {
            if (playing == null || client.isPaused()) {
                return;
            }
            ticks++;
            // lagu habis: lanjut ke antrean berikutnya
            if (ticks > 60 && !client.getSoundManager().isActive(playing)) {
                skip(1);
            }
        });
        ClientPlayConnectionEvents.DISCONNECT.register((handler, client) -> stop());
    }

    public static Song current() {
        return queue.get(index);
    }

    public static boolean isPlaying() {
        return playing != null;
    }

    public static float progress() {
        return playing == null ? 0.0F : Math.min(1.0F, ticks / (current().seconds() * 20.0F));
    }

    public static float volume() {
        return volume;
    }

    public static void setVolume(float value) {
        volume = Math.max(0.05F, Math.min(1.0F, value));
    }

    /** hasil pencarian menjadi antrean */
    public static void play(List<Song> list, int start) {
        queue = new ArrayList<>(list);
        index = start;
        start();
    }

    public static void toggle() {
        if (playing == null) {
            start();
        } else {
            stop();
        }
    }

    public static void skip(int step) {
        index = Math.floorMod(index + step, queue.size());
        start();
    }

    private static void start() {
        stop();
        ticks = 0;
        playing = new Track(SoundEvent.createVariableRangeEvent(
                Identifier.withDefaultNamespace("music_disc." + current().id())));
        Minecraft.getInstance().getSoundManager().play(playing);
    }

    public static void stop() {
        if (playing != null) {
            Minecraft.getInstance().getSoundManager().stop(playing);
            playing = null;
        }
        ticks = 0;
    }

    private MusicPlayer() {
    }
}
''')

write(J+'PhoneScreen.java','''package id.garasiku.client;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import net.minecraft.client.gui.GuiGraphics;
import net.minecraft.client.gui.components.AbstractSliderButton;
import net.minecraft.client.gui.components.Button;
import net.minecraft.client.gui.components.EditBox;
import net.minecraft.client.gui.screens.Screen;
import net.minecraft.network.chat.Component;

public class PhoneScreen extends Screen {
    private static final int HOME = 0;
    private static final int TIME = 1;
    private static final int MAP = 2;
    private static final int CHAT = 3;
    private static final int CALC = 4;
    private static final int MUSIC = 5;
    private static final String[] NAMES = {"Time", "Map", "Chat", "Calc", "Music"};
    private static final int[] COLORS = {0xFF5C7CCB, 0xFF3FA7A0, 0xFF6DB36B, 0xFFC9A23C, 0xFF1DB954};
    private static final int ROWS = 4;

    private int app = HOME;
    private String query = "";
    private int page = 0;
    private String display = "0";
    private double stored = 0;
    private char operator = ' ';
    private boolean fresh = true;

    public PhoneScreen() {
        super(Component.literal("Phone"));
    }

    private int left() {
        return width / 2 - 70;
    }

    private int top() {
        return Math.max(4, height / 2 - 110);
    }

    @Override
    protected void init() {
        int left = left();
        int top = top();
        if (app == HOME) {
            for (int i = 0; i < NAMES.length; i++) {
                int target = i + 1;
                add("", left + 13 + (i % 3) * 41, top + 26 + (i / 3) * 50, 32, 32, () -> open(target));
            }
        } else {
            add("Home", left + 44, top + 200, 52, 18, () -> open(HOME));
        }
        if (app == MAP) {
            add("Mark here", left + 6, top + 164, 62, 20, () -> {
                if (minecraft.player != null) {
                    GpsMap.target = minecraft.player.blockPosition();
                }
            });
            add("Clear", left + 72, top + 164, 62, 20, () -> GpsMap.target = null);
        } else if (app == CHAT) {
            String[] messages = {"On my way!", "Wait for me", "Pick me up", "Send location"};
            for (int i = 0; i < messages.length; i++) {
                String text = messages[i];
                add(text, left + 10, top + 40 + i * 24, 120, 20, () -> send(text));
            }
        } else if (app == CALC) {
            String keys = "789/456x123-C0=+";
            for (int i = 0; i < keys.length(); i++) {
                char key = keys.charAt(i);
                add(String.valueOf(key), left + 10 + (i % 4) * 30, top + 60 + (i / 4) * 24, 28, 20, () -> press(key));
            }
        } else if (app == MUSIC) {
            initMusic(left, top);
        }
    }

    private List<MusicPlayer.Song> results() {
        String needle = query.trim().toLowerCase(Locale.ROOT);
        List<MusicPlayer.Song> found = new ArrayList<>();
        for (MusicPlayer.Song song : MusicPlayer.SONGS) {
            if (needle.isEmpty() || song.title().toLowerCase(Locale.ROOT).contains(needle)
                    || song.artist().toLowerCase(Locale.ROOT).contains(needle)) {
                found.add(song);
            }
        }
        return found;
    }

    private void initMusic(int left, int top) {
        EditBox search = new EditBox(font, left + 6, top + 16, 128, 16, Component.literal("Search"));
        search.setHint(Component.literal("Search songs..."));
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

        List<MusicPlayer.Song> found = results();
        int pages = Math.max(1, (found.size() + ROWS - 1) / ROWS);
        page = Math.max(0, Math.min(page, pages - 1));
        for (int row = 0; row < ROWS && page * ROWS + row < found.size(); row++) {
            int number = page * ROWS + row;
            add("", left + 6, top + 36 + row * 21, 128, 20, () -> MusicPlayer.play(found, number));
        }
        add("<", left + 6, top + 121, 30, 16, () -> {
            page--;
            rebuildWidgets();
        });
        add(">", left + 104, top + 121, 30, 16, () -> {
            page++;
            rebuildWidgets();
        });
        add("|<", left + 22, top + 160, 28, 18, () -> MusicPlayer.skip(-1));
        add("Play/Stop", left + 53, top + 160, 54, 18, MusicPlayer::toggle);
        add(">|", left + 110, top + 160, 28, 18, () -> MusicPlayer.skip(1));
        addRenderableWidget(new AbstractSliderButton(left + 6, top + 180, 128, 16,
                Component.empty(), MusicPlayer.volume()) {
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

    private void open(int target) {
        app = target;
        rebuildWidgets();
    }

    private void add(String label, int x, int y, int w, int h, Runnable action) {
        addRenderableWidget(Button.builder(Component.literal(label), b -> action.run()).bounds(x, y, w, h).build());
    }

    private void send(String text) {
        if (minecraft.player == null) {
            return;
        }
        String message = text.equals("Send location")
                ? "My position: " + minecraft.player.getBlockX() + " " + minecraft.player.getBlockY() + " "
                        + minecraft.player.getBlockZ()
                : text;
        minecraft.player.connection.sendChat(message);
        onClose();
    }

    private void press(char key) {
        if (key >= '0' && key <= '9') {
            if (fresh || display.equals("0")) {
                display = String.valueOf(key);
            } else if (display.length() < 12) {
                display += key;
            }
            fresh = false;
        } else if (key == 'C') {
            display = "0";
            stored = 0;
            operator = ' ';
            fresh = true;
        } else {
            double value = Double.parseDouble(display);
            double result = switch (operator) {
                case '+' -> stored + value;
                case '-' -> stored - value;
                case 'x' -> stored * value;
                case '/' -> value == 0 ? 0 : stored / value;
                default -> value;
            };
            stored = result;
            operator = key == '=' ? ' ' : key;
            display = result == Math.rint(result) ? String.valueOf((long) result) : String.valueOf(result);
            fresh = true;
        }
    }

    private String clock() {
        long time = minecraft.level == null ? 0 : minecraft.level.getDayTime();
        return String.format("%02d:%02d", (time / 1000 + 6) % 24, (time % 1000) * 60 / 1000);
    }

    @Override
    public void render(GuiGraphics g, int mouseX, int mouseY, float delta) {
        int left = left();
        int top = top();
        // bingkai HP dan bilah status
        g.fill(left - 6, top - 4, left + 146, top + 224, 0xFF0C0C0E);
        g.fill(left - 4, top - 2, left + 144, top + 222, 0xFF3A3A40);
        g.fill(left, top, left + 140, top + 220, app == MUSIC ? 0xFF121212 : 0xFF55565C);
        g.fill(left, top, left + 140, top + 12, 0xFF222226);
        g.drawCenteredString(font, clock(), width / 2, top + 2, 0xFFFFFFFF);
        for (int i = 0; i < 4; i++) {
            g.fill(left + 100 + i * 4, top + 9 - i * 2, left + 103 + i * 4, top + 10, 0xFFFFFFFF);
        }
        g.fill(left + 120, top + 3, left + 134, top + 10, 0xFFFFFFFF);
        g.fill(left + 121, top + 4, left + 131, top + 9, 0xFF55DD55);

        super.render(g, mouseX, mouseY, delta);

        if (app == HOME) {
            for (int i = 0; i < NAMES.length; i++) {
                int x = left + 13 + (i % 3) * 41;
                int y = top + 26 + (i / 3) * 50;
                g.fill(x, y, x + 32, y + 32, COLORS[i]);
                g.fill(x, y, x + 32, y + 2, 0x60FFFFFF);
                icon(g, i, x, y);
                g.drawCenteredString(font, NAMES[i], x + 16, y + 35, 0xFFFFFFFF);
            }
        } else if (app == TIME && minecraft.level != null) {
            g.drawCenteredString(font, clock(), width / 2, top + 60, 0xFFFFFFFF);
            g.drawCenteredString(font, "Day " + (minecraft.level.getDayTime() / 24000 + 1), width / 2, top + 76, 0xFFE0E0E0);
            if (minecraft.player != null) {
                g.drawCenteredString(font, "X " + minecraft.player.getBlockX() + "  Z " + minecraft.player.getBlockZ(),
                        width / 2, top + 100, 0xFFE0E0E0);
            }
        } else if (app == MAP) {
            GpsMap.draw(g, minecraft, width / 2 - 64, top + 22, 4);
        } else if (app == CALC) {
            g.fill(left + 10, top + 30, left + 128, top + 50, 0xFF000000);
            g.drawString(font, display, left + 14, top + 36, 0xFF80FF80, false);
        } else if (app == MUSIC) {
            renderMusic(g, left, top);
        }
    }

    private void renderMusic(GuiGraphics g, int left, int top) {
        List<MusicPlayer.Song> found = results();
        for (int row = 0; row < ROWS && page * ROWS + row < found.size(); row++) {
            MusicPlayer.Song song = found.get(page * ROWS + row);
            int y = top + 36 + row * 21;
            g.fill(left + 8, y + 2, left + 24, y + 18, song.color());
            g.fill(left + 14, y + 8, left + 18, y + 12, 0xFF121212);
            g.drawString(font, song.title(), left + 28, y + 2, 0xFFFFFFFF, false);
            g.drawString(font, song.artist(), left + 28, y + 11, 0xFFB3B3B3, false);
            g.drawString(font, String.format("%d:%02d", song.seconds() / 60, song.seconds() % 60),
                    left + 108, y + 11, 0xFFB3B3B3, false);
        }
        if (found.isEmpty()) {
            g.drawCenteredString(font, "No songs found", width / 2, top + 60, 0xFFB3B3B3);
        }
        g.drawCenteredString(font, (page + 1) + " / " + Math.max(1, (found.size() + ROWS - 1) / ROWS),
                width / 2, top + 125, 0xFFB3B3B3);

        MusicPlayer.Song now = MusicPlayer.current();
        g.fill(left + 6, top + 140, left + 20, top + 154, now.color());
        g.drawString(font, now.title(), left + 25, top + 140, MusicPlayer.isPlaying() ? 0xFF1DB954 : 0xFFFFFFFF, false);
        g.drawString(font, now.artist(), left + 25, top + 149, 0xFFB3B3B3, false);
        g.fill(left + 6, top + 156, left + 134, top + 158, 0xFF404040);
        g.fill(left + 6, top + 156, left + 6 + Math.round(128 * MusicPlayer.progress()), top + 158, 0xFF1DB954);
    }

    private void icon(GuiGraphics g, int i, int x, int y) {
        int white = 0xFFFFFFFF;
        switch (i) {
            case 0 -> {
                g.fill(x + 8, y + 8, x + 24, y + 24, white);
                g.fill(x + 15, y + 11, x + 17, y + 17, 0xFF222226);
                g.fill(x + 15, y + 15, x + 21, y + 17, 0xFF222226);
            }
            case 1 -> {
                g.fill(x + 11, y + 6, x + 21, y + 18, white);
                g.fill(x + 14, y + 18, x + 18, y + 26, white);
                g.fill(x + 14, y + 9, x + 18, y + 13, 0xFFCC3333);
            }
            case 2 -> {
                g.fill(x + 6, y + 8, x + 22, y + 19, white);
                g.fill(x + 13, y + 15, x + 27, y + 25, 0xFFD8F0D8);
            }
            case 3 -> {
                for (int row = 0; row < 3; row++) {
                    for (int col = 0; col < 3; col++) {
                        g.fill(x + 7 + col * 7, y + 7 + row * 7, x + 12 + col * 7, y + 12 + row * 7, white);
                    }
                }
            }
            default -> {
                for (int bar = 0; bar < 3; bar++) {
                    g.fill(x + 7, y + 9 + bar * 6, x + 25 - bar * 3, y + 12 + bar * 6, 0xFF0C0C0E);
                }
            }
        }
    }

    @Override
    public boolean isPauseScreen() {
        return false;
    }
}
''')
p=J+'GarasikuClient.java'; s=read(p)
assert s.count('VehicleKeys.init();')==1, 'anchor VehicleKeys.init'
write(p,s.replace('VehicleKeys.init();','VehicleKeys.init();\n        MusicPlayer.init();'))
s=read('gradle.properties'); assert len(re.findall(r'(?m)^mod_version=',s))==1, 'mod_version'
write('gradle.properties',re.sub(r'(?m)^mod_version=.*','mod_version=2.5.0',s))
print('patch 12 selesai')
PYEOF
# SELESAI-PENUH
