const std = @import("std");

const Resource = @import("ecs").Resource;
const Schedule = @import("ecs").Schedule;
const Window = @import("platform").Window;

const Instance = @import("instance.zig").Instance;
const Surface = @import("surface.zig").Surface;
const PhysicalDevice = @import("physical_device.zig").PhysicalDevice;
const Device = @import("device.zig").Device;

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

    pub fn init(ctx: anytype) !Renderer {
        var arena = std.heap.ArenaAllocator.init(ctx.allocator());
        defer arena.deinit();

        const window = try ctx.getResource(Window);

        const setup_allocator = arena.allocator();

        var instance = try Instance.init(setup_allocator);
        errdefer instance.deinit();

        var surface = try Surface.init(&instance, window.handle);
        errdefer surface.deinit(&instance);

        const physical_device = try PhysicalDevice.init(setup_allocator, &instance, &surface);

        var device = try Device.init(&instance, &physical_device);
        errdefer device.deinit();

        _ = try ctx.register(Schedule.Render.main(.{}), render);

        return .{
            .allocator = ctx.allocator(),
            .window = try ctx.getResource(Window),
            .instance = instance,
            .surface = surface,
            .physical_device = physical_device,
            .device = device,
        };
    }

    pub fn deinit(self: *Renderer) void {
        self.device.deinit();
        self.surface.deinit(&self.instance);
        self.instance.deinit();
    }
};

fn render(_: Resource(*Renderer), window: Resource(*Window)) void {
    //std.log.debug("render {any}", .{window});
    _ = window;
}
