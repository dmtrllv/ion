const std = @import("std");

const InternalApp = @import("app.zig").InternalApp;
const Platform = @import("platform.zig").Platform;

pub fn AppWorld(comptime PlatformImpl: type) type {
    const Impl = InternalApp(Platform(PlatformImpl));

    const WorldImpl = struct {
        internal: *Impl,
    };

    return opaque {
        const Self = @This();

        pub fn create(allocator: std.mem.Allocator, internal: *Impl) !*Self {
            const world = try allocator.create(WorldImpl);
            world.* = .{
                .internal = internal,
            };

            return @ptrCast(world);
        }

        fn impl(self: *Self) *WorldImpl {
            return @ptrCast(@alignCast(self));
        }

        pub fn spawn(self: *Self, components: anytype) !usize {
            return self.impl().internal.entity(components);
        }
    };
}
