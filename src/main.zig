const std = @import("std");

const createApp = @import("ecs").createApp;
const Query = @import("ecs").Query;
const Schedule = @import("ecs").Schedule;
const Vec3 = @import("utils").math.Vec3;

const PlatformConfig = @import("ecs").PlatformConfig;
const GlfwPlatform = @import("platform.zig").GlfwPlatform;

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

fn update(query: Query(.{ *Transform, *const Velocity })) void {
    var iter = query.iter();

    while (iter.next()) |components| {
        const transform = components[0];
        const velocity = components[1];

        _ = transform.position.addAssign(velocity);
    }
}

pub fn main(_: std.process.Init) !void {
    const config = PlatformConfig{
        .window = .{
            .title = "Ion Game",
            .fullscreen = true,
        },
    };

    var app = try createApp(GlfwPlatform, config, std.heap.page_allocator);
    defer app.deinit();

    app.run();
}
