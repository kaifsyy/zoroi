const std = @import("std");
const vk = @import("vk");

const vkDevice = @import("device.zig").Device;

pub const Swapchain = struct {
    device: *vkDevice,

    handle: vk.SwapchainKHR,
    images: []vk.Image,
    image_views: []vk.ImageView,

    format: vk.Format,
    extent: vk.Extent2D,

    command_pool: vk.CommandPool,
    command_buffers: []vk.CommandBuffer,

    image_available: vk.Semaphore,
    render_finished: vk.Semaphore,
    in_flight: vk.Fence,

    pub fn init(
        allocator: std.mem.Allocator,
        device: *vkDevice,
        instance: vk.InstanceProxy,
        surface: vk.SurfaceKHR,
        width: u32,
        height: u32,
    ) !Swapchain {
        const capabilities = try instance.getPhysicalDeviceSurfaceCapabilitiesKHR(
            device.suitable_device.physical_device,
            surface,
        );

        const formats = try instance.getPhysicalDeviceSurfaceFormatsAllocKHR(
            device.suitable_device.physical_device,
            surface,
            allocator,
        );

        if (formats.len == 0) return error.NoSurfaceFormats;
        std.log.debug("Surface supports {d} formats", .{formats.len});

        defer allocator.free(formats);

        var image_count = capabilities.min_image_count + 1;

        if (capabilities.max_image_count != 0) {
            image_count = @min(image_count, capabilities.max_image_count);
        }

        const extent = if (capabilities.current_extent.width != std.math.maxInt(u32))
            capabilities.current_extent
        else
            vk.Extent2D{
                .width = @max(
                    capabilities.min_image_extent.width,
                    @min(width, capabilities.max_image_extent.width),
                ),
                .height = @max(
                    capabilities.min_image_extent.height,
                    @min(height, capabilities.max_image_extent.height),
                ),
            };

        std.log.debug(
            "Swapchain configuration: {d}x{d}, {d} images",
            .{ extent.width, extent.height, image_count },
        );

        const format = formats[0];
        std.log.info(
            "Selected surface format: {any}, color space: {any}",
            .{ format.format, format.color_space },
        );

        const info = vk.SwapchainCreateInfoKHR{
            .surface = surface,
            .min_image_count = image_count,
            .image_format = format.format,
            .image_color_space = format.color_space,
            .image_extent = extent,
            .image_array_layers = 1,
            .image_usage = .{ .color_attachment = true },
            .image_sharing_mode = .exclusive,
            .pre_transform = capabilities.current_transform,
            .composite_alpha = .{ .opaque_khr = true },
            .present_mode = .fifo_khr,
            .clipped = .true,
            .old_swapchain = .null,
        };

        const handle = try device.proxy.createSwapchainKHR(
            &info,
            null,
        );
        errdefer device.proxy.destroySwapchainKHR(handle, null);
        std.log.info("Vulkan swapchain created", .{});

        const images = try device.proxy.getSwapchainImagesAllocKHR(
            handle,
            allocator,
        );
        errdefer allocator.free(images);
        std.log.debug("Retrieved {d} swapchain images", .{images.len});

        const command_pool = try createCommandPool(device);
        errdefer device.proxy.destroyCommandPool(command_pool, null);

        const command_buffers = try createCommandBuffers(
            allocator,
            device,
            command_pool,
            @intCast(images.len),
        );
        errdefer {
            device.proxy.freeCommandBuffers(
                command_pool,
                command_buffers,
            );
            allocator.free(command_buffers);
        }
        std.log.debug("Command pool and {d} command buffers created", .{
            command_buffers.len,
        });

        const semaphore_info = vk.SemaphoreCreateInfo{
            .s_type = .semaphore_create_info,
            .p_next = null,
            .flags = .{},
        };

        const fence_info = vk.FenceCreateInfo{
            .s_type = .fence_create_info,
            .p_next = null,
            .flags = .{ .signaled = true },
        };

        const image_available = try device.proxy.createSemaphore(&semaphore_info, null);
        errdefer device.proxy.destroySemaphore(image_available, null);

        const render_finished = try device.proxy.createSemaphore(&semaphore_info, null);
        errdefer device.proxy.destroySemaphore(render_finished, null);

        const in_flight = try device.proxy.createFence(&fence_info, null);
        errdefer device.proxy.destroyFence(in_flight, null);

        std.log.debug("Swapchain synchronization objects created", .{});

        var self = Swapchain{
            .device = device,
            .handle = handle,
            .images = images,
            .image_views = &.{},
            .format = format.format,
            .extent = extent,
            .command_pool = command_pool,
            .command_buffers = command_buffers,
            .image_available = image_available,
            .render_finished = render_finished,
            .in_flight = in_flight,
        };

        try self.createImageViews(allocator);
        return self;
    }

    pub fn beginCommandBuffer(
        self: *Swapchain,
        image_index: u32,
    ) !void {
        const command_buffer = self.command_buffers[image_index];

        const begin_info = vk.CommandBufferBeginInfo{
            .flags = .{
                .one_time_submit = true,
            },
        };

        try self.device.proxy.beginCommandBuffer(
            command_buffer,
            &begin_info,
        );
    }

    pub fn transitionImageLayout(
        self: *Swapchain,
        command_buffer: vk.CommandBuffer,
        image_index: u32,
    ) void {
        const barrier = vk.ImageMemoryBarrier2{
            .src_stage_mask = .{},
            .src_access_mask = .{},
            .dst_stage_mask = .{
                .color_attachment_output = true,
            },
            .dst_access_mask = .{
                .color_attachment_write = true,
            },
            .old_layout = .undefined,
            .new_layout = .color_attachment_optimal,
            .src_queue_family_index = vk.QUEUE_FAMILY_IGNORED,
            .dst_queue_family_index = vk.QUEUE_FAMILY_IGNORED,
            .image = self.images[image_index],
            .subresource_range = .{
                .aspect_mask = .{
                    .color = true,
                },
                .base_mip_level = 0,
                .level_count = 1,
                .base_array_layer = 0,
                .layer_count = 1,
            },
        };

        const dependency_info = vk.DependencyInfo{
            .image_memory_barrier_count = 1,
            .p_image_memory_barriers = @ptrCast(&barrier),
        };

        self.device.proxy.cmdPipelineBarrier2(
            command_buffer,
            &dependency_info,
        );
    }

    pub fn submitAndPresent(
        self: *Swapchain,
        image_index: u32,
    ) !void {
        const command_buffer = self.command_buffers[image_index];

        const wait_info = vk.SemaphoreSubmitInfo{
            .semaphore = self.image_available,
            .value = 0,
            .stage_mask = .{
                .color_attachment_output = true,
            },
            .device_index = 0,
        };

        const command_buffer_info = vk.CommandBufferSubmitInfo{
            .command_buffer = command_buffer,
            .device_mask = 0,
        };

        const signal_info = vk.SemaphoreSubmitInfo{
            .semaphore = self.render_finished,
            .value = 0,
            .stage_mask = .{
                .all_commands = true,
            },
            .device_index = 0,
        };

        const submit_info = vk.SubmitInfo2{
            .wait_semaphore_info_count = 1,
            .p_wait_semaphore_infos = @ptrCast(&wait_info),
            .command_buffer_info_count = 1,
            .p_command_buffer_infos = @ptrCast(&command_buffer_info),
            .signal_semaphore_info_count = 1,
            .p_signal_semaphore_infos = @ptrCast(&signal_info),
        };

        try self.device.proxy.resetFences(&.{self.in_flight});

        try self.device.proxy.queueSubmit2(
            self.device.graphics_queue,
            &.{submit_info},
            self.in_flight,
        );

        const swapchains = [_]vk.SwapchainKHR{self.handle};
        const image_indices = [_]u32{image_index};

        const present_info = vk.PresentInfoKHR{
            .wait_semaphore_count = 1,
            .p_wait_semaphores = @ptrCast(&self.render_finished),
            .swapchain_count = 1,
            .p_swapchains = &swapchains,
            .p_image_indices = &image_indices,
        };

        _ = try self.device.proxy.queuePresentKHR(
            self.device.present_queue,
            &present_info,
        );

        // Temporary: make semaphore reuse safe for this first test.
        try self.device.proxy.deviceWaitIdle();
    }

    pub fn transitionToPresent(
        self: *Swapchain,
        command_buffer: vk.CommandBuffer,
        image_index: u32,
    ) void {
        const barrier = vk.ImageMemoryBarrier2{
            .src_stage_mask = .{
                .color_attachment_output = true,
            },
            .src_access_mask = .{
                .color_attachment_write = true,
            },
            .dst_stage_mask = .{},
            .dst_access_mask = .{},
            .old_layout = .color_attachment_optimal,
            .new_layout = .present_src_khr,
            .src_queue_family_index = vk.QUEUE_FAMILY_IGNORED,
            .dst_queue_family_index = vk.QUEUE_FAMILY_IGNORED,
            .image = self.images[image_index],
            .subresource_range = .{
                .aspect_mask = .{ .color = true },
                .base_mip_level = 0,
                .level_count = 1,
                .base_array_layer = 0,
                .layer_count = 1,
            },
        };

        const dependency_info = vk.DependencyInfo{
            .image_memory_barrier_count = 1,
            .p_image_memory_barriers = @ptrCast(&barrier),
        };

        self.device.proxy.cmdPipelineBarrier2(
            command_buffer,
            &dependency_info,
        );
    }

    pub fn beginRendering(
        self: *Swapchain,
        command_buffer: vk.CommandBuffer,
        image_index: u32,
    ) void {
        const color_attachment = vk.RenderingAttachmentInfo{
            .image_view = self.image_views[image_index],
            .image_layout = .color_attachment_optimal,
            .resolve_mode = .{},
            .resolve_image_layout = .undefined,
            .load_op = .clear,
            .store_op = .store,
            .clear_value = .{
                .color = .{
                    .float_32 = .{
                        0.14,
                        0.16,
                        0.23,
                        1.0,
                    },
                },
            },
        };

        const rendering_info = vk.RenderingInfo{
            .render_area = .{
                .offset = .{
                    .x = 0,
                    .y = 0,
                },
                .extent = self.extent,
            },
            .layer_count = 1,
            .view_mask = 0,
            .color_attachment_count = 1,
            .p_color_attachments = @ptrCast(&color_attachment),
        };

        self.device.proxy.cmdBeginRendering(
            command_buffer,
            &rendering_info,
        );
    }

    pub fn acquireNextImage(
        self: *const Swapchain,
    ) !u32 {
        _ = try self.device.proxy.waitForFences(
            &.{self.in_flight},
            .true,
            std.math.maxInt(u64),
        );

        const result = try self.device.proxy.acquireNextImageKHR(
            self.handle,
            std.math.maxInt(u64),
            self.image_available,
            .null,
        );
        std.log.debug("Acquired swapchain image: {d}", .{result.image_index});
        return result.image_index;
    }

    pub fn createCommandPool(
        device: *vkDevice,
    ) !vk.CommandPool {
        const create_info = vk.CommandPoolCreateInfo{
            .s_type = .command_pool_create_info,
            .p_next = null,
            .flags = .{ .reset_command_buffer = true },
            .queue_family_index = device.suitable_device.graphics_family,
        };

        const handle = try device.proxy.createCommandPool(
            &create_info,
            null,
        );

        return handle;
    }

    pub fn createCommandBuffers(
        allocator: std.mem.Allocator,
        device: *vkDevice,
        command_pool: vk.CommandPool,
        count: u32,
    ) ![]vk.CommandBuffer {
        const handles = try allocator.alloc(vk.CommandBuffer, count);
        errdefer allocator.free(handles);

        const allocate_info = vk.CommandBufferAllocateInfo{
            .s_type = .command_buffer_allocate_info,
            .p_next = null,
            .command_pool = command_pool,
            .level = .primary,
            .command_buffer_count = count,
        };

        try device.proxy.allocateCommandBuffers(
            &allocate_info,
            handles.ptr,
        );

        return handles;
    }

    pub fn createImageViews(
        self: *Swapchain,
        allocator: std.mem.Allocator,
    ) !void {
        const views = try allocator.alloc(
            vk.ImageView,
            self.images.len,
        );

        var created: usize = 0;

        errdefer {
            for (views[0..created]) |view| {
                self.device.proxy.destroyImageView(view, null);
            }

            allocator.free(views);
        }

        for (self.images, 0..) |image, i| {
            const create_info = vk.ImageViewCreateInfo{
                .s_type = .image_view_create_info,
                .p_next = null,
                .flags = .{},
                .image = image,
                .view_type = .@"2d",
                .format = self.format,
                .components = .{
                    .r = .identity,
                    .g = .identity,
                    .b = .identity,
                    .a = .identity,
                },
                .subresource_range = .{
                    .aspect_mask = .{ .color = true },
                    .base_mip_level = 0,
                    .level_count = 1,
                    .base_array_layer = 0,
                    .layer_count = 1,
                },
            };

            views[i] = try self.device.proxy.createImageView(
                &create_info,
                null,
            );

            created += 1;
        }

        self.image_views = views;
    }

    pub fn deinit(
        self: *Swapchain,
        allocator: std.mem.Allocator,
    ) !void {
        std.log.info("Destroying Vulkan swapchain", .{});
        try self.device.proxy.deviceWaitIdle();

        if (self.command_buffers.len != 0) {
            self.device.proxy.freeCommandBuffers(
                self.command_pool,
                self.command_buffers,
            );

            allocator.free(self.command_buffers);
        }

        for (self.image_views) |view| {
            self.device.proxy.destroyImageView(view, null);
        }

        if (self.image_views.len != 0) {
            allocator.free(self.image_views);
        }

        self.device.proxy.destroyFence(self.in_flight, null);
        self.device.proxy.destroySemaphore(self.render_finished, null);
        self.device.proxy.destroySemaphore(self.image_available, null);

        self.device.proxy.destroyCommandPool(self.command_pool, null);

        allocator.free(self.images);

        self.device.proxy.destroySwapchainKHR(self.handle, null);
        std.log.debug("Vulkan swapchain destroyed", .{});
    }
};
