const std = @import("std");
const platform = @import("platform");
const graphics = @import("graphics");

pub const ZoroiLayer = struct {
    layer: *platform.Layer,
    graphics_surface: graphics.Graphics_Surface,
};

pub const Zoroi = struct {
    platform: platform.Platform = undefined,
    graphics_backend: graphics.Graphics_Backend = undefined,

    const Self = @This();

    pub fn init(self: *Self, allocator: std.mem.Allocator, io: std.Io) !void {
        try self.platform.init(allocator);
        self.graphics_backend =
            try graphics.Graphics_Backend.init(io, allocator, self.platform);
    }

    pub fn createLayer(self: *Self, allocator: std.mem.Allocator, config: platform.LayerConfig) !ZoroiLayer {
        const layer = try self.platform.createLayerObject(allocator, config);
        const graphics_surface = try self.graphics_backend.createSurface(
            self.platform.display.display,
            layer.layer_surface.wl_surface,
            layer.layer_surface.w,
            layer.layer_surface.h,
        );
        errdefer graphics_surface.deinit() catch {};

        return .{
            .graphics_surface = graphics_surface,
            .layer = layer,
        };
    }
};
