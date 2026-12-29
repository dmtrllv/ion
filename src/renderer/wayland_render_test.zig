//const std = @import("std");
//const glfw = @import("zglfw");
//const vk = @import("vulkan");

//const Platform = @import("ecs").Platform;
//const PlatformConfig = @import("ecs").PlatformConfig;
//const Schedule = @import("ecs").Schedule;

//const ThreadPool = @import("thread_pool.zig").ThreadPool;
//const Input = @import("input.zig").Input;
//const ExecutionGraph = @import("execution_graph.zig").ExecutionGraph;
//const Time = @import("time.zig").Time;

//pub const GlfwPlatform = struct {
//    pub const GlfwConfig = struct {
//        threads: ?usize = null,

//        fn defaultThreadCount() usize {
//            return @max(1, (std.Thread.getCpuCount() catch 4) - 1);
//        }
//    };

//    pub const Config = PlatformConfig(GlfwConfig);

//    window: ?*glfw.Window,
//    input: *Input,
//    threadPool: ThreadPool,
//    vulkan: Vulkan,

//    var _recording_buffer: ?*Input.KeyboardBuffer = null;

//    fn errorCallback(code: c_int, description: ?[*:0]const u8) callconv(.c) void {
//        if (description) |message| {
//            std.debug.print("GLFW error {}: {s}\n", .{ code, message });
//        } else {
//            std.debug.print("GLFW error {}: (no description)\n", .{code});
//        }
//    }

//    pub fn init(app: anytype, config: ?Config) !GlfwPlatform {
//        _ = glfw.setErrorCallback(errorCallback);
//        try glfw.init();
//        errdefer glfw.terminate();

//        glfw.windowHint(.client_api, .no_api);

//        std.debug.print("GLFW initialized\n", .{});
//        std.debug.print("GLFW platform: {}\n", .{glfw.getPlatform()});

//        var window: ?*glfw.Window = null;

//        const platform_config = config orelse Config{};
//        const glfw_config = platform_config.implementation;

//        if (platform_config.window) |win_config| {
//            if (win_config.fullscreen) {
//                const monitor = glfw.Monitor.getPrimary() orelse
//                    return error.NoPrimaryMonitor;

//                const mode = try monitor.getVideoMode();

//                glfw.windowHint(.decorated, false);

//                window = try glfw.Window.create(
//                    mode.width,
//                    mode.height,
//                    win_config.title,
//                    null,
//                    null,
//                );
//            } else {
//                window = try glfw.Window.create(
//                    win_config.width,
//                    win_config.height,
//                    win_config.title,
//                    null,
//                    null,
//                );
//            }
//        }

//        const w = window orelse return error.WindowRequired;
//        errdefer w.destroy();

//        std.debug.print("Window created\n", .{});

//        w.show();
//        w.focus();
//        _ = w.setKeyCallback(keyCallback);

//        const vulkan = try Vulkan.init(w);
//        errdefer {
//            var v = vulkan;
//            v.deinit();
//        }

//        const threads = glfw_config.threads orelse
//            GlfwConfig.defaultThreadCount();

//        _ = try app.register(Schedule.Start.pre(.{}), Time.start);
//        _ = try app.register(Schedule.Update.pre(.{}), Time.update);

//        const input = try app.registerResource(Input);

//        var thread_pool = try ThreadPool.init(
//            app.ioContext(),
//            app.allocator(),
//            threads,
//        );
//        errdefer thread_pool.deinit();

//        return .{
//            .window = window,
//            .input = input,
//            .threadPool = thread_pool,
//            .vulkan = vulkan,
//        };
//    }

//    pub fn deinit(self: *GlfwPlatform) void {
//        self.threadPool.deinit();
//        self.vulkan.deinit();

//        if (self.window) |w| {
//            w.destroy();
//        }

//        GlfwPlatform._recording_buffer = null;
//        glfw.terminate();
//    }

