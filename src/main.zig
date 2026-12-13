const std = @import("std");
const Zoroi = @import("zoroi").Zoroi;

pub fn main(init: std.process.Init) !void {
    var zoroi: Zoroi = undefined;
    try zoroi.init(init.gpa, init.io);
    var layer = try zoroi.createLayer(init.gpa, .{
        .width = 200,
        .height = 200,
        .layer = .top,
        .arg_namespace = "zoroi",
        .keyboard_interactivity = .none,
    });

    try zoroi.graphics_backend.vulkan.renderer.render(&layer.graphics_surface.vk_surface_khr);

    while (true) {
        try zoroi.platform.display.dispatch();
    }
}
