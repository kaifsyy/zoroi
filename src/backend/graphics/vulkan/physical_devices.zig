const std = @import("std");
const vk = @import("vk");

const vkQueueFamilies = @import("queue_families.zig").QueueFamilies;
const Allocator = std.mem.Allocator;

pub const SuitableDevice = struct {
    physical_device: vk.PhysicalDevice = undefined,

    graphics_family: u32 = 0,
    present_family: u32 = 0,
};

pub const DeviceConfig = struct {
    surface: ?vk.SurfaceKHR = null,
    extensions: []const [*:0]const u8,
    graphics: bool = true,
    presentation: bool = true,
    swapchain: bool = true,
};

pub const PhysicalDevices = struct {
    allocator: Allocator,

    proxy: vk.InstanceProxy,
    devices: []vk.PhysicalDevice,

    const Self = @This();

    pub fn init(
        allocator: std.mem.Allocator,
        proxy: vk.InstanceProxy,
    ) !PhysicalDevices {
        const devices = try proxy.enumeratePhysicalDevicesAlloc(allocator);
        std.log.info("Enumerated {d} Vulkan physical devices", .{devices.len});

        return .{
            .allocator = allocator,
            .proxy = proxy,
            .devices = devices,
        };
    }

    pub fn printDevices(self: *const PhysicalDevices, instance: vk.InstanceProxy) void {
        for (self.devices) |device| {
            const properties = instance.getPhysicalDeviceProperties(device);
            const name = std.mem.sliceTo(&properties.device_name, 0);
            std.log.info("GPU: {s}", .{name});
        }
    }

    pub fn printDevice(
        self: *const PhysicalDevices,
        physical_device: vk.PhysicalDevice,
    ) void {
        const properties = self.proxy.getPhysicalDeviceProperties(physical_device);

        const name = std.mem.sliceTo(&properties.device_name, 0);
        std.log.info("Selected GPU: {s}", .{name});
        std.log.info("GPU type: {s}", .{@tagName(properties.device_type)});
        std.log.info("Vendor ID: 0x{x:0>4}", .{properties.vendor_id});
        std.log.info("Device ID: 0x{x:0>4}", .{properties.device_id});
        const api = formatApiVersion(properties.api_version);

        std.log.info("API version: {d}.{d}.{d}", .{
            api.major,
            api.minor,
            api.patch,
        });

        if (formatDriverVersion(properties.vendor_id, properties.driver_version)) |driver| {
            std.log.info("Driver version: {d}.{d}.{d}", .{
                driver.major,
                driver.minor,
                driver.patch,
            });
        } else {
            std.log.info("Driver version (raw): {d}", .{
                properties.driver_version,
            });
        }
        std.log.info("Maximum 2D image dimension: {d}", .{
            properties.limits.max_image_dimension_2d,
        });
    }

    pub fn supportsDynamicRendering(
        self: *const PhysicalDevices,
        physical_device: vk.PhysicalDevice,
    ) bool {
        var features = vk.PhysicalDeviceDynamicRenderingFeatures{};

        var features2 = vk.PhysicalDeviceFeatures2{
            .p_next = &features,
            .features = std.mem.zeroes(vk.PhysicalDeviceFeatures),
        };

        self.proxy.getPhysicalDeviceFeatures2(
            physical_device,
            &features2,
        );

        return features.dynamic_rendering == .true;
    }

    pub fn hasExtensions(
        self: *const PhysicalDevices,
        physical_device: vk.PhysicalDevice,
        required: []const [*:0]const u8,
    ) !bool {
        const extensions = try self.proxy.enumerateDeviceExtensionPropertiesAlloc(
            physical_device,
            null,
            self.allocator,
        );
        defer self.allocator.free(extensions);

        for (required) |requirement| {
            var found = false;

            for (extensions) |extension| {
                const name = std.mem.sliceTo(&extension.extension_name, 0);

                if (std.mem.eql(u8, name, std.mem.span(requirement))) {
                    found = true;
                    break;
                }
            }

            if (!found) {
                std.log.debug("Missing device extension: {s}", .{
                    std.mem.span(requirement),
                });
                return false;
            }
        }

        return true;
    }

    pub fn findSuitableDevice(
        self: *const PhysicalDevices,
        config: DeviceConfig,
    ) !SuitableDevice {
        var suitable_device: SuitableDevice = .{};

        std.log.debug("Evaluating physical device", .{});
        for (self.devices) |physical_device| {
            {
                const families = try vkQueueFamilies.init(
                    self.allocator,
                    self.proxy,
                    physical_device,
                );
                defer families.deinit();

                if (!try self.hasExtensions(physical_device, config.extensions)) {
                    continue;
                }
                std.log.debug("Required device extensions supported", .{});

                if (!self.supportsDynamicRendering(physical_device)) {
                    std.log.debug("Dynamic rendering not supported", .{});
                    continue;
                }

                if (config.graphics) suitable_device.graphics_family = families.hasGraphicsSupport() orelse continue;
                std.log.debug("Graphics queue family: {d}", .{
                    suitable_device.graphics_family,
                });

                if (config.presentation) {
                    const present_family = try families.hasPresentSupport(config.surface.?);
                    suitable_device.present_family = present_family orelse continue;
                }
                std.log.debug("Present queue family: {d}", .{
                    suitable_device.present_family,
                });

                suitable_device.physical_device = physical_device;
                std.log.info("Suitable Vulkan physical device selected", .{});
                self.printDevice(physical_device);
                return suitable_device;
            }
        }

        std.log.err("No suitable Vulkan physical device found", .{});
        return error.NoSuitableDevice;
    }

    pub fn deinit(self: *PhysicalDevices) void {
        self.allocator.free(self.devices);
    }
};

pub const Version = struct {
    major: u32,
    minor: u32,
    patch: u32,
};

/// Vulkan API version: 7-bit major, 10-bit minor, 12-bit patch.
pub fn formatApiVersion(version: u32) Version {
    return .{
        .major = (version >> 22) & 0x7F,
        .minor = (version >> 12) & 0x3FF,
        .patch = version & 0xFFF,
    };
}

/// Vendor-specific Vulkan driver version decoding.
pub fn formatDriverVersion(
    vendor_id: u32,
    version: u32,
) ?Version {
    return switch (vendor_id) {
        // NVIDIA
        0x10DE => .{
            .major = (version >> 22) & 0x3FF,
            .minor = (version >> 14) & 0xFF,
            .patch = (version >> 6) & 0xFF,
        },

        // AMD proprietary driver encoding (RADV uses a different scheme).
        0x1002 => null,

        // Intel: encoding depends on the driver.
        0x8086 => null,

        else => null,
    };
}
