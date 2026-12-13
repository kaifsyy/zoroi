const std = @import("std");
const vk = @import("vk");

pub const vkSurfaceKHR = @import("surface.zig").Surface;
pub const vkSwapchain = @import("swapchain.zig").Swapchain;

const vkLoader = @import("loader.zig").Loader;
const vkInstance = @import("instance.zig").Instance;
const vkPhysicalDevices = @import("physical_devices.zig").PhysicalDevices;
const vkDevice = @import("device.zig").Device;
const vkRenderer = @import("renderer/renderer.zig").Renderer;

const Platform = @import("platform").Platform;

const Allocator = std.mem.Allocator;
const Io = std.Io;

pub const Vulkan = struct {
    allocator: Allocator,

    loader: vkLoader,
    instance: vkInstance,
    physical_devices: vkPhysicalDevices,
    device: vkDevice,

    renderer: vkRenderer,

    pub fn init(io: std.Io, allocator: Allocator, platform: Platform) !Vulkan {
        var vk_loader = try vkLoader.init();
        std.log.info("Vulkan loader initialized", .{});

        const vk_instance =
            try vkInstance.init(allocator, &vk_loader, &Platform.extensions);
        std.log.info("Vulkan instance initialized", .{});

        const vk_physical_devices =
            try vkPhysicalDevices.init(allocator, vk_instance.proxy);

        const wl_surface = try platform.compositor.CreateSurface();
        defer std.log.debug("Destroying temporary Wayland surface", .{});
        defer platform.compositor.destroySurface(wl_surface);

        var vk_surface_khr = try vkSurfaceKHR.createSurfaceKHR(
            vk_instance.proxy,
            platform.display.display,
            wl_surface,
        );
        defer std.log.debug("Destroying temporary Vulkan surface", .{});
        defer vk_surface_khr.proxy.destroySurfaceKHR(vk_surface_khr.handle, null);

        const suitable_device = try vk_physical_devices.findSuitableDevice(.{
            .extensions = &.{
                "VK_KHR_swapchain",
            },
            .surface = vk_surface_khr.handle,
        });

        const vk_device = try vkDevice.init(
            allocator,
            vk_instance,
            suitable_device,
            &.{
                "VK_KHR_swapchain",
            },
        );
        std.log.info("Vulkan logical device initialized", .{});

        const renderer = try vkRenderer.init(io, vk_device);
        std.log.info("Vulkan Renderer initialized", .{});

        return .{
            .allocator = allocator,
            .loader = vk_loader,
            .instance = vk_instance,
            .physical_devices = vk_physical_devices,
            .device = vk_device,
            .renderer = renderer,
        };
    }

    pub fn createSwapchain(
        self: *Vulkan,
        vk_suface_khr: vkSurfaceKHR,
        width: u32,
        height: u32,
    ) !vkSwapchain {
        const swapchain = try vkSwapchain.init(
            self.allocator,
            &self.device,
            self.instance.proxy,
            vk_suface_khr.handle,
            width,
            height,
        );
        return swapchain;
    }

    pub fn createSurfaceKHR(
        self: *Vulkan,
        display: *anyopaque,
        surface: *anyopaque,
    ) !vkSurfaceKHR {
        var vk_surface = try vkSurfaceKHR.createSurfaceKHR(
            self.instance.proxy,
            display,
            surface,
        );
        errdefer vk_surface.deinit() catch {};

        const supported = try self.instance.proxy
            .getPhysicalDeviceSurfaceSupportKHR(
            self.device.suitable_device.physical_device,
            self.device.suitable_device.present_family,
            vk_surface.handle,
        );

        if (supported != .true) {
            return error.PresentationNotSupported;
        }

        return vk_surface;
    }

    // pub fn findSuitableDevice(
    //     allocator: Allocator,
    //     instance: vkInstance,
    //     vk_physical_devices: vkPhysicalDevices,
    // ) !struct { vk.PhysicalDevice, u32 } {
    //     for (vk_physical_devices.devices) |physical_device| {
    //         const families = try vkQueueFamilies.init(
    //             allocator,
    //             instance.proxy,
    //             physical_device,
    //         );
    //
    //         if (families.graphics_family) |index| {
    //             return .{ physical_device, index };
    //         }
    //     }
    //
    //     return error.NoSuitableDevice;
    // }

    pub fn deinit(self: *Vulkan) void {
        self.device.deinit(self.allocator);
        self.physical_devices.deinit();
        self.instance.deinit(self.allocator);
        self.loader.deinit();
    }
};
