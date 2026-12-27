const std = @import("std");
const Io = std.Io;

const App = @import("ecs").App;
const Query = @import("ecs").Query;
const Schedule = @import("ecs").Schedule;

const Vec3 = struct {
    x: f32,
    y: f32,
    z: f32,
};

const Transform = struct {
    position: Vec3,
    rotation: Vec3,
    scale: Vec3,
};

const Velocity = struct {};

fn update_velocity(_: Query(.{ *Transform, *const Velocity })) void {}

pub fn main() !void {
    var app = App.init(std.heap.page_allocator);
    defer app.deinit();

    try app.register(Schedule.Update.main(), update_velocity);
}