//    fn keyCallback(
//        _: *glfw.Window,
//        key: glfw.Key,
//        _: c_int,
//        action: glfw.Action,
//        _: glfw.Mods,
//    ) callconv(.c) void {
//        const key_code = @backingInt(key);

//        if (key_code < 0 or key_code >= 256)
//            return;

//        const buffer = GlfwPlatform._recording_buffer orelse return;

//        switch (action) {
//            .press => buffer[@intCast(key_code)] = true,
//            .release => buffer[@intCast(key_code)] = false,
//            .repeat => {},
//        }
//    }

//    pub fn run(self: *GlfwPlatform, app: anytype) !void {
//        std.debug.print("Entering run\n", .{});

//        var graph = try ExecutionGraph.init(app);
//        std.debug.print("Execution graph initialized\n", .{});

//        const allocator = app.allocator();

//        try graph.execute(.Init, .Pre, &self.threadPool, allocator);
//        try graph.execute(.Init, .Main, &self.threadPool, allocator);
//        try graph.execute(.Init, .Post, &self.threadPool, allocator);

//        std.debug.print("Initialization schedules executed\n", .{});

//        const window = self.window orelse return;

//        std.debug.print("Entering event loop\n", .{});

//        while (!window.shouldClose()) {
//            GlfwPlatform._recording_buffer = self.input.swap();
//            glfw.pollEvents();

//            try graph.execute(.Update, .Pre, &self.threadPool, allocator);
//            try graph.execute(.Update, .Main, &self.threadPool, allocator);
//            try graph.execute(.Update, .Post, &self.threadPool, allocator);

//            try graph.execute(.Render, .Pre, &self.threadPool, allocator);
//            try graph.execute(.Render, .Main, &self.threadPool, allocator);
//            try graph.execute(.Render, .Post, &self.threadPool, allocator);

//            try self.vulkan.draw();
//        }

//        try graph.execute(.Stop, .Pre, &self.threadPool, allocator);
//        try graph.execute(.Stop, .Main, &self.threadPool, allocator);
//        try graph.execute(.Stop, .Post, &self.threadPool, allocator);
//    }
//};

//extern "vulkan" fn vkGetInstanceProcAddr(
//    instance: ?vk.Instance,
//    procname: [*:0]const u8,
//) vk.PfnVoidFunction;

//fn getInstanceProcAddr(
//    instance: ?vk.Instance,
//    procname: [*:0]const u8,
//) vk.PfnVoidFunction {
//    return vkGetInstanceProcAddr(instance, procname);
//}

//pub const Vulkan = struct {
//    allocator: std.mem.Allocator,

//    instance: vk.Instance,
//    surface: vk.SurfaceKHR,
//    vki: vk.InstanceWrapper,

//    physical_device: vk.PhysicalDevice,
//    device: vk.Device,
//    vkd: vk.DeviceWrapper,

//    queue: vk.Queue,
//    queue_family: u32,

//    swapchain: vk.SwapchainKHR,
//    images: []vk.Image,
//    image_views: []vk.ImageView,

//    render_pass: vk.RenderPass,
//    framebuffers: []vk.Framebuffer,

//    command_pool: vk.CommandPool,
//    command_buffers: []vk.CommandBuffer,

//    image_available: vk.Semaphore,
//    render_finished: vk.Semaphore,
//    in_flight: vk.Fence,

//    format: vk.Format,
//    extent: vk.Extent2D,

//    pub fn init(window: *glfw.Window) !Vulkan {
//        const allocator = std.heap.page_allocator;

//        if (!glfw.isVulkanSupported())
//            return error.VulkanUnavailable;

//        const extensions = try glfw.getRequiredInstanceExtensions();

//        const vkb = vk.BaseWrapper.load(getInstanceProcAddr);

//        const app_info = vk.ApplicationInfo{
//            .p_application_name = "Ion",
//            .application_version = 1,
//            .p_engine_name = "Ion",
//            .engine_version = 1,
//            .api_version = @bitCast(vk.API_VERSION_1_0),
//        };

