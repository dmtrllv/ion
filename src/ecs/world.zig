const InternalApp = @import("app.zig").InternalApp;
const Platform = @import("platform.zig").Platform;

pub fn AppWorld(comptime PlatformImpl: type) type {
    const Impl = InternalApp(Platform(PlatformImpl));

    return struct {
        const Self = @This();

        internal: *Impl,

        pub fn spawn(self: *Self, components: anytype) !usize {
            return self.internal.entity(components);
        }
    };
}
