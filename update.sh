#!/usr/bin/env bash
set -euo pipefail
[ -f build.gradle ] && [ -d src/main/java/id/garasiku ] || { echo "Jalankan di folder proyek: cd ~/garasiku"; exit 1; }
J=src/main/java/id/garasiku
mkdir -p "$J/block"
sed -i 's/^mod_version=.*/mod_version=1.1.0/' gradle.properties

cat > "$J/block/PartBlock.java" << 'EOF'
package id.garasiku.block;

import com.mojang.serialization.MapCodec;
import net.minecraft.core.BlockPos;
import net.minecraft.core.Direction;
import net.minecraft.world.item.context.BlockPlaceContext;
import net.minecraft.world.level.BlockGetter;
import net.minecraft.world.level.block.Block;
import net.minecraft.world.level.block.HorizontalDirectionalBlock;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.level.block.state.StateDefinition;
import net.minecraft.world.phys.shapes.CollisionContext;
import net.minecraft.world.phys.shapes.VoxelShape;

public class PartBlock extends HorizontalDirectionalBlock {
    public static final MapCodec<PartBlock> CODEC = simpleCodec(PartBlock::new);
    private static final VoxelShape SHAPE = Block.box(2, 0, 2, 14, 12, 14);

    public PartBlock(Properties properties) {
        super(properties);
        registerDefaultState(stateDefinition.any().setValue(FACING, Direction.NORTH));
    }

    @Override
    protected MapCodec<? extends HorizontalDirectionalBlock> codec() {
        return CODEC;
    }

    @Override
    protected void createBlockStateDefinition(StateDefinition.Builder<Block, BlockState> builder) {
        builder.add(FACING);
    }

    @Override
    public BlockState getStateForPlacement(BlockPlaceContext context) {
        return defaultBlockState().setValue(FACING, context.getHorizontalDirection().getOpposite());
    }

    @Override
    protected VoxelShape getShape(BlockState state, BlockGetter level, BlockPos pos, CollisionContext context) {
        return SHAPE;
    }
}
EOF

cat > "$J/registry/ModBlocks.java" << 'EOF'
package id.garasiku.registry;

import id.garasiku.Garasiku;
import id.garasiku.block.PartBlock;
import net.minecraft.core.Registry;
import net.minecraft.core.registries.BuiltInRegistries;
import net.minecraft.core.registries.Registries;
import net.minecraft.resources.ResourceKey;
import net.minecraft.world.level.block.Block;
import net.minecraft.world.level.block.SoundType;
import net.minecraft.world.level.block.state.BlockBehaviour;

public final class ModBlocks {
    public static final Block WHEEL = register("wheel");
    public static final Block ENGINE = register("engine");
    public static final Block TRUCK_BODY = register("truck_body");
    public static final Block FUEL_CAN = register("fuel_can");
    public static final Block REPAIR_KIT = register("repair_kit");

    private static Block register(String name) {
        ResourceKey<Block> key = ResourceKey.create(Registries.BLOCK, Garasiku.id(name));
        BlockBehaviour.Properties properties = BlockBehaviour.Properties.of()
                .setId(key).strength(0.6F).sound(SoundType.METAL).noOcclusion();
        return Registry.register(BuiltInRegistries.BLOCK, key, new PartBlock(properties));
    }

    private ModBlocks() {
    }
}
EOF

cat > "$J/registry/ModItems.java" << 'EOF'
package id.garasiku.registry;

import id.garasiku.Garasiku;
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
    public static final Item PICKUP_TRUCK = register("pickup_truck", VehicleSpawnItem::new, new Item.Properties().stacksTo(1));
    public static final Item WHEEL = block("wheel", ModBlocks.WHEEL, 64);
    public static final Item ENGINE = block("engine", ModBlocks.ENGINE, 16);
    public static final Item TRUCK_BODY = block("truck_body", ModBlocks.TRUCK_BODY, 16);
    public static final Item FUEL_CAN = block("fuel_can", ModBlocks.FUEL_CAN, 16);
    public static final Item REPAIR_KIT = block("repair_kit", ModBlocks.REPAIR_KIT, 16);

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

