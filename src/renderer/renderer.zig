const std = @import("std");
const vk = @import("vulkan");

const Resource = @import("ecs").Resource;
const Schedule = @import("ecs").Schedule;
const Window = @import("platform").Window;

const Instance = @import("instance.zig").Instance;
const Surface = @import("surface.zig").Surface;
const PhysicalDevice = @import("physical_device.zig").PhysicalDevice;
const Device = @import("device.zig").Device;
const Swapchain = @import("swapchain.zig").Swapchain;
const FrameContext = @import("frame.zig").FrameContext;

const Test = struct {
    value: u8,
};

pub const Renderer = struct {
    allocator: std.mem.Allocator,
    window: *Window,
    instance: Instance,
    surface: Surface,
    physical_device: PhysicalDevice,
    device: Device,
    swapchain: Swapchain,
    render_pass: vk.RenderPass,
    command_pool: vk.CommandPool,
    frames: [2]FrameContext,
    current_frame: usize,

    pub fn init(ctx: anytype) !Renderer {
        var arena = std.heap.ArenaAllocator.init(ctx.allocator());
        defer arena.deinit();

        const setup_allocator = arena.allocator();
        const renderer_allocator = ctx.allocator();

        const window = try ctx.getResource(Window);

        var instance = try Instance.init(setup_allocator);
        errdefer instance.deinit();

        var surface = try Surface.init(&instance, window.handle);
        errdefer surface.deinit(&instance);

        var physical_device = try PhysicalDevice.init(setup_allocator, &instance, &surface);

        var device = try Device.init(&instance, &physical_device);
        errdefer device.deinit();

        _ = try ctx.register(Schedule.Render.main(.{}), render);

        var swapchain = try Swapchain.init(setup_allocator, ctx.allocator(), &instance, &physical_device, &device, &surface, window.handle);
        errdefer swapchain.deinit(renderer_allocator, &device);

        const command_pool_create_info = vk.CommandPoolCreateInfo{
            .flags = .{
                .reset_command_buffer = true,
            },
            .queue_family_index = physical_device.queue_family,
        };

        var command_pool = try device.wrapper.createCommandPool(device.handle, &command_pool_create_info, null);
        errdefer device.wrapper.destroyCommandPool(device.handle, command_pool, null);

        var frames: [2]FrameContext = undefined;
        var frame_count: usize = 0;

        errdefer {
            for (frames[0..frame_count]) |*frame| {
                frame.deinit(&device, &command_pool);
            }
        }

        for (&frames) |*frame| {
            frame.* = try FrameContext.init(&device, &command_pool);
            frame_count += 1;
        }

        const render_pass = try createRenderPass(&device, swapchain.format);
        errdefer device.wrapper.destroyRenderPass(device.handle, render_pass, null);

        try swapchain.initFrameBuffers(&device, render_pass);

        return .{
            .allocator = ctx.allocator(),
            .window = try ctx.getResource(Window),
            .instance = instance,
            .surface = surface,
            .physical_device = physical_device,
            .device = device,
            .swapchain = swapchain,
            .render_pass = render_pass,
            .command_pool = command_pool,
            .frames = frames,
            .current_frame = 0,
        };
    }

    fn createRenderPass(device: *Device, surface_format: vk.SurfaceFormatKHR) !vk.RenderPass {
        const attachment = vk.AttachmentDescription{
            .format = surface_format.format,
            .samples = .{ .@"1" = true },
            .load_op = .clear,
            .store_op = .store,
            .stencil_load_op = .dont_care,
            .stencil_store_op = .dont_care,
            .initial_layout = .undefined,
            .final_layout = .present_src_khr,
        };

        const color_reference = vk.AttachmentReference{
            .attachment = 0,
            .layout = .color_attachment_optimal,
        };

        const subpass = vk.SubpassDescription{
            .pipeline_bind_point = .graphics,
            .color_attachment_count = 1,
            .p_color_attachments = @ptrCast(&color_reference),
        };

        const dependency = vk.SubpassDependency{
            .src_subpass = vk.SUBPASS_EXTERNAL,
            .dst_subpass = 0,
            .src_stage_mask = .{
                .color_attachment_output = true,
            },
            .dst_stage_mask = .{
                .color_attachment_output = true,
            },
            .dst_access_mask = .{
                .color_attachment_write = true,
            },
        };

        const render_pass_create_info = vk.RenderPassCreateInfo{
            .attachment_count = 1,
            .p_attachments = @ptrCast(&attachment),
            .subpass_count = 1,
            .p_subpasses = @ptrCast(&subpass),
            .dependency_count = 1,
            .p_dependencies = @ptrCast(&dependency),
        };

        return device.wrapper.createRenderPass(device.handle, &render_pass_create_info, null);
    }

    pub fn deinit(self: *Renderer) void {
        self.swapchain.deinit(self.allocator, &self.device);
        self.device.deinit();
        self.surface.deinit(&self.instance);
        self.instance.deinit();
    }
};

fn render(_: Resource(*Renderer), window: Resource(*Window)) void {
    //std.log.debug("render {any}", .{window});
    _ = window;
}
