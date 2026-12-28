const std = @import("std");

const App = @import("ecs").App;
const Query = @import("ecs").Query;
const Schedule = @import("ecs").Schedule;

const Vec3 = struct {
    x: f32 = 0,
    y: f32 = 0,
    z: f32 = 0,

    pub fn init(x: f32, y: f32, z: f32) Vec3 {
        return .{
            .x = x,
            .y = y,
            .z = z,
        };
    }

    pub fn zero() Vec3 {
        return .{};
    }

    pub fn one() Vec3 {
        return .{
            .x = 1,
            .y = 1,
            .z = 1,
        };
    }

    pub fn format(self: *const Vec3, writer: *std.Io.Writer) std.Io.Writer.Error!void {
        try writer.print("Vec3({d:.3}, {d:.3}, {d:.3})", .{
            self.x,
            self.y,
            self.z,
        });
    }
};

const Transform = struct {
    position: Vec3 = Vec3.zero(),
    rotation: Vec3 = Vec3.zero(),
    scale: Vec3 = Vec3.one(),

    pub fn format(self: *const Transform, writer: *std.Io.Writer) std.Io.Writer.Error!void {
        try writer.writeAll("Transform(\n");
        try writer.print("  position: {f},\n", .{self.position});
        try writer.print("  rotation: {f},\n", .{self.rotation});
        try writer.print("  scale:    {f}\n", .{self.scale});
        try writer.writeAll(")");
    }
};

const Velocity = Vec3;

fn update(query: Query(.{
    *Transform,
    *const Velocity,
})) void {
    var iter = query.iter();

    while (iter.next()) |components| {
        const transform = components[0];
        const velocity = components[1];

        transform.position.x += velocity.x;
        transform.position.y += velocity.y;
        transform.position.z += velocity.z;
    }
}

fn log(query: Query(.{
    *Transform,
    *const Velocity,
})) void {
    var iter = query.iter();

    while (iter.next()) |components| {
        const transform = components[0];
        const velocity = components[1];

        std.log.debug("Transform {f}", .{transform});
        std.log.debug("Velocity {f}", .{velocity});
    }
}

pub fn main(init: std.process.Init) !void {
    std.debug.print("Main started\n", .{});

    const entity_count = 1_000_000;
    const benchmark_iterations = 5;

    var app = App.init(std.heap.page_allocator);
    defer app.deinit();

    std.debug.print("Registering system...\n", .{});
    try app.register(Schedule.Update.main(), update);
    std.debug.print("System registered.\n", .{});

    const creation_start = std.Io.Timestamp.now(init.io, .awake);

    for (0..entity_count) |_| {
        _ = try app.entity(.{
            Transform{},
            Velocity.init(1, 1, 0),
        });
    }

    const creation_elapsed = creation_start.untilNow(init.io, .awake);

    std.debug.print("Creation: {f}\n", .{creation_elapsed});

    try app.executeSchedule(Schedule.Update.main());

    var total_ns: u64 = 0;

    for (0..benchmark_iterations) |i| {
        const start = std.Io.Timestamp.now(init.io, .awake);

        try app.executeSchedule(Schedule.Update.main());

        const elapsed = start.untilNow(init.io, .awake);
        const elapsed_ns: u64 = @intCast(elapsed.toNanoseconds());

        total_ns += elapsed_ns;

        const entities_per_second = @as(f64, @floatFromInt(entity_count)) * std.time.ns_per_s / @as(f64, @floatFromInt(elapsed_ns));

        std.debug.print("Iteration {d}: {f} ({d:.0} entities/sec)\n", .{ i + 1, elapsed, entities_per_second });
    }

    const average_ns = total_ns / benchmark_iterations;
    const average_entities_per_second = @as(f64, @floatFromInt(entity_count)) * std.time.ns_per_s / @as(f64, @floatFromInt(average_ns));

    std.debug.print("\nAverage: {d:.3}ms ({d:.0} entities/sec)\n", .{
        @as(f64, @floatFromInt(average_ns)) / std.time.ns_per_ms,
        average_entities_per_second,
    });
}
