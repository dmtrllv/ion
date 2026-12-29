const std = @import("std");
const glfw = @import("zglfw");

const Platform = @import("ecs").Platform;
const PlatformConfig = @import("ecs").PlatformConfig;
const WindowConfig = @import("ecs").WindowConfig;
const Schedule = @import("ecs").Schedule;

const ThreadPool = @import("thread_pool.zig").ThreadPool;
const Input = @import("input.zig").Input;
const ExecutionGraph = @import("execution_graph.zig").ExecutionGraph;
const Time = @import("time.zig").Time;

pub const Window = struct {
    handle: *glfw.Window,
};

pub const GlfwPlatform = struct {
    pub const GlfwConfig = struct {
        threads: ?usize = null,

        fn defaultThreadCount() usize {
            return @max(1, (std.Thread.getCpuCount() catch 4) - 1);
        }
    };

    pub const Config = PlatformConfig(GlfwConfig);

    window: *Window,
    input: *Input,
    threadPool: ThreadPool,

    var _recording_buffer: ?*Input.KeyboardBuffer = null;

    fn errorCallback(code: c_int, description: ?[*:0]const u8) callconv(.c) void {
        if (description) |message| {
            std.debug.print("GLFW error {}: {s}\n", .{ code, message });
        } else {
            std.debug.print("GLFW error {}: (no description)\n", .{code});
        }
    }

    fn createWindow(config: WindowConfig) !*glfw.Window {
        if (config.fullscreen) {
            const monitor = glfw.Monitor.getPrimary() orelse return error.NoPrimaryMonitor;
            const mode = try monitor.getVideoMode();
            glfw.windowHint(.decorated, false);
            return glfw.Window.create(mode.width, mode.height, config.title, null, null);
        } else {
            return glfw.Window.create(config.width, config.height, config.title, null, null);
        }
    }

    pub fn init(app: anytype, config: ?Config) !GlfwPlatform {
        _ = glfw.setErrorCallback(errorCallback);

        try glfw.init();

        glfw.windowHint(.client_api, .no_api);

        const platformConfig = config orelse Config{};
        const glfwConfig = platformConfig.implementation;

        const window = try createWindow(platformConfig.window);

        _ = window.setKeyCallback(keyCallback);

        const threads = glfwConfig.threads orelse GlfwConfig.defaultThreadCount();

        _ = try app.register(Schedule.Start.pre(.{}), Time.start);
        _ = try app.register(Schedule.Update.pre(.{}), Time.update);

        return .{
            .window = try app.registerResourceInstance(Window, .{ .handle = window }),
            .input = try app.registerResource(Input),
            .threadPool = try ThreadPool.init(app.ioContext(), app.allocator(), threads),
        };
    }

    pub fn deinit(self: *GlfwPlatform) void {
        self.threadPool.deinit();
        self.window.handle.destroy();
        _recording_buffer = null;
        glfw.terminate();
    }

    fn keyCallback(_: *glfw.Window, key: glfw.Key, _: c_int, action: glfw.Action, _: glfw.Mods) callconv(.c) void {
        const key_code = @backingInt(key);

        if (key_code < 0 or key_code >= 256)
            return;

        const buffer = _recording_buffer orelse return;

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

        while (!self.window.handle.shouldClose()) {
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
