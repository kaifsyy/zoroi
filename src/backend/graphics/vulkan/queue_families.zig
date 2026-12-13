const std = @import("std");
const vk = @import("vk");

pub const QueueFamilies = struct {
    allocator: std.mem.Allocator,
    proxy: vk.InstanceProxy,
    physical_device: vk.PhysicalDevice,
    properties: []vk.QueueFamilyProperties,

    const Self = @This();

    pub fn init(
        allocator: std.mem.Allocator,
        instance: vk.InstanceProxy,
        physical_device: vk.PhysicalDevice,
    ) !QueueFamilies {
        var count: u32 = 0;

        instance.getPhysicalDeviceQueueFamilyProperties(
            physical_device,
            &count,
            null,
        );

        const properties =
            try allocator.alloc(vk.QueueFamilyProperties, count);

        instance.getPhysicalDeviceQueueFamilyProperties(
            physical_device,
            &count,
            properties.ptr,
        );

        std.log.debug("Enumerated {d} queue families", .{count});

        return .{
            .allocator = allocator,
            .proxy = instance,
            .physical_device = physical_device,
            .properties = properties,
        };
    }

    pub fn hasGraphicsSupport(self: Self) ?u32 {
        for (self.properties, 0..) |property, i| {
            if (property.queue_count == 0) continue;

            if (property.queue_flags.graphics) {
                return @intCast(i);
            }
        }

        return null;
    }

    pub fn hasPresentSupport(self: Self, surface: vk.SurfaceKHR) !?u32 {
        for (self.properties, 0..) |property, index| {
            if (property.queue_count == 0) continue;
            const present_supported = try self.proxy.getPhysicalDeviceSurfaceSupportKHR(
                self.physical_device,
                @intCast(index),
                surface,
            );

            if (present_supported == .true) {
                return @intCast(index);
            }
        }

        return null;
    }

    pub fn deinit(self: Self) void {
        self.allocator.free(self.properties);
    }
};
