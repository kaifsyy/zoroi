const std = @import("std");
const wl = @import("wably");

pub const LayerConfig = @import("layer.zig").LayerConfig;
pub const Layer = @import("layer.zig").Layer;

const Allocator = std.mem.Allocator;

pub const Platform = struct {
    display: wl.Display,
    compositor: wl.WlCompositor,
    layer_shell: ?wl.ZwlrLayerShell = null,

    const Self = @This();

    pub const extensions = [_][*:0]const u8{
        "VK_KHR_surface",
        "VK_KHR_wayland_surface",
    };

    pub fn init(self: *Self, allocator: Allocator) !void {
        self.display = try wl.Display.init(allocator);
        std.log.info("Connected to Wayland display", .{});
        try self.display.discoverGlobals();
        std.log.debug("Wayland globals discovered", .{});

        self.compositor = try wl.WlCompositor.init(self.display);
        std.log.debug("Wayland compositor initialized", .{});

        try self.initLayerShell();
        std.log.info("Wayland layer shell initialized", .{});
    }

    pub fn initLayerShell(self: *Self) !void {
        self.layer_shell = try wl.ZwlrLayerShell.init(
            self.display,
            self.compositor,
        );
    }

    pub fn createLayerObject(self: *Self, allocator: Allocator, config: LayerConfig) !*Layer {
        const layer = try allocator.create(Layer);
        errdefer allocator.destroy(layer);
        layer.layer_surface = try self.layer_shell.?.createLayerSurface(
            config.arg_namespace,
            config.layer,
            null,
        );
        try layer.create(config, &self.display);
        return layer;
    }

    pub fn deinit(self: *Self) void {
        self.display.deinit();
    }
};
