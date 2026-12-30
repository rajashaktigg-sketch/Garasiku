#!/usr/bin/env bash
# Sambungan update 1.2.0
set -euo pipefail
J=src/main/java/id/garasiku
cat > "$J/registry/ModItems.java" << 'EOF'
package id.garasiku.registry;

import id.garasiku.Garasiku;
import id.garasiku.item.GasStationItem;
import id.garasiku.item.VehicleSpawnItem;
import java.util.function.Function;
import net.minecraft.core.Registry;
import net.minecraft.core.registries.BuiltInRegistries;
import net.minecraft.core.registries.Registries;
import net.minecraft.resources.ResourceKey;
import net.minecraft.world.item.BlockItem;
import net.minecraft.world.item.Item;
import net.minecraft.world.level.block.Block;

public final class ModItems {
    public static final Item PICKUP_TRUCK = register("pickup_truck",
            p -> new VehicleSpawnItem(p, false), new Item.Properties().stacksTo(1));
    public static final Item TRUCK_BODY = register("truck_body",
            p -> new VehicleSpawnItem(p, true), new Item.Properties().stacksTo(16));
    public static final Item WHEEL = block("wheel", ModBlocks.WHEEL, 64);
    public static final Item ENGINE = block("engine", ModBlocks.ENGINE, 16);
    public static final Item FUEL_CAN = block("fuel_can", ModBlocks.FUEL_CAN, 16);
    public static final Item REPAIR_KIT = block("repair_kit", ModBlocks.REPAIR_KIT, 16);
    public static final Item FUEL_PUMP = block("fuel_pump", ModBlocks.FUEL_PUMP, 16);
    public static final Item WRENCH = register("wrench", Item::new, new Item.Properties().stacksTo(1));
    public static final Item JACK = register("jack", Item::new, new Item.Properties().stacksTo(1));
    public static final Item EMPTY_CAN = register("empty_can", Item::new, new Item.Properties().stacksTo(16));
    public static final Item GAS_STATION = register("gas_station", GasStationItem::new, new Item.Properties().stacksTo(4));

    private static Item block(String name, Block block, int stack) {
        return register(name, properties -> new BlockItem(block, properties), new Item.Properties().stacksTo(stack));
    }

    private static Item register(String name, Function<Item.Properties, Item> factory, Item.Properties properties) {
        ResourceKey<Item> key = ResourceKey.create(Registries.ITEM, Garasiku.id(name));
        return Registry.register(BuiltInRegistries.ITEM, key, factory.apply(properties.setId(key)));
    }

    public static void init() {
    }

    private ModItems() {
    }
}
EOF

sed -i '/output.accept(ModItems.REPAIR_KIT);/a\                    output.accept(ModItems.EMPTY_CAN);\n                    output.accept(ModItems.WRENCH);\n                    output.accept(ModItems.JACK);\n                    output.accept(ModItems.FUEL_PUMP);\n                    output.accept(ModItems.GAS_STATION);' "$J/registry/ModTabs.java"

