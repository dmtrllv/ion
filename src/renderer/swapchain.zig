const std = @import("std");
const vk = @import("vulkan");
const glfw = @import("zglfw");

const Instance = @import("instance.zig").Instance;
const PhysicalDevice = @import("physical_device.zig").PhysicalDevice;
const Device = @import("device.zig").Device;
const Surface = @import("surface.zig").Surface;

pub const Swapchain = struct {
    handle: vk.SwapchainKHR,
    capabilities: vk.SurfaceCapabilitiesKHR,
    extent: vk.Extent2D,
    format: vk.SurfaceFormatKHR,
    images: []vk.Image,
    image_views: []vk.ImageView,
    frame_buffers: []vk.Framebuffer,
    render_finished: []vk.Semaphore,
    framebuffer_count: usize,

    pub fn init(setup_allocator: std.mem.Allocator, allocator: std.mem.Allocator, instance: *const Instance, physical_device: *const PhysicalDevice, device: *const Device, surface: *const Surface, window: *glfw.Window) !Swapchain {
        const capabilities = try instance.wrapper.getPhysicalDeviceSurfaceCapabilitiesKHR(physical_device.handle, surface.handle);

        var format_count: u32 = 0;

        _ = try instance.wrapper.getPhysicalDeviceSurfaceFormatsKHR(physical_device.handle, surface.handle, &format_count, null);

        const formats = try setup_allocator.alloc(vk.SurfaceFormatKHR, format_count);

        _ = try instance.wrapper.getPhysicalDeviceSurfaceFormatsKHR(physical_device.handle, surface.handle, &format_count, formats.ptr);
        defer setup_allocator.free(formats);

        if (formats.len == 0)
            return error.NoSurfaceFormats;

        var surface_format = formats[0];

        for (formats) |candidate| {
            if (candidate.format == .b8g8r8a8_srgb and candidate.color_space == .srgb_nonlinear_khr) {
                surface_format = candidate;
                break;
            }
        }

        var extent = capabilities.current_extent;

        if (extent.width == std.math.maxInt(u32)) {
            const framebuffer_size = window.getFramebufferSize();

            extent.width = @intCast(@max(1, framebuffer_size[0]));
            extent.height = @intCast(@max(1, framebuffer_size[1]));
            extent.width = @min(@max(extent.width, capabilities.min_image_extent.width), capabilities.max_image_extent.width);
            extent.height = @min(@max(extent.height, capabilities.min_image_extent.height), capabilities.max_image_extent.height);
        }

        var image_count = capabilities.min_image_count + 1;

        if (capabilities.max_image_count > 0) {
            image_count = @min(image_count, capabilities.max_image_count);
        }

        const swapchainInfo = vk.SwapchainCreateInfoKHR{
            .surface = surface.handle,
            .min_image_count = image_count,
            .image_format = surface_format.format,
            .image_color_space = surface_format.color_space,
            .image_extent = extent,
            .image_array_layers = 1,
            .image_usage = .{
                .color_attachment = true,
            },
            .image_sharing_mode = .exclusive,
            .pre_transform = capabilities.current_transform,
            .composite_alpha = .{ .opaque_khr = true },
            .present_mode = .fifo_khr,
            .clipped = @fromBackingInt(@intCast(1)),
        };

        const swapchain = try device.wrapper.createSwapchainKHR(device.handle, &swapchainInfo, null);

        errdefer device.wrapper.destroySwapchainKHR(device.handle, swapchain, null);

        _ = try device.wrapper.getSwapchainImagesKHR(device.handle, swapchain, &image_count, null);

        const images = try allocator.alloc(vk.Image, image_count);
        errdefer allocator.free(images);

        _ = try device.wrapper.getSwapchainImagesKHR(device.handle, swapchain, &image_count, images.ptr);

        const resolved_image_count: usize = image_count;
        const resolved_images = images[0..resolved_image_count];

        const image_views = try allocator.alloc(vk.ImageView, resolved_image_count);
        errdefer allocator.free(image_views);

        var image_view_count: usize = 0;
        errdefer {
            for (image_views[0..image_view_count]) |image_view| {
                device.wrapper.destroyImageView(device.handle, image_view, null);
            }
        }

        for (resolved_images, 0..) |image, i| {
            const t = vk.ImageViewCreateInfo{
                .image = image,
                .view_type = .@"2d",
                .format = surface_format.format,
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

            image_views[i] = try device.wrapper.createImageView(device.handle, &t, null);
            image_view_count += 1;
        }

        const frame_buffers = try allocator.alloc(vk.Framebuffer, resolved_image_count);
        errdefer allocator.free(frame_buffers);

        const render_finished = try allocator.alloc(vk.Semaphore, resolved_image_count);
        errdefer allocator.free(render_finished);

        var semaphore_count: usize = 0;
        errdefer {
            for (render_finished[0..semaphore_count]) |semaphore| {
                device.wrapper.destroySemaphore(device.handle, semaphore, null);
            }
        }

        const semaphore_info = vk.SemaphoreCreateInfo{};

        for (render_finished) |*semaphore| {
            semaphore.* = try device.wrapper.createSemaphore(device.handle, &semaphore_info, null);
            semaphore_count += 1;
        }

        return .{
            .capabilities = capabilities,
            .extent = extent,
            .format = surface_format,
            .handle = swapchain,
            .images = resolved_images,
            .image_views = image_views,
            .frame_buffers = frame_buffers,
            .render_finished = render_finished,
            .framebuffer_count = 0,
        };
    }

    pub fn initFrameBuffers(self: *Swapchain, device: *Device, render_pass: vk.RenderPass) !void {
        self.framebuffer_count = 0;
        errdefer {
            for (self.frame_buffers[0..self.framebuffer_count]) |framebuffer| {
                device.wrapper.destroyFramebuffer(device.handle, framebuffer, null);
            }
        }

        for (self.image_views, 0..) |view, i| {
            const framebuffer_create_info = vk.FramebufferCreateInfo{
                .render_pass = render_pass,
                .attachment_count = 1,
                .p_attachments = @ptrCast(&view),
                .width = self.extent.width,
                .height = self.extent.height,
                .layers = 1,
            };

            self.frame_buffers[i] = try device.wrapper.createFramebuffer(device.handle, &framebuffer_create_info, null);
            self.framebuffer_count += 1;
        }
    }

    pub fn deinit(self: *Swapchain, allocator: std.mem.Allocator, device: *const Device) void {
        for (self.frame_buffers) |framebuffer| {
            device.wrapper.destroyFramebuffer(device.handle, framebuffer, null);
        }
        allocator.free(self.frame_buffers);

        for (self.render_finished) |semaphore| {
            device.wrapper.destroySemaphore(device.handle, semaphore, null);
        }
        allocator.free(self.render_finished);

        for (self.image_views) |image_view| {
            device.wrapper.destroyImageView(device.handle, image_view, null);
        }

        device.wrapper.destroySwapchainKHR(device.handle, self.handle, null);

        allocator.free(self.image_views);
        allocator.free(self.images);
    }
};
