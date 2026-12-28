const std = @import("std");
const glfw = @import("zglfw");

const Platform = @import("ecs").Platform;
const PlatformConfig = @import("ecs").PlatformConfig;
const Resource = @import("ecs").Resource;
const App = @import("ecs").App;
const Schedule = @import("ecs").Schedule;

const Input = @import("input.zig").Input;

pub const GlfwPlatform = struct {
    pub const GlfwConfig = struct {
        threads: ?usize = null,

        fn defaultThreadCount() usize {
            return @max(1, (std.Thread.getCpuCount() catch 4) - 1);
        }
    };

    pub const Config = PlatformConfig(GlfwConfig);

    window: ?*glfw.Window,
    input: *Input,
    threadPool: ThreadPool,

    var _recording_buffer: ?*Input.KeyboardBuffer = null;

    pub fn init(app: anytype, config: ?Config) !GlfwPlatform {
        try glfw.init();

        var window: ?*glfw.Window = null;

        const platformConfig = config orelse Config{};
        const glfwConfig = platformConfig.implementation;

        if (platformConfig.window) |winConfig| {
            if (winConfig.fullscreen) {
                const monitor = glfw.Monitor.getPrimary() orelse return error.NoPrimaryMonitor;
                const mode = try monitor.getVideoMode();
                glfw.windowHint(.decorated, false);
                window = try glfw.Window.create(mode.width, mode.height, winConfig.title, null, null);
            } else {
                window = try glfw.Window.create(winConfig.width, winConfig.height, winConfig.title, null, null);
            }
        }

        if (window) |w| {
            _ = w.setKeyCallback(keyCallback);
        }

        const threads = glfwConfig.threads orelse GlfwConfig.defaultThreadCount();

        return .{
            .window = window,
            .input = try app.registerResource(Input),
            .threadPool = try ThreadPool.init(app.allocator(), threads),
        };
    }

    pub fn deinit(self: *GlfwPlatform) void {
        if (self.window) |w| {
            w.destroy();
        }
        GlfwPlatform._recording_buffer = null;
        glfw.terminate();
    }

    fn keyCallback(_: *glfw.Window, key: glfw.Key, _: c_int, action: glfw.Action, _: glfw.Mods) callconv(.c) void {
        const key_code = @backingInt(key);

        if (key_code < 0 or key_code >= 256)
            return;

        const buffer = GlfwPlatform._recording_buffer orelse return;

        switch (action) {
            .press => buffer[@intCast(key_code)] = true,
            .release => buffer[@intCast(key_code)] = false,
            .repeat => {},
        }
    }

    pub fn run(_: *GlfwPlatform, _: anytype) void {
        // TODO: create the execution graph
        //const window = self.window orelse return;

        //try app.executeSchedule(Schedule.Init.pre());
        //try app.executeSchedule(Schedule.Init.main());
        //try app.executeSchedule(Schedule.Init.post());

        //try app.executeSchedule(Schedule.Start.pre());
        //try app.executeSchedule(Schedule.Start.main());
        //try app.executeSchedule(Schedule.Start.post());

        //while (!window.shouldClose()) {
        //    GlfwPlatform._recording_buffer = self.input.swap();
        //    glfw.pollEvents();

        //    try app.executeSchedule(Schedule.Update.pre());
        //    try app.executeSchedule(Schedule.Update.main());
        //    try app.executeSchedule(Schedule.Update.post());

        //    try app.executeSchedule(Schedule.Render.pre());
        //    try app.executeSchedule(Schedule.Render.main());
        //    try app.executeSchedule(Schedule.Render.post());
        //}

        //try app.executeSchedule(Schedule.Stop.pre());
        //try app.executeSchedule(Schedule.Stop.main());
        //try app.executeSchedule(Schedule.Stop.post());
    }
};

pub const ThreadPool = struct {
    threads: []std.Thread,

    pub fn init(allocator: std.mem.Allocator, count: usize) !ThreadPool {
        const threads = try allocator.alloc(std.Thread, count);

        for (threads, 0..) |*thread, i| {
            thread.* = try std.Thread.spawn(.{}, worker, .{i});
        }

        return .{
            .threads = threads,
        };
    }

    pub fn deinit(self: *ThreadPool, allocator: std.mem.Allocator) void {
        for (self.threads) |thread| {
            thread.join();
        }

        allocator.free(self.threads);
    }

    fn worker(id: usize) void {
        std.debug.print("Worker {} started\n", .{id});
    }
};
