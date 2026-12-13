const std = @import("std");
const vk = @import("vk");

const vkDevice = @import("../device.zig").Device;
const MAX_SHADER_SIZE = 64 * 1024;

pub const Shader = struct {
    io: std.Io,
    device: *const vkDevice,
    vertex: vk.ShaderModule,
    fragment: vk.ShaderModule,

    pub fn init(
        io: std.Io,
        device: *const vkDevice,
        vertex_path: []const u8,
        fragment_path: []const u8,
    ) !Shader {
        var vertex_buffer: [MAX_SHADER_SIZE]u32 = undefined;
        var fragment_buffer: [MAX_SHADER_SIZE]u32 = undefined;

        const vertex_code = try readShaderFile(io, vertex_path, &vertex_buffer);
        const fragment_code = try readShaderFile(io, fragment_path, &fragment_buffer);

        const vertex_module = try device.proxy.createShaderModule(
            &createShaderInfo(vertex_code),
            null,
        );
        errdefer device.proxy.destroyShaderModule(vertex_module, null);

        const fragment_module = try device.proxy.createShaderModule(
            &createShaderInfo(fragment_code),
            null,
        );
        errdefer device.proxy.destroyShaderModule(fragment_module, null);

        return .{
            .io = io,
            .device = device,
            .vertex = vertex_module,
            .fragment = fragment_module,
        };
    }

    pub fn createShaderInfo(code: []const u32) vk.ShaderModuleCreateInfo {
        return vk.ShaderModuleCreateInfo{
            .code_size = code.len * @sizeOf(u32),
            .p_code = code.ptr,
        };
    }

    pub fn readShaderFile(
        io: std.Io,
        path: []const u8,
        buf: []u32,
    ) ![]const u32 {
        const bytes = std.mem.sliceAsBytes(buf);

        const file = try std.Io.Dir.cwd().readFile(
            io,
            path,
            bytes,
        );

        if (file.len == 0)
            return error.EmptyShader;

        if (file.len % @sizeOf(u32) != 0)
            return error.InvalidSpirvSize;

        return buf[0 .. file.len / @sizeOf(u32)];
    }

    pub fn destroy(self: *Shader) void {
        self.device.proxy.destroyShaderModule(self.vertex, null);
        self.device.proxy.destroyShaderModule(self.fragment, null);
    }
};