//        const create_info = vk.InstanceCreateInfo{
//            .p_application_info = &app_info,
//            .enabled_extension_count = @intCast(extensions.len),
//            .pp_enabled_extension_names = extensions.ptr,
//        };

//        const instance = try vkb.createInstance(&create_info, null);

//        const vki = vk.InstanceWrapper.load(
//            instance,
//            getInstanceProcAddr,
//        );
//        errdefer vki.destroyInstance(instance, null);

//        var surface: vk.SurfaceKHR = undefined;

//        try glfw.createWindowSurface(
//            instance,
//            window,
//            null,
//            &surface,
//        );

//        errdefer vki.destroySurfaceKHR(instance, surface, null);

//        var physical_device_count: u32 = 0;

//        _ = try vki.enumeratePhysicalDevices(
//            instance,
//            &physical_device_count,
//            null,
//        );

//        if (physical_device_count == 0)
//            return error.NoPhysicalDevices;

//        const physical_devices = try allocator.alloc(
//            vk.PhysicalDevice,
//            physical_device_count,
//        );

//        _ = try vki.enumeratePhysicalDevices(
//            instance,
//            &physical_device_count,
//            physical_devices.ptr,
//        );
//        defer allocator.free(physical_devices);

//        var selected_device: ?vk.PhysicalDevice = null;
//        var selected_queue_family: ?u32 = null;

//        for (physical_devices) |physical_device| {
//            var queue_family_count: u32 = 0;

//            vki.getPhysicalDeviceQueueFamilyProperties(
//                physical_device,
//                &queue_family_count,
//                null,
//            );

//            const queue_families = try allocator.alloc(
//                vk.QueueFamilyProperties,
//                queue_family_count,
//            );

//            vki.getPhysicalDeviceQueueFamilyProperties(
//                physical_device,
//                &queue_family_count,
//                queue_families.ptr,
//            );
//            defer allocator.free(queue_families);

//            for (queue_families, 0..) |queue_family, i| {
//                if (queue_family.queue_count == 0)
//                    continue;

//                if (!queue_family.queue_flags.graphics)
//                    continue;

//                const present_support = try vki.getPhysicalDeviceSurfaceSupportKHR(
//                    physical_device,
//                    @intCast(i),
//                    surface,
//                );

//                if (present_support != .false) {
//                    selected_device = physical_device;
//                    selected_queue_family = @intCast(i);
//                    break;
//                }
//            }

//            if (selected_device != null)
//                break;
//        }

//        const physical_device = selected_device orelse
//            return error.NoSuitablePhysicalDevice;

//        const queue_family = selected_queue_family orelse
//            return error.NoGraphicsPresentQueue;

//        const priorities = [_]f32{1.0};

//        const queue_create_info = vk.DeviceQueueCreateInfo{
//            .queue_family_index = queue_family,
//            .queue_count = 1,
//            .p_queue_priorities = &priorities,
//        };

//        const device_extensions = [_][*:0]const u8{"VK_KHR_swapchain"};

//        const device_create_info = vk.DeviceCreateInfo{
//            .queue_create_info_count = 1,
//            .p_queue_create_infos = @ptrCast(&queue_create_info),
//            .enabled_extension_count = 1,
//            .pp_enabled_extension_names = &device_extensions,
//        };

//        const device = try vki.createDevice(physical_device, &device_create_info, null);

//        const vkd = vk.DeviceWrapper.load(
//            device,
//            vki.dispatch.vkGetDeviceProcAddr.?,
//        );

//        errdefer vkd.destroyDevice(device, null);

//        //var queue: vk.Queue = undefined;
//        const queue = vkd.getDeviceQueue(device, queue_family, 0);

//        const capabilities = try vki.getPhysicalDeviceSurfaceCapabilitiesKHR(
//            physical_device,
//            surface,
//        );

//        var format_count: u32 = 0;

//        _ = try vki.getPhysicalDeviceSurfaceFormatsKHR(
//            physical_device,
//            surface,
//            &format_count,
//            null,
//        );

