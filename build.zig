const std = @import("std");

fn addPlatform(
    b: *std.Build,
    target: std.Build.ResolvedTarget,
    optimize: std.builtin.OptimizeMode,
) *std.Build.Module {
    return switch (target.result.os.tag) {
        .linux => blk: {
            const wayland = b.createModule(.{
                .root_source_file = b.path("src/backend/platform/wayland/wayland.zig"),
                .target = target,
                .optimize = optimize,
            });

            const wably = b.dependency("wably", .{
                .target = target,
                .optimize = optimize,
                .xkbcommon = true,
            }).module("wably");

            wayland.addImport("wably", wably);

            break :blk wayland;
        },

        else => @panic("Unsupported platform"),
    };
}

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const mod = b.addModule("zoroi", .{
        .root_source_file = b.path("src/zoroi.zig"),
        .target = target,
    });

    const exe = b.addExecutable(.{
        .name = "zoroi",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{
                .{ .name = "zoroi", .module = mod },
            },
            .link_libc = true,
        }),
    });

    const vk = b.dependency("vulkan", .{
        .registry = b.dependency("vulkan_headers", .{}).path("registry/vk.xml"),
    }).module("vulkan-zig");

    const vulkan = b.createModule(.{
        .root_source_file = b.path("src/backend/graphics/vulkan/vulkan.zig"),
        .target = target,
        .optimize = optimize,
    });

    const graphics_backend = b.createModule(.{
        .root_source_file = b.path("src/backend/graphics/graphics.zig"),
        .target = target,
        .optimize = optimize,
    });

    const p = addPlatform(b, target, optimize);

    graphics_backend.addImport("platform", p);
    graphics_backend.addImport("vulkan", vulkan);

    vulkan.addImport("platform", p);
    vulkan.addImport("vk", vk);

    mod.addImport("platform", p);
    mod.addImport("graphics", graphics_backend);

    exe.root_module.addImport("platform", p);
    exe.root_module.addImport("vk", vk);

    b.installArtifact(exe);

    const run_step = b.step("run", "Run the app");
    const run_cmd = b.addRunArtifact(exe);
    run_step.dependOn(&run_cmd.step);

    run_cmd.step.dependOn(b.getInstallStep());
    run_cmd.addPassthruArgs();
}
