const std = @import("std");

const Resource = @import("ecs").Resource;
const Schedule = @import("ecs").Schedule;
const Window = @import("platform").Window;

pub const Renderer = struct {
    window: *Window,

    pub fn init(ctx: anytype) !Renderer {
        _ = try ctx.register(Schedule.Render.main(.{}), Renderer.render);

        return .{ .window = try ctx.getResource(Window) };
    }

    pub fn render(_: Resource(*Renderer), window: Resource(*Window)) void {
        std.log.debug("render {any}", .{window});
    }
};
