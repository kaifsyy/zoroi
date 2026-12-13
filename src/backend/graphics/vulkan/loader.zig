const std = @import("std");
const vk = @import("vk");

pub const Loader = struct {
    lib: std.DynLib,
    base: vk.BaseWrapper,

    pub fn init() !Loader {
        std.log.info("Loading Vulkan loader", .{});

        var lib = std.DynLib.open("libvulkan.so.1") catch blk: {
            std.log.debug("libvulkan.so.1 not found, trying libvulkan.so", .{});
            break :blk try std.DynLib.open("libvulkan.so");
        };

        std.log.debug("Vulkan loader library opened", .{});

        errdefer lib.close();

        const get_instance_proc_addr =
            lib.lookup(
                vk.PfnGetInstanceProcAddr,
                "vkGetInstanceProcAddr",
            ) orelse return error.MissingVulkanLoaderSymbol;

        const base = vk.BaseWrapper.load(get_instance_proc_addr);
        std.log.info("Vulkan loader initialized", .{});

        return .{
            .lib = lib,
            .base = base,
        };
    }

    pub fn deinit(self: *Loader) void {
        std.log.debug("Closing Vulkan loader", .{});
        self.lib.close();
    }
};
