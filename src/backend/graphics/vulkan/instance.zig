const std = @import("std");
const vk = @import("vk");

const Loader = @import("loader.zig").Loader;

const validation_layers = [_][*:0]const u8{
    "VK_LAYER_KHRONOS_validation",
};

pub const Instance = struct {
    wrapper: *vk.InstanceWrapper,
    proxy: vk.InstanceProxy,

    pub fn init(
        allocator: std.mem.Allocator,
        loader: *const Loader,
        extensions: []const [*:0]const u8,
    ) !Instance {
        std.log.info("Creating Vulkan instance", .{});
        std.log.debug("Requested Vulkan API version: 1.3", .{});
        std.log.debug("Enabling {d} instance extensions", .{extensions.len});

        const handle = try loader.base.createInstance(&.{
            .p_application_info = &.{
                .p_application_name = "zoroi",
                .application_version = 1,
                .p_engine_name = "ZoroiEngine",
                .engine_version = 1,
                .api_version = vk.API_VERSION_1_3.toU32(),
            },
            .enabled_layer_count = @intCast(validation_layers.len),
            .pp_enabled_layer_names = validation_layers[0..].ptr,
            .enabled_extension_count = @intCast(extensions.len),
            .pp_enabled_extension_names = extensions.ptr,
        }, null);

        const wrapper = try allocator.create(vk.InstanceWrapper);
        errdefer allocator.destroy(wrapper);

        wrapper.* = vk.InstanceWrapper.load(
            handle,
            loader.base.dispatch.vkGetInstanceProcAddr.?,
        );

        const proxy = vk.InstanceProxy.init(handle, wrapper);
        std.log.info("Vulkan instance created successfully", .{});

        return .{
            .wrapper = wrapper,
            .proxy = proxy,
        };
    }

    pub fn deinit(self: *Instance, allocator: std.mem.Allocator) void {
        std.log.debug("Destroying Vulkan instance", .{});

        self.proxy.destroyInstance(null);
        allocator.destroy(self.wrapper);

        std.log.info("Vulkan instance destroyed", .{});
    }
};
