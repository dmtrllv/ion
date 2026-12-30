const std = @import("std");
const glfw = @import("zglfw");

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

    const GAMEPAD_MAPPINGS = @embedFile("gamecontrollerdb");

    window: *Window,
    input: *Input,
    thread_pool: ThreadPool,

    var _recording_buffer: ?*Input.Buffer = null;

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

        if (!glfw.Gamepad.updateMappings(GAMEPAD_MAPPINGS))
            return error.GamepadMappingFailed;

        // Temporary OpenGL backend.
        glfw.windowHint(.client_api, .opengl_api);
        glfw.windowHint(.context_version_major, 3);
        glfw.windowHint(.context_version_minor, 3);
        glfw.windowHint(.opengl_profile, .opengl_core_profile);

        // Vulkan backend:
        // glfw.windowHint(.client_api, .no_api);

        const platform_config = config orelse Config{};
        const glfw_config = platform_config.implementation;

        const window = try createWindow(platform_config.window);

        initOpenGL(window);

        _ = window.setKeyCallback(keyCallback);

        const threads = glfw_config.threads orelse GlfwConfig.defaultThreadCount();

        _ = try app.register(Schedule.Start.pre(.{}), Time.start);
        _ = try app.register(Schedule.Update.pre(.{}), Time.update);

        return .{ .window = try app.registerResource(Window, .{ .handle = window }), .input = try app.initResource(Input), .thread_pool = try ThreadPool.init(app.io, app.arenaAllocator(), threads) };
    }

    pub fn deinit(self: *GlfwPlatform) void {
        self.thread_pool.deinit();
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
            .press => buffer.keyboard[@intCast(key_code)] = true,
            .release => buffer.keyboard[@intCast(key_code)] = false,
            .repeat => {},
        }
    }

    fn pollGamepads(buffer: *Input.Buffer) void {
        @memset(&buffer.gamepads, .{});

        var gamepad_index: usize = 0;

        for (0..glfw.Joystick.maximum_supported) |i| {
            const joystick: glfw.Joystick = @fromBackingInt(@intCast(i));

            if (!joystick.isPresent())
                continue;

            const gamepad = joystick.asGamepad() orelse continue;
            const state = gamepad.getState() catch continue;

            buffer.gamepads[gamepad_index].connected = true;

            for (state.buttons, 0..) |button, j| {
                buffer.gamepads[gamepad_index].buttons[j] = button == .press;
            }

            @memcpy(&buffer.gamepads[gamepad_index].axes, &state.axes);

            gamepad_index += 1;
        }
    }

    fn initOpenGL(window: *glfw.Window) void {
        glfw.makeContextCurrent(window);
        glfw.swapInterval(1);
    }

    fn presentOpenGL(window: *glfw.Window) void {
        window.swapBuffers();
    }

    pub fn run(self: *GlfwPlatform, app: anytype) !void {
        var graph = try ExecutionGraph.init(app);

        const allocator = app.root_allocator;

        try graph.execute(.Init, .Pre, &self.thread_pool, allocator);
        try graph.execute(.Init, .Main, &self.thread_pool, allocator);
        try graph.execute(.Init, .Post, &self.thread_pool, allocator);

        try graph.execute(.Start, .Pre, &self.thread_pool, allocator);
        try graph.execute(.Start, .Main, &self.thread_pool, allocator);
        try graph.execute(.Start, .Post, &self.thread_pool, allocator);

        while (!self.window.handle.shouldClose()) {
            _recording_buffer = self.input.swap();

            glfw.pollEvents();
            pollGamepads(_recording_buffer.?);

            try graph.execute(.Update, .Pre, &self.thread_pool, allocator);
            try graph.execute(.Update, .Main, &self.thread_pool, allocator);
            try graph.execute(.Update, .Post, &self.thread_pool, allocator);

            try graph.execute(.Render, .Pre, &self.thread_pool, allocator);
            try graph.execute(.Render, .Main, &self.thread_pool, allocator);
            try graph.execute(.Render, .Post, &self.thread_pool, allocator);

            presentOpenGL(self.window.handle);
        }

        try graph.execute(.Stop, .Pre, &self.thread_pool, allocator);
        try graph.execute(.Stop, .Main, &self.thread_pool, allocator);
        try graph.execute(.Stop, .Post, &self.thread_pool, allocator);
    }
};
