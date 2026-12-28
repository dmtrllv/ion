const std = @import("std");

const createApp = @import("ecs").createApp;
const Query = @import("ecs").Query;
const Resource = @import("ecs").Resource;
const Schedule = @import("ecs").Schedule;
const Vec3 = @import("utils").math.Vec3;
const Vec2 = @import("utils").math.Vec2;

const GlfwPlatform = @import("platform").GlfwPlatform;
const Input = @import("platform").Input;
const Time = @import("platform").Time;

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

const Spin = struct {
    value: f32 = 0,
};

const Lifetime = struct {
    value: u64 = 0,
};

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

fn update_players(query: Query(.{ *Transform, *const Player }), input: Resource(*const Input), time: Resource(*const Time)) void {
    var iter = query.iter();

    var velocity = Vec3.zero();

    if (input.isKeyDown('A')) {
        velocity.x -= 1;
    }

    if (input.isKeyDown('D')) {
        velocity.x += 1;
    }

    if (velocity.x == 0)
        return;

    const delta = time.deltaSeconds();

    if (iter.next()) |components| {
        const transform, const player = components;

        const pos = transform.position.addAssign(&Vec3.scale(velocity, player.speed * delta));

        std.log.debug("player position: {f}", .{pos});
    }
}

fn update_spin(query: Query(.{*Spin})) void {
    var iter = query.iter();

    while (iter.next()) |components| {
        const spin = components[0];
        spin.value += 0.01;
    }
}

fn update_lifetime(query: Query(.{*Lifetime})) void {
    var iter = query.iter();

    while (iter.next()) |components| {
        const lifetime = components[0];
        lifetime.value += 1;
    }
}

pub fn main(init: std.process.Init) !void {
    const config = GlfwPlatform.Config{
        .window = .{
            .title = "Ion Game",
            .fullscreen = true,
        },
        //.implementation = .{
        //.threads = 0,
        //},
    };

    var app = try createApp(GlfwPlatform, config, init.io, std.heap.page_allocator);
    defer app.deinit();

    // Create enough entities to span multiple archetype blocks.
    const entity_count = 4096;

    for (0..entity_count) |_| {
        _ = try app.entity(.{
            Transform{},
            Velocity{},
            Player{},
            Spin{},
            Lifetime{},
        });
    }

    // These systems conflict because both mutate Transform.
    const velocity_system = try app.register(
        Schedule.Update.main(.{}),
        update_velocity,
    );

    _ = try app.register(
        Schedule.Update.main(.{ .after = .{velocity_system} }),
        update_players,
    );

    // These systems are independent and should execute concurrently.
    _ = try app.register(
        Schedule.Update.main(.{}),
        update_spin,
    );

    _ = try app.register(
        Schedule.Update.main(.{}),
        update_lifetime,
    );

    try app.run();

    std.log.debug("Stopped!", .{});
}
