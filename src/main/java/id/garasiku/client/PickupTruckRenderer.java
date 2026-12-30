package id.garasiku.client;

import com.mojang.blaze3d.vertex.PoseStack;
import com.mojang.math.Axis;
import id.garasiku.Garasiku;
import id.garasiku.entity.PickupTruckEntity;
import net.minecraft.client.renderer.LightTexture;
import net.minecraft.client.renderer.SubmitNodeCollector;
import net.minecraft.client.renderer.entity.EntityRenderer;
import net.minecraft.client.renderer.entity.EntityRendererProvider;
import net.minecraft.client.renderer.rendertype.RenderTypes;
import net.minecraft.client.renderer.state.CameraRenderState;
import net.minecraft.client.renderer.texture.OverlayTexture;
import net.minecraft.resources.Identifier;
import net.minecraft.world.phys.AABB;

public class PickupTruckRenderer extends EntityRenderer<PickupTruckEntity, PickupTruckRenderState> {
    private static final Identifier TEXTURE = Garasiku.id("textures/entity/pickup_truck.png");
    private static final Identifier LIGHTS = Garasiku.id("textures/entity/pickup_truck_lights.png");

    private final PickupTruckModel model;

    public PickupTruckRenderer(EntityRendererProvider.Context context) {
        super(context);
        this.model = new PickupTruckModel(context.bakeLayer(GarasikuClient.PICKUP_LAYER));
        this.shadowRadius = 1.4F;
    }

    @Override
    public PickupTruckRenderState createRenderState() {
        return new PickupTruckRenderState();
    }

    @Override
    public void extractRenderState(PickupTruckEntity entity, PickupTruckRenderState state, float partialTick) {
        super.extractRenderState(entity, state, partialTick);
        state.yaw = entity.getYRot(partialTick);
        state.wheelSpin = entity.getWheelSpin(partialTick);
        state.steer = entity.getSteer(partialTick);
        state.lights = entity.isLightsOn();
    }

    @Override
    public void submit(PickupTruckRenderState state, PoseStack poseStack, SubmitNodeCollector collector,
                       CameraRenderState camera) {
        poseStack.pushPose();
        poseStack.mulPose(Axis.YP.rotationDegrees(-state.yaw));
        poseStack.scale(-1.0F, -1.0F, 1.0F);

        collector.submitModel(model, state, poseStack, RenderTypes.entityCutoutNoCull(TEXTURE),
                state.lightCoords, OverlayTexture.NO_OVERLAY, state.outlineColor, null);
        if (state.lights) {
            collector.order(1).submitModel(model, state, poseStack, RenderTypes.eyes(LIGHTS),
                    LightTexture.FULL_BRIGHT, OverlayTexture.NO_OVERLAY, 0, null);
        }

        poseStack.popPose();
        super.submit(state, poseStack, collector, camera);
    }

    @Override
    protected AABB getBoundingBoxForCulling(PickupTruckEntity entity) {
        // modelnya lebih panjang dari hitbox
        return super.getBoundingBoxForCulling(entity).inflate(1.5);
    }
}
