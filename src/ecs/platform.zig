const App = @import("app.zig").App;

pub fn Platform(comptime impl: type) type {
    return struct {
        const Self = @This();

        pub const Config = impl.Config;

        implementation: impl,

        pub fn init(app: anytype, config: ?Config) !Self {
            return .{
                .implementation = try impl.init(app, config),
            };
        }

        pub fn deinit(self: *Self) void {
            self.implementation.deinit();
        }

        pub fn run(self: *Self, app: anytype) !void {
            return self.implementation.run(app);
        }
    };
}

pub fn PlatformConfig(comptime ImplConfig: type) type {
    return struct {
        window: ?WindowConfig = null,
        implementation: ImplConfig = .{},
    };
}

pub const WindowConfig = struct {
    title: [:0]const u8 = "Game Window",
    width: c_int = 1280,
    height: c_int = 720,
    fullscreen: bool = false,
};
