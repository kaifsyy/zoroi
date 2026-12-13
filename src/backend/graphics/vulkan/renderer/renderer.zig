const std = @import("std");
const vk = @import("vk");

const vkPipeline = @import("pipeline.zig").Pipeline;
const vkDevice = @import("../device.zig").Device;
const vkShader = @import("shaders_module.zig").Shader;
const vkSurface = @import("../surface.zig").Surface;

const MAX_PIPELINES = 4;

pub const Renderer = struct {
    device: vkDevice,

    shader: vkShader,
    pipelines: [MAX_PIPELINES]vkPipeline = undefined,
    pipeline_count: usize = 0,

    const Self = @This();

    pub fn init(io: std.Io, device: vkDevice) !Renderer {
        return .{
            .shader = try vkShader.init(
                io,
                &device,
                "src/backend/graphics/vulkan/renderer/shaders/rectangle.vert.spv",
                "src/backend/graphics/vulkan/renderer/shaders/rectangle.frag.spv",
            ),
            .device = device,
        };
    }

    pub fn render(self: *Self, surface: *vkSurface) !void {
        var swapchain = &surface.swapchain;

        const index = try swapchain.acquireNextImage();
        const command_buffer = swapchain.command_buffers[index];

        try swapchain.beginCommandBuffer(index);

        swapchain.transitionImageLayout(
            command_buffer,
            index,
        );

        swapchain.beginRendering(
            command_buffer,
            index,
        );

        const pipeline = surface.pipeline.?;

        self.device.proxy.cmdBindPipeline(
            command_buffer,
            .graphics,
            pipeline.handle,
        );

        const extent = swapchain.extent;

        const viewport = vk.Viewport{
            .x = 0,
            .y = 0,
            .width = @floatFromInt(extent.width),
            .height = @floatFromInt(extent.height),
            .min_depth = 0.0,
            .max_depth = 1.0,
        };

        const scissor = vk.Rect2D{
            .offset = .{ .x = 0, .y = 0 },
            .extent = extent,
        };

        swapchain.device.proxy.cmdSetViewport(
            command_buffer,
            0,
            @ptrCast(&viewport),
        );

        swapchain.device.proxy.cmdSetScissor(
            command_buffer,
            0,
            @ptrCast(&scissor),
        );

        self.device.proxy.cmdDraw(
            command_buffer,
            3,
            1,
            0,
            0,
        );

        swapchain.device.proxy.cmdEndRendering(command_buffer);

        swapchain.transitionToPresent(
            command_buffer,
            index,
        );

        try swapchain.device.proxy.endCommandBuffer(command_buffer);
        try swapchain.submitAndPresent(index);
    }

    pub fn setPipeline(self: *Self, surface: *vkSurface) !void {
        const format = surface.swapchain.format;

        // Reuse an existing compatible pipeline.
        for (self.pipelines[0..self.pipeline_count]) |*pipeline| {
            if (pipeline.format == format) {
                surface.pipeline = pipeline;
                return;
            }
        }

        if (self.pipeline_count == MAX_PIPELINES)
            return error.PipelineLimitReached;

        const pipeline = try vkPipeline.init(
            &self.device,
            &self.shader,
            format,
        );

        self.pipelines[self.pipeline_count] = pipeline;
        surface.pipeline = &self.pipelines[self.pipeline_count];
        self.pipeline_count += 1;
    }
};
