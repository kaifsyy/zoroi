const std = @import("std");
const vk = @import("vk");

const vkDevice = @import("../device.zig").Device;
const vkShader = @import("shaders_module.zig").Shader;

pub const Pipeline = struct {
    device: *const vkDevice,

    format: vk.Format,
    layout: vk.PipelineLayout,
    handle: vk.Pipeline,

    pub fn init(device: *const vkDevice, shader: *vkShader, format: vk.Format) !Pipeline {

        const push_constant_range = vk.PushConstantRange{
            .stage_flags = .{
                .vertex = true,
                .fragment = true,
            },
            .offset = 0,
            .size = 32,
        };

        const layout_info = vk.PipelineLayoutCreateInfo{
            .set_layout_count = 0,
            .push_constant_range_count = 0,
            .p_push_constant_ranges = &.{push_constant_range},
        };

        const layout = try device.proxy.createPipelineLayout(
            &layout_info,
            null,
        );

        errdefer device.proxy.destroyPipelineLayout(layout, null);

        const stages = [_]vk.PipelineShaderStageCreateInfo{
            .{
                .stage = .{ .vertex = true },
                .module = shader.vertex,
                .p_name = "main",
            },
            .{
                .stage = .{ .fragment = true },
                .module = shader.fragment,
                .p_name = "main",
            },
        };

        const vertex_input = vk.PipelineVertexInputStateCreateInfo{
            .vertex_binding_description_count = 0,
            .vertex_attribute_description_count = 0,
        };

        const input_assembly = vk.PipelineInputAssemblyStateCreateInfo{
            .topology = .triangle_list,
            .primitive_restart_enable = .false,
        };

        const viewport_state = vk.PipelineViewportStateCreateInfo{
            .viewport_count = 1,
            .scissor_count = 1,
        };

        const rasterization = vk.PipelineRasterizationStateCreateInfo{
            .depth_clamp_enable = .false,
            .rasterizer_discard_enable = .false,
            .polygon_mode = .fill,
            .cull_mode = .{},
            .front_face = .counter_clockwise,
            .depth_bias_enable = .false,
            .line_width = 1.0,
            .depth_bias_constant_factor = 0.0,
            .depth_bias_clamp = 0.0,
            .depth_bias_slope_factor = 0.0,
        };

        const multisampling = vk.PipelineMultisampleStateCreateInfo{
            .rasterization_samples = .{ .@"1" = true },
            .sample_shading_enable = .false,
            .min_sample_shading = 1.0,
            .alpha_to_coverage_enable = .false,
            .alpha_to_one_enable = .false,
        };

        const color_blend_attachment = vk.PipelineColorBlendAttachmentState{
            .src_color_blend_factor = .one,
            .dst_color_blend_factor = .zero,
            .color_blend_op = .add,
            .src_alpha_blend_factor = .one,
            .dst_alpha_blend_factor = .zero,
            .alpha_blend_op = .add,
            .blend_enable = .false,
            .color_write_mask = .{
                .r = true,
                .g = true,
                .b = true,
                .a = true,
            },
        };

        const color_blend_attachments = [_]vk.PipelineColorBlendAttachmentState{
            color_blend_attachment,
        };

        const color_blending = vk.PipelineColorBlendStateCreateInfo{
            .logic_op = .copy,
            .blend_constants = .{ 0.0, 0.0, 0.0, 0.0 },
            .logic_op_enable = .false,
            .attachment_count = 1,
            .p_attachments = &color_blend_attachments,
        };

        const dynamic_states = [_]vk.DynamicState{
            .viewport,
            .scissor,
        };

        const dynamic_state = vk.PipelineDynamicStateCreateInfo{
            .dynamic_state_count = dynamic_states.len,
            .p_dynamic_states = &dynamic_states,
        };

        const rendering_info = vk.PipelineRenderingCreateInfo{
            .view_mask = 0,
            .depth_attachment_format = .undefined,
            .stencil_attachment_format = .undefined,
            .color_attachment_count = 1,
            .p_color_attachment_formats = @ptrCast(&format),
        };

        const pipeline_info = vk.GraphicsPipelineCreateInfo{
            .base_pipeline_handle = .null,
            .base_pipeline_index = -1,
            .stage_count = stages.len,
            .p_stages = &stages,

            .p_vertex_input_state = &vertex_input,
            .p_input_assembly_state = &input_assembly,
            .p_viewport_state = &viewport_state,
            .p_rasterization_state = &rasterization,
            .p_multisample_state = &multisampling,
            .p_color_blend_state = &color_blending,
            .p_dynamic_state = &dynamic_state,

            .layout = layout,
            .render_pass = .null,
            .subpass = 0,

            .p_next = &rendering_info,
        };

        var pipelines: [1]vk.Pipeline = undefined;

        _ = try device.proxy.createGraphicsPipelines(
            .null,
            &.{pipeline_info},
            null,
            &pipelines,
        );

        return .{
            .device = device,
            .format = format,
            .layout = layout,
            .handle = pipelines[0],
        };
    }

    pub fn destroy(self: *Pipeline) void {
        self.device.proxy.destroyPipeline(self.handle, null);
        self.device.proxy.destroyPipelineLayout(self.layout, null);
    }
};
