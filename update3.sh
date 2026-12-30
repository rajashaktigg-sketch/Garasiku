#!/usr/bin/env bash
# 1.2.1: dongkrak terlihat di bawah mobil
set -euo pipefail
sed -i 's/^mod_version=.*/mod_version=1.2.1/' gradle.properties
python3 - << 'EOF'
p = "src/main/java/id/garasiku/client/PickupTruckModel.java"
s = open(p).read()
def edit(old, new):
    global s
    if s.count(old) != 1:
        raise SystemExit("GAGAL: " + old.strip())
    s = s.replace(old, new)

edit("    private final ModelPart motorBlock;\n",
     "    private final ModelPart motorBlock;\n    private final ModelPart jacks;\n")
edit('        this.motorBlock = root.getChild("motor");\n',
     '        this.motorBlock = root.getChild("motor");\n        this.jacks = root.getChild("jacks");\n')
edit("        // sasis dan detail hitam\n", """        CubeListBuilder jackShape = CubeListBuilder.create();
        for (int x : new int[] {-15, 7}) {
            jackShape.texOffs(0, 96).addBox(x, 2, -5, 8, 2, 10);
            jackShape.texOffs(0, 0).addBox(x + 2, -4, -2, 4, 6, 4);
            jackShape.texOffs(0, 176).addBox(x + 3, -7, -1, 2, 3, 2);
            jackShape.texOffs(0, 176).addBox(x + 1, -8, -3, 6, 1, 6);
        }
        root.addOrReplaceChild("jacks", jackShape, PartPose.ZERO);

        // sasis dan detail hitam
""")
edit("        motorBlock.visible = state.motor > 0;\n",
     "        motorBlock.visible = state.motor > 0;\n        jacks.visible = state.lifted;\n")
open(p, "w").write(s)
EOF
echo "Update 1.2.1 terpasang."