//        const formats = try allocator.alloc(vk.SurfaceFormatKHR, format_count);

//        _ = try vki.getPhysicalDeviceSurfaceFormatsKHR(
//            physical_device,
//            surface,
//            &format_count,
//            formats.ptr,
//        );
//        defer allocator.free(formats);

//        if (formats.len == 0)
//            return error.NoSurfaceFormats;

//        var surface_format = formats[0];

//        for (formats) |candidate| {
//            if (candidate.format == .b8g8r8a8_srgb and
//                candidate.color_space == .srgb_nonlinear_khr)
//            {
//                surface_format = candidate;
//                break;
//            }
//        }

//        var extent = capabilities.current_extent;

//        if (extent.width == std.math.maxInt(u32)) {
//            const framebuffer_size = window.getFramebufferSize();

//            extent.width = @intCast(@max(1, framebuffer_size[0]));
//            extent.height = @intCast(@max(1, framebuffer_size[1]));

//            extent.width = @min(
//                @max(extent.width, capabilities.min_image_extent.width),
//                capabilities.max_image_extent.width,
//            );

//            extent.height = @min(
//                @max(extent.height, capabilities.min_image_extent.height),
//                capabilities.max_image_extent.height,
//            );
//        }

//        var image_count = capabilities.min_image_count + 1;

//        if (capabilities.max_image_count > 0) {
//            image_count = @min(image_count, capabilities.max_image_count);
//        }

//        const swapchainInfo = vk.SwapchainCreateInfoKHR{
//            .surface = surface,
//            .min_image_count = image_count,
//            .image_format = surface_format.format,
//            .image_color_space = surface_format.color_space,
//            .image_extent = extent,
//            .image_array_layers = 1,
//            .image_usage = .{
//                .color_attachment = true,
//            },
//            .image_sharing_mode = .exclusive,
//            .pre_transform = capabilities.current_transform,
//            .composite_alpha = .{ .opaque_khr = true },
//            .present_mode = .fifo_khr,
//            .clipped = @fromBackingInt(@intCast(1)),
//        };

//        const swapchain = try vkd.createSwapchainKHR(device, &swapchainInfo, null);

//        errdefer vkd.destroySwapchainKHR(device, swapchain, null);

//        _ = try vkd.getSwapchainImagesKHR(
//            device,
//            swapchain,
//            &image_count,
//            null,
//        );

//        const images = try allocator.alloc(vk.Image, image_count);

//        _ = try vkd.getSwapchainImagesKHR(
//            device,
//            swapchain,
//            &image_count,
//            images.ptr,
//        );

//        const image_views = try allocator.alloc(vk.ImageView, images.len);

//        for (images, 0..) |image, i| {
//            const t = vk.ImageViewCreateInfo{
//                .image = image,
//                .view_type = .@"2d",
//                .format = surface_format.format,
//                .components = .{
//                    .r = .identity,
//                    .g = .identity,
//                    .b = .identity,
//                    .a = .identity,
//                },
//                .subresource_range = .{
//                    .aspect_mask = .{
//                        .color = true,
//                    },
//                    .base_mip_level = 0,
//                    .level_count = 1,
//                    .base_array_layer = 0,
//                    .layer_count = 1,
//                },
//            };
//            image_views[i] = try vkd.createImageView(device, &t, null);
//        }

//        const attachment = vk.AttachmentDescription{
//            .format = surface_format.format,
//            .samples = .{ .@"1" = true },
//            .load_op = .clear,
//            .store_op = .store,
//            .stencil_load_op = .dont_care,
//            .stencil_store_op = .dont_care,
//            .initial_layout = .undefined,
//            .final_layout = .present_src_khr,
//        };

//        const color_reference = vk.AttachmentReference{
//            .attachment = 0,
//            .layout = .color_attachment_optimal,
//        };