cat > make_models.py << 'EOF'
import json, os
from PIL import Image
A = "src/main/resources/assets/garasiku"
D = "src/main/resources/data/garasiku"

def save(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        json.dump(data, f, indent=1)

COLORS = {
    "red": (190, 30, 34), "dred": (125, 18, 22), "black": (26, 26, 29), "dark": (65, 68, 76),
    "grey": (150, 156, 166), "light": (210, 214, 222), "yellow": (240, 190, 40), "glass": (140, 200, 232),
    "lamp": (255, 248, 200), "seat": (150, 112, 76), "white": (240, 240, 240),
}
names = list(COLORS)
img = Image.new("RGBA", (16, 16), (0, 0, 0, 255))
for i, n in enumerate(names):
    x, y = i % 4 * 4, i // 4 * 4
    img.paste(COLORS[n] + (255,), (x, y, x + 4, y + 4))
os.makedirs(A + "/textures/block", exist_ok=True)
img.save(A + "/textures/block/parts.png")

def box(color, x1, y1, z1, x2, y2, z2):
    i = names.index(color)
    u, v = i % 4 * 4, i // 4 * 4
    face = {"uv": [u + 1, v + 1, u + 3, v + 3], "texture": "#p"}
    return {"from": [round(x1, 3), round(y1, 3), round(z1, 3)],
            "to": [round(x2, 3), round(y2, 3), round(z2, 3)],
            "faces": {d: face for d in ("north", "south", "east", "west", "up", "down")}}

def model(path, elements, display=None):
    data = {"parent": "minecraft:block/block",
            "textures": {"p": "garasiku:block/parts", "particle": "garasiku:block/parts"},
            "elements": elements}
    if display:
        data["display"] = display
    save(path, data)

parts = {
    "wheel": [
        box("black", 5, 3, 1, 11, 11, 15), box("black", 5, 0, 4, 11, 14, 12),
        box("black", 5.01, 1.5, 2.5, 10.99, 12.5, 13.5),
        box("grey", 4.5, 4, 5, 11.5, 10, 11), box("light", 4, 5.5, 6.5, 12, 8.5, 9.5)],
    "engine": [
        box("dark", 3, 0, 2, 13, 7, 14), box("grey", 4, 7, 3, 12, 9, 13),
        box("light", 5, 9, 4, 11, 11, 6), box("light", 5, 9, 7, 11, 11, 9), box("light", 5, 9, 10, 11, 11, 12),
        box("black", 5, 2, 1, 11, 6, 2), box("red", 2, 3, 4, 3, 5, 12), box("red", 13, 3, 4, 14, 5, 12),
        box("yellow", 7, 3, 0.5, 9, 5, 1)],
    "truck_body": [
        box("red", 3, 2, 1, 13, 6, 15), box("red", 3, 6, 1, 4, 11, 2), box("red", 12, 6, 1, 13, 11, 2),
        box("red", 3, 6, 9, 4, 11, 10), box("red", 12, 6, 9, 13, 11, 10), box("red", 3, 11, 1, 13, 12, 10),
        box("glass", 4, 6, 9.4, 12, 11, 9.6), box("dred", 4, 6, 1.2, 12, 8, 1.8),
        box("black", 4, 0, 2, 12, 2, 14)],
    "fuel_can": [
        box("red", 4, 0, 5, 12, 12, 11), box("dred", 6, 3, 4.6, 10, 9, 11.4),
        box("black", 5, 12, 7, 6, 14, 9), box("black", 8, 12, 7, 9, 14, 9), box("black", 5, 13.5, 7, 9, 14.5, 9),
        box("yellow", 10, 12, 7, 12, 14, 9)],
    "repair_kit": [
        box("grey", 2, 0, 4, 14, 8, 12), box("dark", 2, 5, 3.8, 14, 6, 12.2),
        box("black", 5, 8, 7, 6, 10, 9), box("black", 10, 8, 7, 11, 10, 9), box("black", 5, 10, 7, 11, 11, 9),
        box("white", 5, 1, 3.6, 11, 5, 4), box("red", 7.25, 1.25, 3.4, 8.75, 4.75, 3.6),
        box("red", 6, 2.25, 3.3, 10, 3.75, 3.4)],
}

variants = {"facing=north": {"y": 0}, "facing=east": {"y": 90}, "facing=south": {"y": 180}, "facing=west": {"y": 270}}
for name, elements in parts.items():
    model(f"{A}/models/block/{name}.json", elements)
    save(f"{A}/blockstates/{name}.json",
         {"variants": {k: dict(v, model=f"garasiku:block/{name}") for k, v in variants.items()}})
    save(f"{A}/items/{name}.json", {"model": {"type": "minecraft:model", "model": f"garasiku:block/{name}"}})
    save(f"{D}/loot_table/blocks/{name}.json", {
        "type": "minecraft:block",
        "pools": [{"rolls": 1, "entries": [{"type": "minecraft:item", "name": f"garasiku:{name}"}],
                   "conditions": [{"condition": "minecraft:survives_explosion"}]}]})

S = 0.34
truck = []
def t(color, x, y, z, dx, dy, dz):
    truck.append(box(color, 8 + x * S, 3 - (y + dy) * S, 8 + z * S,
                     8 + (x + dx) * S, 3 - y * S, 8 + (z + dz) * S))
t("red", -15, -22, 14, 30, 9, 16)
for x in (-15, 13):
    t("red", x, -22, -12, 2, 9, 26)
    t("red", x, -22, -32, 2, 9, 20)
    for z in (10, 0, -12):
        t("red", x, -36, z, 2, 14, 2)
t("red", -13, -24, -12, 26, 11, 2)
t("red", -13, -24, 12, 26, 11, 2)
t("red", -15, -38, -12, 30, 2, 24)
t("red", -13, -22, -32, 26, 9, 2)
t("glass", -13, -36, 10.5, 26, 12, 1)
t("glass", -14.5, -36, 2, 1, 14, 8)
t("glass", 13.5, -36, 2, 1, 14, 8)
t("glass", -14.5, -36, -10, 1, 14, 10)
t("glass", 13.5, -36, -10, 1, 14, 10)
t("black", -10, -13, -30, 20, 6, 60)
t("dred", -13, -15, -30, 26, 2, 18)
t("light", -16, -16, 30, 32, 4, 2)
t("light", -16, -16, -34, 32, 4, 2)
t("dark", -8, -20, 30, 16, 4, 1)
t("lamp", -14, -20, 30, 5, 3, 1)
t("lamp", 9, -20, 30, 5, 3, 1)
for x in (11, -17):
    for z in (21, -21):
        t("black", x, -11, z - 7, 6, 10, 14)
        t("black", x + 0.01, -13, z - 5, 5.98, 14, 10)
        t("light", x - 0.5, -9, z - 3, 7, 6, 6)

model(f"{A}/models/item/pickup_truck.json", truck, {
    "gui": {"rotation": [25, 45, 0], "translation": [0, -0.5, 0], "scale": [0.66, 0.66, 0.66]},
    "ground": {"translation": [0, 2, 0], "scale": [0.35, 0.35, 0.35]},
    "fixed": {"rotation": [0, 90, 0], "scale": [0.6, 0.6, 0.6]},
    "thirdperson_righthand": {"rotation": [75, 45, 0], "translation": [0, 2.5, 0], "scale": [0.35, 0.35, 0.35]},
    "firstperson_righthand": {"rotation": [0, 45, 0], "scale": [0.35, 0.35, 0.35]},
})

for lang in ("en_us", "id_id"):
    path = f"{A}/lang/{lang}.json"
    with open(path) as f:
        data = json.load(f)
    for name in parts:
        data[f"block.garasiku.{name}"] = data[f"item.garasiku.{name}"]
    save(path, data)
EOF
python3 make_models.py
rm make_models.py
echo "Update 1.1.0 terpasang."
