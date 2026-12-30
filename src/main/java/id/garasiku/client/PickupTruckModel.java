package id.garasiku.client;

import net.minecraft.client.model.EntityModel;
import net.minecraft.client.model.geom.ModelPart;
import net.minecraft.client.model.geom.PartPose;
import net.minecraft.client.model.geom.builders.CubeListBuilder;
import net.minecraft.client.model.geom.builders.LayerDefinition;
import net.minecraft.client.model.geom.builders.MeshDefinition;
import net.minecraft.client.model.geom.builders.PartDefinition;

/**
 * Satuan 1/16 blok. +Z = depan, -Y = atas, +X = kanan supir.
 */
public class PickupTruckModel extends EntityModel<PickupTruckRenderState> {
    private final ModelPart frontRight;
    private final ModelPart frontLeft;
    private final ModelPart rearRight;
    private final ModelPart rearLeft;

    public PickupTruckModel(ModelPart root) {
        super(root);
        this.frontRight = root.getChild("wheel_fr");
        this.frontLeft = root.getChild("wheel_fl");
        this.rearRight = root.getChild("wheel_rr");
        this.rearLeft = root.getChild("wheel_rl");
    }

    public static LayerDefinition createBodyLayer() {
        MeshDefinition mesh = new MeshDefinition();
        PartDefinition root = mesh.getRoot();

        // bodi merah
        root.addOrReplaceChild("red", CubeListBuilder.create().texOffs(0, 0)
                // kap mesin
                .addBox(-15, -22, 14, 30, 9, 16)
                // pintu, dinding belakang, sekat depan
                .addBox(-15, -22, -12, 2, 9, 26)
                .addBox(13, -22, -12, 2, 9, 26)
                .addBox(-13, -24, -12, 26, 11, 2)
                .addBox(-13, -24, 12, 26, 11, 2)
                // atap
                .addBox(-15, -38, -12, 30, 2, 24)
                // tiang kabin double cabin
                .addBox(-15, -36, 10, 2, 14, 2)
                .addBox(13, -36, 10, 2, 14, 2)
                .addBox(-15, -36, 0, 2, 14, 2)
                .addBox(13, -36, 0, 2, 14, 2)
                .addBox(-15, -36, -12, 2, 14, 2)
                .addBox(13, -36, -12, 2, 14, 2)
                // bak belakang
                .addBox(-15, -22, -32, 2, 9, 20)
                .addBox(13, -22, -32, 2, 9, 20)
                .addBox(-13, -22, -32, 26, 9, 2),
                PartPose.ZERO);

        // sasis dan detail hitam
        root.addOrReplaceChild("dark", CubeListBuilder.create().texOffs(0, 96)
                .addBox(-10, -13, -30, 20, 6, 60)
                .addBox(-13, -14, -10, 26, 1, 22)
                .addBox(-13, -15, -30, 26, 2, 18)
                .addBox(-13, -25, 10, 26, 2, 2)
                .addBox(5, -26, 8, 6, 5, 1)
                .addBox(-18, -27, 11, 3, 4, 2)
                .addBox(15, -27, 11, 3, 4, 2),
                PartPose.ZERO);

        root.addOrReplaceChild("chrome", CubeListBuilder.create().texOffs(0, 176)
                .addBox(-16, -16, 30, 32, 4, 2)
                .addBox(-16, -16, -34, 32, 4, 2)
                .addBox(-8, -20, 30, 16, 4, 1),
                PartPose.ZERO);

        root.addOrReplaceChild("headlights", CubeListBuilder.create().texOffs(224, 176)
                .addBox(-14, -20, 30, 5, 3, 1)
                .addBox(9, -20, 30, 5, 3, 1),
                PartPose.ZERO);

        root.addOrReplaceChild("taillights", CubeListBuilder.create().texOffs(224, 192)
                .addBox(-15, -21, -33, 3, 4, 1)
                .addBox(12, -21, -33, 3, 4, 1),
                PartPose.ZERO);

        root.addOrReplaceChild("seats", CubeListBuilder.create().texOffs(0, 208)
                .addBox(-12, -26, -2, 10, 12, 2)
                .addBox(2, -26, -2, 10, 12, 2)
                .addBox(-12, -15, 0, 24, 1, 8)
                .addBox(-12, -26, -10, 24, 12, 2),
                PartPose.ZERO);

        wheel(root, "wheel_fr", 14, 21, 3);
        wheel(root, "wheel_fl", -14, 21, -4);
        wheel(root, "wheel_rr", 14, -21, 3);
        wheel(root, "wheel_rl", -14, -21, -4);

        return LayerDefinition.create(mesh, 256, 256);
    }

    private static void wheel(PartDefinition root, String name, float x, float z, float hubX) {
        PartDefinition wheel = root.addOrReplaceChild(name, CubeListBuilder.create()
                .texOffs(128, 176).addBox(-3, -5, -5, 6, 10, 10),
                PartPose.offset(x, -6, z));
        // kotak kedua diputar 45 derajat supaya ban terlihat bulat
        wheel.addOrReplaceChild("round", CubeListBuilder.create()
                .texOffs(128, 176).addBox(-2.9F, -5, -5, 5.8F, 10, 10),
                PartPose.rotation((float) (Math.PI / 4), 0, 0));
        wheel.addOrReplaceChild("hub", CubeListBuilder.create()
                .texOffs(192, 176)
                .addBox(hubX, -4, -1, 1, 8, 2)
                .addBox(hubX, -2, -2, 1, 4, 4),
                PartPose.ZERO);
    }

    @Override
    public void setupAnim(PickupTruckRenderState state) {
        super.setupAnim(state);
        float spin = -state.wheelSpin;
        frontRight.xRot = spin;
        frontLeft.xRot = spin;
        rearRight.xRot = spin;
        rearLeft.xRot = spin;

        float turn = state.steer * 0.5F;
        frontRight.yRot = turn;
        frontLeft.yRot = turn;
    }
}