//        const subpass = vk.SubpassDescription{
//            .pipeline_bind_point = .graphics,
//            .color_attachment_count = 1,
//            .p_color_attachments = @ptrCast(&color_reference),
//        };

//        const dependency = vk.SubpassDependency{
//            .src_subpass = vk.SUBPASS_EXTERNAL,
//            .dst_subpass = 0,
//            .src_stage_mask = .{
//                .color_attachment_output = true,
//            },
//            .dst_stage_mask = .{
//                .color_attachment_output = true,
//            },
//            .dst_access_mask = .{
//                .color_attachment_write = true,
//            },
//        };

//        const render_pass_create_info = vk.RenderPassCreateInfo{
//            .attachment_count = 1,
//            .p_attachments = @ptrCast(&attachment),
//            .subpass_count = 1,
//            .p_subpasses = @ptrCast(&subpass),
//            .dependency_count = 1,
//            .p_dependencies = @ptrCast(&dependency),
//        };

//        const render_pass = try vkd.createRenderPass(
//            device,
//            &render_pass_create_info,
//            null,
//        );

//        const framebuffers = try allocator.alloc(vk.Framebuffer, images.len);

//        for (image_views, 0..) |view, i| {
//            const framebuffer_create_info = vk.FramebufferCreateInfo{
//                .render_pass = render_pass,
//                .attachment_count = 1,
//                .p_attachments = @ptrCast(&view),
//                .width = extent.width,
//                .height = extent.height,
//                .layers = 1,
//            };

//            framebuffers[i] = try vkd.createFramebuffer(
//                device,
//                &framebuffer_create_info,
//                null,
//            );
//        }

//        const command_pool_create_info = vk.CommandPoolCreateInfo{
//            .flags = .{
//                .reset_command_buffer = true,
//            },
//            .queue_family_index = queue_family,
//        };

//        const command_pool = try vkd.createCommandPool(
//            device,
//            &command_pool_create_info,
//            null,
//        );

//        const command_buffers = try allocator.alloc(
//            vk.CommandBuffer,
//            images.len,
//        );

//        const command_buffer_allocate_info = vk.CommandBufferAllocateInfo{
//            .command_pool = command_pool,
//            .level = .primary,
//            .command_buffer_count = @intCast(command_buffers.len),
//        };

//        try vkd.allocateCommandBuffers(
//            device,
//            &command_buffer_allocate_info,
//            command_buffers.ptr,
//        );

//        for (command_buffers, 0..) |command_buffer, i| {
//            const command_buffer_begin_info = vk.CommandBufferBeginInfo{
//                .flags = .{
//                    .simultaneous_use = true,
//                },
//            };

//            try vkd.beginCommandBuffer(
//                command_buffer,
//                &command_buffer_begin_info,
//            );

//            const clear_values = [_]vk.ClearValue{
//                .{
//                    .color = .{
//                        .float_32 = .{ 0.02, 0.02, 0.02, 1.0 },
//                    },
//                },
//            };

//            const render_pass_begin_info = vk.RenderPassBeginInfo{
//                .render_pass = render_pass,
//                .framebuffer = framebuffers[i],
//                .render_area = .{
//                    .offset = .{
//                        .x = 0,
//                        .y = 0,
//                    },
//                    .extent = extent,
//                },
//                .clear_value_count = 1,
//                .p_clear_values = @ptrCast(&clear_values),
//            };

//            vkd.cmdBeginRenderPass(
//                command_buffer,
//                &render_pass_begin_info,
//                .@"inline",
//            );

//            vkd.cmdEndRenderPass(command_buffer);

//            try vkd.endCommandBuffer(command_buffer);
//        }

//        const semaphore_info = vk.SemaphoreCreateInfo{};

//        const image_available = try vkd.createSemaphore(
//            device,
//            &semaphore_info,
//            null,
//        );

//        const render_finished = try vkd.createSemaphore(
//            device,
//            &semaphore_info,
//            null,
//        );

//        const fence_info = vk.FenceCreateInfo{
//            .flags = .{
//                .signaled = true,
//            },
//        };

