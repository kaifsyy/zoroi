const std = @import("std");
const vk = @import("vk");

const vkSwapchain = @import("swapchain.zig").Swapchain;
const vkPipeline = @import("renderer/pipeline.zig").Pipeline;

pub const Surface = struct {
    proxy: vk.InstanceProxy,
    handle: vk.SurfaceKHR,
    swapchain: vkSwapchain = undefined,

    pipeline: ?*vkPipeline = null,

    pub fn createSurfaceKHR(
        proxy: vk.InstanceProxy,
        display: *anyopaque,
        surface: *anyopaque,
    ) !Surface {
        std.log.debug("Creating Vulkan Wayland surface", .{});
        const create_info = vk.WaylandSurfaceCreateInfoKHR{
            .s_type = .wayland_surface_create_info_khr,
            .p_next = null,
            .flags = .{},
            .display = @ptrCast(display),
            .surface = @ptrCast(surface),
        };

        const handle = try proxy.createWaylandSurfaceKHR(
            &create_info,
            null,
        );

        std.log.debug("Vulkan Wayland surface created", .{});
        return .{
            .proxy = proxy,
            .handle = handle,
        };
    }

    pub fn deinit(self: *Surface) !void {
        std.log.debug("Destroying Vulkan surface", .{});
        self.proxy.destroySurfaceKHR(self.handle, null);
    }
};
