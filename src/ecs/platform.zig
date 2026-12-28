pub fn Platform(comptime impl: type) type {
    return struct {
        const Self = @This();

        implementation: impl,

        pub fn init(config: ?PlatformConfig) !Self {
            return .{
                .implementation = try impl.init(config),
            };
        }

        pub fn deinit(self: *Self) void {
            self.implementation.deinit();
        }

        pub fn pollEvents(self: *Self) void {
            self.implementation.pollEvents();
        }

        pub fn shouldClose(self: *Self) bool {
            return self.implementation.shouldClose();
        }
    };
}

pub const PlatformConfig = struct {
    window: ?WindowConfig,
};

pub const WindowConfig = struct {
    title: [:0]const u8 = "Game Window",
    width: c_int = 1280,
    height: c_int = 720,
    fullscreen: bool = false,
};
