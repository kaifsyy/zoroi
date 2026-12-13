const std = @import("std");

const Allocator = std.mem.Allocator;

const Vulkan = @import("vulkan").Vulkan;
const vkSurface = @import("vulkan").vkSurfaceKHR;
const vkSwapchain = @import("vulkan").vkSwapchain;

const Plaform = @import("platform").Platform;

pub const Graphics_Surface = union(enum) {
    vk_surface_khr: vkSurface,
    // egl_surface: EglSurface,
    // sofware_surface: SorftwareSurface,

    const Self = @This();

    // pub fn render(self: *Graphics_Surface) void {
    //     const image = try self.vk_surface_khr.swapchain.acquireNextImage();
    //
    //
    // }
    pub fn render_test(self: *Self) !void {
        switch (self.*) {
            .vk_surface_khr => |*v| {
                var swapchain = &v.swapchain;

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

                // Drawing commands later.

                swapchain.device.proxy.cmdEndRendering(command_buffer);

                swapchain.transitionToPresent(
                    command_buffer,
                    index,
                );

                try swapchain.device.proxy.endCommandBuffer(command_buffer);
                try swapchain.submitAndPresent(index);
            },
        }
    }

    pub fn deinit(self: *Graphics_Surface) void {
        switch (self.*) {
            .vk_surface_khr => |*v| v.deinit(),
        }
    }
};

pub const Graphics_Backend = union(enum) {
    vulkan: Vulkan,
    // opengl: OpenGL,
    // software: Software,

    pub fn init(io: std.Io, allocator: Allocator, platform: Plaform) !Graphics_Backend {
        const vulkan = try Vulkan.init(io, allocator, platform);
        return .{ .vulkan = vulkan };

        // if (OpenGL.init(allocator)) |renderer| {
        //     return .{ .opengl = renderer };
        // } else |err| {
        //     std.debug.print("OpenGL Intialization failed! {}", .{err});
        // }
        //
        // if (Software.init(allocator)) |renderer| {
        //     return .{ .software = renderer };
        // } else |err| {
        //     std.debug.print("Software Intialization failed! {}", .{err});
        // }

    }

    pub fn createSurface(self: *Graphics_Backend, display: *anyopaque, surface: *anyopaque, w: u32, h: u32) !Graphics_Surface {
        switch (self.*) {
            .vulkan => |*v| {
                var vk_surface_khr = try v.createSurfaceKHR(display, surface);
                errdefer vk_surface_khr.deinit() catch {};

                var swapchain = try v.createSwapchain(vk_surface_khr, w, h);
                errdefer swapchain.deinit(v.allocator) catch {};

                vk_surface_khr.swapchain = swapchain;

                try v.renderer.setPipeline(&vk_surface_khr);

                return .{ .vk_surface_khr = vk_surface_khr };
            },
        }
    }

    pub fn deinit(self: *Graphics_Backend) void {
        switch (self.*) {
            .vulkan => |*r| r.deinit(),
            // .opengl => |*r| r.deinit(),
            // .software => |*r| r.deinit(),
        }
    }
};
