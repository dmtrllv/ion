const std = @import("std");

const Resource = @import("ecs").Resource;
const Schedule = @import("ecs").Schedule;
const Window = @import("platform").Window;

const Test = struct {
    value: u8,
};

pub const Renderer = struct {
    allocator: std.mem.Allocator,
    window: *Window,

    pub fn init(ctx: anytype) !Renderer {
        var arena = std.heap.ArenaAllocator.init(ctx.allocator());
        defer arena.deinit();

        const temp = arena.allocator();

        const allocated = try temp.alloc(Test, 1);

        std.log.debug("{any}", .{allocated});

        _ = try ctx.register(Schedule.Render.main(.{}), render);

        return .{
            .allocator = ctx.allocator(),
            .window = try ctx.getResource(Window),
        };
    }
};

fn render(_: Resource(*Renderer), window: Resource(*Window)) void {
    std.log.debug("render {any}", .{window});
}
