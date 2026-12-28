const std = @import("std");
const glfw = @import("zglfw");

const Platform = @import("ecs").Platform;
const PlatformConfig = @import("ecs").PlatformConfig;
const Schedule = @import("ecs").Schedule;

const ThreadPool = @import("thread_pool.zig").ThreadPool;
const Input = @import("input.zig").Input;
const ExecutionGraph = @import("execution_graph.zig").ExecutionGraph;
const Time = @import("time.zig").Time;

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

        _ = try app.register(Schedule.Start.pre(.{}), Time.start);
        _ = try app.register(Schedule.Update.pre(.{}), Time.update);

        return .{
            .window = window,
            .input = try app.registerResource(Input),
            .threadPool = try ThreadPool.init(app.ioContext(), app.allocator(), threads),
        };
    }

    pub fn deinit(self: *GlfwPlatform) void {
        self.threadPool.deinit();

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

    pub fn run(self: *GlfwPlatform, app: anytype) !void {
        var graph = try ExecutionGraph.init(app);

        const allocator = app.allocator();

        try graph.execute(.Init, .Pre, &self.threadPool, allocator);
        try graph.execute(.Init, .Main, &self.threadPool, allocator);
        try graph.execute(.Init, .Post, &self.threadPool, allocator);

        const window = self.window orelse return;

        while (!window.shouldClose()) {
            GlfwPlatform._recording_buffer = self.input.swap();
            glfw.pollEvents();

            try graph.execute(.Update, .Pre, &self.threadPool, allocator);
            try graph.execute(.Update, .Main, &self.threadPool, allocator);
            try graph.execute(.Update, .Post, &self.threadPool, allocator);

            try graph.execute(.Render, .Pre, &self.threadPool, allocator);
            try graph.execute(.Render, .Main, &self.threadPool, allocator);
            try graph.execute(.Render, .Post, &self.threadPool, allocator);
        }

        try graph.execute(.Stop, .Pre, &self.threadPool, allocator);
        try graph.execute(.Stop, .Main, &self.threadPool, allocator);
        try graph.execute(.Stop, .Post, &self.threadPool, allocator);
    }
};