//        const in_flight = try vkd.createFence(
//            device,
//            &fence_info,
//            null,
//        );

//        return .{
//            .allocator = allocator,
//            .instance = instance,
//            .surface = surface,
//            .vki = vki,
//            .physical_device = physical_device,
//            .device = device,
//            .vkd = vkd,
//            .queue = queue,
//            .queue_family = queue_family,
//            .swapchain = swapchain,
//            .images = images,
//            .image_views = image_views,
//            .render_pass = render_pass,
//            .framebuffers = framebuffers,
//            .command_pool = command_pool,
//            .command_buffers = command_buffers,
//            .image_available = image_available,
//            .render_finished = render_finished,
//            .in_flight = in_flight,
//            .format = surface_format.format,
//            .extent = extent,
//        };
//    }

//    pub fn draw(self: *Vulkan) !void {
//        _ = try self.vkd.waitForFences(
//            self.device,
//            &.{self.in_flight},
//            .true,
//            std.math.maxInt(u64),
//        );

//        const image_index = try self.vkd.acquireNextImageKHR(
//            self.device,
//            self.swapchain,
//            std.math.maxInt(u64),
//            self.image_available,
//            .null,
//        );

//        _ = try self.vkd.resetFences(
//            self.device,
//            &.{self.in_flight},
//        );

//        const wait_stages = [_]vk.PipelineStageFlags{
//            .{
//                .color_attachment_output = true,
//            },
//        };

//        const command_buffer = self.command_buffers[image_index.image_index];

//        const submit_info = vk.SubmitInfo{
//            .wait_semaphore_count = 1,
//            .p_wait_semaphores = @ptrCast(&self.image_available),
//            .p_wait_dst_stage_mask = @ptrCast(&wait_stages),
//            .command_buffer_count = 1,
//            .p_command_buffers = @ptrCast(&command_buffer),
//            .signal_semaphore_count = 1,
//            .p_signal_semaphores = @ptrCast(&self.render_finished),
//        };

//        try self.vkd.queueSubmit(
//            self.queue,
//            &.{submit_info},
//            self.in_flight,
//        );

//        const present_info = vk.PresentInfoKHR{
//            .wait_semaphore_count = 1,
//            .p_wait_semaphores = @ptrCast(&self.render_finished),
//            .swapchain_count = 1,
//            .p_swapchains = @ptrCast(&self.swapchain),
//            .p_image_indices = @ptrCast(&image_index.image_index),
//        };

//        _ = try self.vkd.queuePresentKHR(
//            self.queue,
//            &present_info,
//        );
//    }

//    pub fn deinit(self: *Vulkan) void {
//        self.vkd.deviceWaitIdle(self.device) catch {};

//        self.vkd.destroyFence(self.device, self.in_flight, null);
//        self.vkd.destroySemaphore(self.device, self.render_finished, null);
//        self.vkd.destroySemaphore(self.device, self.image_available, null);

//        self.vkd.freeCommandBuffers(
//            self.device,
//            self.command_pool,
//            self.command_buffers,
//        );

//        self.vkd.destroyCommandPool(self.device, self.command_pool, null);

//        for (self.framebuffers) |framebuffer| {
//            self.vkd.destroyFramebuffer(self.device, framebuffer, null);
//        }

//        self.vkd.destroyRenderPass(self.device, self.render_pass, null);

//        for (self.image_views) |image_view| {
//            self.vkd.destroyImageView(self.device, image_view, null);
//        }

//        self.vkd.destroySwapchainKHR(self.device, self.swapchain, null);

//        self.allocator.free(self.command_buffers);
//        self.allocator.free(self.framebuffers);
//        self.allocator.free(self.image_views);
//        self.allocator.free(self.images);

//        self.vkd.destroyDevice(self.device, null);

//        self.vki.destroySurfaceKHR(self.instance, self.surface, null);
//        self.vki.destroyInstance(self.instance, null);
//    }
//};
