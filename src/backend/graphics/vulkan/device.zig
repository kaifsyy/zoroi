const std = @import("std");
const vk = @import("vk");

const vkInstance = @import("instance.zig").Instance;
const vkSuitableDevice = @import("physical_devices.zig").SuitableDevice;
const Io = std.Io;

const priorities = [_]f32{1.0};

pub const Device = struct {
    proxy: vk.DeviceProxy,
    wrapper: *vk.DeviceWrapper,

    suitable_device: vkSuitableDevice,
    graphics_queue: vk.Queue,
    present_queue: vk.Queue,

    pub fn init(
        allocator: std.mem.Allocator,
        instance: vkInstance,
        suitable_device: vkSuitableDevice,
        extensions: []const [*:0]const u8,
    ) !Device {
        const graphics_info =
            createQueueInfo(suitable_device.graphics_family);

        const present_info =
            createQueueInfo(suitable_device.present_family);

        const queue_infos = [_]vk.DeviceQueueCreateInfo{
            graphics_info,
            present_info,
        };
        var synchronization2 = vk.PhysicalDeviceSynchronization2Features{
            .synchronization_2 = .true,
        };

        var dynamic_rendering = vk.PhysicalDeviceDynamicRenderingFeatures{
            .dynamic_rendering = .true,
            .p_next = &synchronization2,
        };

        const queue_count: u32 = if (suitable_device.graphics_family == suitable_device.present_family) 1 else 2;

        const device_info = vk.DeviceCreateInfo{
            .queue_create_info_count = queue_count,
            .p_next = &dynamic_rendering,
            .p_queue_create_infos = &queue_infos,
            .enabled_extension_count = @intCast(extensions.len),
            .pp_enabled_extension_names = extensions.ptr,
            .enabled_layer_count = 0,
            .pp_enabled_layer_names = null,
            .p_enabled_features = null,
            .flags = .{},
        };

        std.log.info("Creating logical device", .{});
        std.log.debug("Graphics queue family: {d}", .{suitable_device.graphics_family});
        std.log.debug("Present queue family: {d}", .{suitable_device.present_family});
        std.log.debug("Enabling {d} device extensions", .{extensions.len});

        const device_handle = try instance.proxy.createDevice(
            suitable_device.physical_device,
            &device_info,
            null,
        );
        std.log.info("Logical device created", .{});

        const wrapper = try allocator.create(vk.DeviceWrapper);
        errdefer allocator.destroy(wrapper);

        wrapper.* = vk.DeviceWrapper.load(
            device_handle,
            instance.wrapper.dispatch.vkGetDeviceProcAddr.?,
        );
        errdefer instance.proxy.destroyDevice(device_handle, null);

        const proxy = vk.DeviceProxy.init(
            device_handle,
            wrapper,
        );

        std.log.debug("Device handle: {any}", .{device_handle});
        std.log.debug("Wrapper pointer: {*}", .{wrapper});
        std.log.debug("Proxy wrapper: {*}", .{proxy.wrapper});

        const graphics_queue = proxy.getDeviceQueue(
            suitable_device.graphics_family,
            0,
        );

        const present_queue = if (suitable_device.graphics_family == suitable_device.present_family)
            graphics_queue
        else
            proxy.getDeviceQueue(
                suitable_device.present_family,
                0,
            );

        std.log.debug("Graphics and present queues retrieved", .{});

        return .{
            .proxy = proxy,
            .wrapper = wrapper,
            .suitable_device = suitable_device,
            .graphics_queue = graphics_queue,
            .present_queue = present_queue,
        };
    }

    fn createQueueInfo(family: u32) vk.DeviceQueueCreateInfo {
        return .{
            .queue_family_index = family,
            .queue_count = 1,
            .p_queue_priorities = &priorities,
            .flags = .{},
        };
    }

    pub fn deinit(self: Device, allocator: std.mem.Allocator) void {
        std.log.debug("Destroying logical device", .{});

        self.proxy.destroyDevice(null);
        allocator.destroy(self.wrapper);

        std.log.info("Logical device destroyed", .{});
    }
};
