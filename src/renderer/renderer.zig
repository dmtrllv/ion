const std = @import("std");

const Resource = @import("ecs").Resource;
const Schedule = @import("ecs").Schedule;
const Window = @import("platform").Window;

const VulkanContext = @import("vulkan_context.zig").VulkanContext;

const Test = struct {
    value: u8,
};

pub const Renderer = struct {
    allocator: std.mem.Allocator,
    window: *Window,
    context: VulkanContext,

    pub fn init(ctx: anytype) !Renderer {
        var arena = std.heap.ArenaAllocator.init(ctx.allocator());
        defer arena.deinit();

        const window = try ctx.getResource(Window);

        const temp = arena.allocator();

        const allocated = try temp.alloc(Test, 1);

        std.log.debug("{any}", .{allocated});

        _ = try ctx.register(Schedule.Render.main(.{}), render);

        const context = try VulkanContext.init(temp, window.handle);

        return .{
            .allocator = ctx.allocator(),
            .window = try ctx.getResource(Window),
            .context = context,
        };
    }
};

fn render(_: Resource(*Renderer), window: Resource(*Window)) void {
    //std.log.debug("render {any}", .{window});
    _ = window;
}
