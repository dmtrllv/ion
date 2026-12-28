const std = @import("std");

const createApp = @import("ecs").createApp;
const Query = @import("ecs").Query;
const Resource = @import("ecs").Resource;
const Schedule = @import("ecs").Schedule;
const Vec3 = @import("utils").math.Vec3;
const Vec2 = @import("utils").math.Vec2;

const GlfwPlatform = @import("platform.zig").GlfwPlatform;
const Input = @import("input.zig").Input;

const Transform = struct {
    position: Vec3 = Vec3.zero(),
    rotation: Vec3 = Vec3.zero(),
    scale: Vec3 = Vec3.one(),

    pub fn format(self: *const Transform, writer: *std.Io.Writer) std.Io.Writer.Error!void {
        try writer.writeAll("Transform{\n");
        try writer.print("  position: {f},\n", .{self.position});
        try writer.print("  rotation: {f},\n", .{self.rotation});
        try writer.print("  scale:    {f}\n", .{self.scale});
        try writer.writeAll("}");
    }
};

const Velocity = Vec3;

const Player = struct {
    speed: f32 = 1,
};

fn update_velocity(query: Query(.{ *Transform, *const Velocity })) void {
    var iter = query.iter();

    while (iter.next()) |components| {
        const transform, const velocity = components;

        _ = transform.position.addAssign(velocity);
    }
}

fn update_players(query: Query(.{ *Transform, *const Player }), input: Resource(*const Input)) void {
    var iter = query.iter();

    var velocity = Vec3.zero();

    if (input.isKeyDown('A')) {
        velocity.x -= 1;
    }

    if (input.isKeyDown('D')) {
        velocity.x += 1;
    }

    if (velocity.x == 0) {
        return;
    }

    std.debug.print("\x1B[2J\x1B[H", .{});

    while (iter.next()) |components| {
        var transform = components[0];
        const player = components[1];
        const pos = transform.position.addAssign(&Vec3.scale(velocity, player.speed));

        std.log.debug("player position: {f}", .{pos});
    }
}

pub fn main(_: std.process.Init) !void {
    const config = GlfwPlatform.Config{
        .window = .{
            .title = "Ion Game",
            .fullscreen = true,
        },
    };

    var app = try createApp(GlfwPlatform, config, std.heap.page_allocator);
    defer app.deinit();

    _ = try app.entity(.{ Transform{}, Player{} });

    const velocity_system = try app.register(Schedule.Update.main(.{}), update_velocity);
    _ = try app.register(Schedule.Update.main(.{ .after = .{velocity_system} }), update_players);

    try app.run();
}
