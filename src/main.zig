const std = @import("std");
const Io = std.Io;

const Console = @import("utils").Console;
const App = @import("ecs").App;
const Query = @import("ecs").Query;

const Transform = struct {};

const Velocity = struct {};

fn update(_: Query(.{ Transform, Velocity })) void {
    // todo
}

pub fn main(init: std.process.Init) !void {
    const console = Console.init(init.io);

    try console.println("Hello!", .{});

    var app = App.init("Test");

    app.register(update);
}