cat > res.py << 'EOF'
import json, os
A = "src/main/resources/assets/garasiku"
D = "src/main/resources/data/garasiku"
def save(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        json.dump(data, f, indent=1)
names = ["red", "dred", "black", "dark", "grey", "light", "yellow", "glass", "lamp", "seat", "white"]
def box(color, x1, y1, z1, x2, y2, z2):
    i = names.index(color)
    u, v = i % 4 * 4, i // 4 * 4
    face = {"uv": [u + 1, v + 1, u + 3, v + 3], "texture": "#p"}
    return {"from": [x1, y1, z1], "to": [x2, y2, z2],
            "faces": {d: face for d in ("north", "south", "east", "west", "up", "down")}}
def model(path, elements, gui_scale=None):
    data = {"parent": "minecraft:block/block",
            "textures": {"p": "garasiku:block/parts", "particle": "garasiku:block/parts"},
            "elements": elements}
    if gui_scale:
        data["display"] = {"gui": {"rotation": [30, 225, 0], "translation": [0, -3, 0], "scale": [gui_scale] * 3}}
    save(path, data)
def item(name, ref):
    save(f"{A}/items/{name}.json", {"model": {"type": "minecraft:model", "model": ref}})

model(f"{A}/models/block/fuel_pump.json", [
    box("dark", 2, 0, 2, 14, 2, 14), box("red", 3, 2, 4, 13, 22, 12), box("white", 2.5, 22, 3.5, 13.5, 30, 12.5),
    box("black", 4, 23, 3, 12, 28, 3.5), box("lamp", 5, 24, 2.8, 11, 27, 3), box("yellow", 4, 14, 3.5, 12, 17, 4),
    box("black", 13, 8, 7, 15, 20, 9), box("grey", 13, 18, 6, 15, 21, 10)], 0.45)
for name in ("wrench", "jack", "empty_can", "gas_station"):
    item(name, f"garasiku:item/{name}")
model(f"{A}/models/item/wrench.json", [
    box("light", 7, 2, 7, 9, 11, 9), box("light", 4, 11, 7, 12, 13, 9),
    box("light", 4, 13, 7, 6, 15, 9), box("light", 10, 13, 7, 12, 15, 9), box("red", 6.8, 2, 6.8, 9.2, 6, 9.2)])
model(f"{A}/models/item/jack.json", [
    box("dark", 2, 0, 4, 14, 2, 12), box("red", 5, 2, 5, 11, 8, 11), box("light", 6.5, 8, 6.5, 9.5, 13, 9.5),
    box("black", 4, 13, 5, 12, 15, 11), box("black", 11, 4, 7, 16, 5, 9)])
model(f"{A}/models/item/empty_can.json", [
    box("grey", 4, 0, 5, 12, 12, 11), box("dark", 6, 3, 4.6, 10, 9, 11.4),
    box("black", 5, 12, 7, 6, 14, 9), box("black", 8, 12, 7, 9, 14, 9), box("black", 5, 13.5, 7, 9, 14.5, 9)])
model(f"{A}/models/item/gas_station.json", [
    box("dark", 0, 0, 1, 16, 1, 15), box("white", 1, 1, 7, 2, 12, 9), box("white", 14, 1, 7, 15, 12, 9),
    box("red", 0, 12, 1, 16, 15, 15), box("red", 4, 1, 6.5, 6, 8, 9.5), box("red", 10, 1, 6.5, 12, 8, 9.5)])
item("fuel_pump", "garasiku:block/fuel_pump")
save(f"{A}/blockstates/fuel_pump.json", {"variants": {
    f"facing={d}": {"model": "garasiku:block/fuel_pump", "y": y}
    for d, y in (("north", 0), ("east", 90), ("south", 180), ("west", 270))}})
for gone in (f"{A}/blockstates/truck_body.json", f"{D}/loot_table/blocks/truck_body.json"):
    if os.path.exists(gone):
        os.remove(gone)
save(f"{D}/loot_table/blocks/fuel_pump.json", {"type": "minecraft:block", "pools": [{
    "rolls": 1, "entries": [{"type": "minecraft:item", "name": "garasiku:fuel_pump"}]}]})

def recipe(name, pattern, key):
    save(f"{D}/recipe/{name}.json", {"type": "minecraft:crafting_shaped", "category": "misc",
         "pattern": pattern, "key": key, "result": {"id": f"garasiku:{name}", "count": 1}})
I = "minecraft:iron_ingot"
recipe("wrench", ["I I", " I ", " I "], {"I": I})
recipe("jack", [" I ", "IPI", "III"], {"I": I, "P": "minecraft:piston"})
recipe("empty_can", [" N ", "I I", " I "], {"I": I, "N": "minecraft:iron_nugget"})
recipe("fuel_pump", ["IGI", "IRI", "III"], {"I": I, "G": "minecraft:glass", "R": "minecraft:red_dye"})
recipe("gas_station", ["CCC", "Q Q", "P P"], {"C": "minecraft:red_concrete",
       "Q": "minecraft:quartz_block", "P": "garasiku:fuel_pump"})

# kunci: (Inggris, Indonesia)
text = {
    "item.garasiku.truck_body": ("Pickup Frame", "Rangka Pickup"),
    "item.garasiku.wrench": ("Wrench", "Kunci Pas"),
    "item.garasiku.jack": ("Car Jack", "Dongkrak"),
    "item.garasiku.empty_can": ("Empty Jerry Can", "Jeriken Kosong"),
    "item.garasiku.gas_station": ("Gas Station Kit", "Paket Pom Bensin"),
    "item.garasiku.fuel_pump": ("Fuel Pump", "Pompa Bensin"),
    "block.garasiku.fuel_pump": ("Fuel Pump", "Pompa Bensin"),
    "message.garasiku.busy": ("Empty the car and stop the engine", "Kosongkan mobil dan matikan mesin"),
    "message.garasiku.jack_up": ("Car raised", "Mobil didongkrak"),
    "message.garasiku.jack_down": ("Car lowered", "Mobil diturunkan"),
    "message.garasiku.ready": ("Car is ready to drive", "Mobil siap dipakai"),
    "message.garasiku.need_jack": ("Use the jack first", "Dongkrak dulu"),
    "message.garasiku.wheel_in": ("Wheel installed", "Ban terpasang"),
    "message.garasiku.engine_in": ("Engine in, tighten with wrench", "Mesin masuk, kencangkan pakai kunci"),
    "message.garasiku.engine_tight": ("Engine tightened", "Mesin sudah kencang"),
    "message.garasiku.not_assembled": ("Car is not fully assembled", "Mobil belum selesai dirakit"),
    "message.garasiku.pumping": ("Refueling...", "Mengisi bensin..."),
    "message.garasiku.no_vehicle": ("No car nearby needs fuel", "Tidak ada mobil yang perlu diisi"),
}
for i, lang in enumerate(("en_us", "id_id")):
    path = f"{A}/lang/{lang}.json"
    with open(path) as f:
        data = json.load(f)
    data.update({k: v[i] for k, v in text.items()})
    save(path, data)
EOF
python3 res.py
rm res.py
echo "Update 1.2.0 terpasang."
# SELESAI-PENUH
