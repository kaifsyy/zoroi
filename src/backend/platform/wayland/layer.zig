const std = @import("std");
const wl = @import("wably");

pub const LayerConfig = struct {
    arg_namespace: [:0]const u8 = "zoroi",
    width: u32 = 0,
    height: u32 = 0,
    anchors: wl.layer_surface.Anchors = .{},
    layer: wl.layer_surface.Layer = .top,
    keyboard_interactivity: wl.layer_surface.KeyboardInteractivy = .none,
};

pub const Layer = struct {
    layer_surface: wl.ZwlrLayerSurface,

    const Self = @This();

    pub fn create(self: *Self, config: LayerConfig, display: *wl.Display) !void {
        try self.layer_surface.init(
            display,
            config.width,
            config.height,
            config.anchors,
        );
        self.layer_surface.setKeyboardInteractivity(config.keyboard_interactivity);
    }

    pub fn setSize(self: *Self, w: u32, h: u32) void {
        self.layer_surface.setSize(w, h);
    }
};
