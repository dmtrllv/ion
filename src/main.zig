const std = @import("std");

const createApp = @import("ecs").createApp;
const Query = @import("ecs").Query;
const Resource = @import("ecs").Resource;
const Schedule = @import("ecs").Schedule;
const AppWorld = @import("ecs").AppWorld;

const Vec3 = @import("utils").math.Vec3;
const Vec2 = @import("utils").math.Vec2;

const GlfwPlatform = @import("platform").GlfwPlatform;
const Input = @import("platform").Input;
const Time = @import("platform").Time;

//const Renderer = @import("renderer").Renderer;

const World = AppWorld(GlfwPlatform);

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

fn updateVelocity(query: Query(.{ *Transform, *const Velocity })) void {
    var iter = query.iter();

    while (iter.next()) |components| {
        const transform, const velocity = components;

        _ = transform.position.addAssign(velocity);
    }
}

fn updatePlayers(query: Query(.{ *Transform, *const Player }), input: Resource(*const Input), time: Resource(*const Time)) void {
    var iter = query.iter();

    var velocity = Vec3.zero();

    if (input.isKeyDown('A')) {
        velocity.x -= 1;
    }

    if (input.isKeyDown('D')) {
        velocity.x += 1;
    }

    //const gamepad_count = input.connectedGamepadCount();

    //std.log.debug("gamepads: {any}", .{gamepad_count});

    if (input.isGamepadConnected(0)) {
        const axis = input.getGamepadAxis(0, .left_x);

        if (@abs(axis) > 0.15) {
            velocity.x += axis;
        }
    }

    velocity.x = std.math.clamp(velocity.x, -1.0, 1.0);

    if (velocity.x == 0)
        return;

    const delta = time.deltaSec();

    if (iter.next()) |components| {
        const transform, const player = components;

        const pos = transform.position.addAssign(&Vec3.scale(velocity, player.speed * delta));

        std.log.debug("player position: {f}", .{pos});
    }
}

fn updateSpin(query: Query(.{*Spin})) void {
    var iter = query.iter();

    while (iter.next()) |components| {
        const spin = components[0];
        spin.value += 0.01;
    }
}

fn updateLifetime(query: Query(.{*Lifetime})) void {
    var iter = query.iter();

    while (iter.next()) |components| {
        const lifetime = components[0];
        lifetime.value += 1;
    }
}

//fn benchmark(time: Resource(*const Time)) void {
//    std.log.debug("elapsed {any} ms", .{time.deltaMs()});
//}

fn initWorld(world: Resource(*World)) !void {
    //for (0..4096) |_| {
    _ = try world.spawn(.{
        Transform{},
        Velocity{},
        Player{},
        Spin{},
        Lifetime{},
    });
    std.log.debug("Spawned player", .{});
    //}
}

pub fn main(init: std.process.Init) !void {
    const config = GlfwPlatform.Config{
        .window = .{
            .title = "Ion Game",
            .fullscreen = false,
        },
    };

    var app = try createApp(GlfwPlatform, config, init.io);
    defer app.deinit();

    //_ = try app.initResource(Renderer);

    _ = try app.register(Schedule.Start.pre(.{}), initWorld);

    const velocity_system = try app.register(Schedule.Update.main(.{}), updateVelocity);

    _ = try app.register(Schedule.Update.main(.{ .after = .{velocity_system} }), updatePlayers);
    _ = try app.register(Schedule.Update.main(.{}), updateSpin);
    _ = try app.register(Schedule.Update.main(.{}), updateLifetime);

    //_ = try app.register(Schedule.Update.post(.{}), benchmark);

    try app.run();

    std.log.debug("Stopped!", .{});
}
