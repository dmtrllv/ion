const Platform = @import("ecs").Platform;
const PlatformConfig = @import("ecs").PlatformConfig;

const glfw = @import("zglfw");

pub const GlfwPlatform = struct {
    window: ?*glfw.Window,

    pub fn init(config: ?PlatformConfig) !GlfwPlatform {
        try glfw.init();
        var window: ?*glfw.Window = null;
        if (config) |c| {
            if (c.window) |winConfig| {
                if (winConfig.fullscreen) {
                    const monitor = glfw.Monitor.getPrimary() orelse return error.NoPrimaryMonitor;
                    const mode = try monitor.getVideoMode();
                    glfw.windowHint(.decorated, false);
                    window = try glfw.Window.create(mode.width, mode.height, winConfig.title, null, null);
                } else {
                    window = try glfw.Window.create(winConfig.width, winConfig.height, winConfig.title, null, null);
                }
            }
        }

        return .{
            .window = window,
        };
    }

    pub fn deinit(self: *GlfwPlatform) void {
        if (self.window) |w| {
            w.destroy();
        }
        glfw.terminate();
    }

    pub fn pollEvents(_: *GlfwPlatform) void {
        glfw.pollEvents();
    }

    pub fn shouldClose(self: *GlfwPlatform) bool {
        const window = self.window orelse return false;
        return window.shouldClose();
    }
};
