const std = @import("std");

const SystemId = @import("system.zig").SystemId;

pub const ResourceInfo = struct {
    ptr: *anyopaque,
    deinit: ?*const fn (*anyopaque) void,
};

pub const ResourceAccess = struct {
    info: *ResourceInfo,
    mutable: bool,
};

pub fn Resource(comptime PointerType: type) type {
    const info = @typeInfo(PointerType);

    if (info != .pointer)
        @compileError("Resource must use a pointer!");

    if (info.pointer.size != .one)
        @compileError("Resource must use a single pointer!");

    return PointerType;
}

pub fn hasResourceDeinit(comptime T: type) bool {
    if (comptime @hasDecl(T, "deinit")) {
        const info = @typeInfo(@TypeOf(T.deinit));
        if (info != .@"fn")
            return false;

        if (info.@"fn".param_types.len != 1)
            @compileError("Resource deinit can only have 1 argument!");

        const name = @typeName(T);

        if (info.@"fn".param_types[0] != *T)
            @compileError(std.fmt.comptimePrint("Resource '{s}' deinit first argument must be *T!", .{ name, name }));

        return true;
    }

    return false;
}

pub fn isResource(comptime T: type) bool {
    const info = @typeInfo(T);

    if (info != .pointer or info.pointer.size != .one)
        return false;

    const Child = info.pointer.child;

    return switch (@typeInfo(Child)) {
        .@"struct", .@"enum", .@"union", .@"opaque" => true,
        else => false,
    };
}

pub fn ResourceCtx(comptime Impl: type) type {
    return opaque {
        const Self = @This();

        fn impl(self: *Self) *Impl {
            return @ptrCast(@alignCast(self));
        }

        pub fn register(self: *Self, schedule: anytype, comptime system: anytype) anyerror!SystemId {
            return self.impl().register(schedule, system);
        }

        pub fn initResource(self: *Self, comptime ResourceType: type) !*ResourceType {
            return self.impl().initResource(ResourceType);
        }

        pub fn registerResource(self: *Self, comptime ResourceType: type, resource: ResourceType) !*ResourceType {
            return self.impl().registerResource(ResourceType, resource);
        }

        pub fn getResource(self: *Self, comptime ResourceType: type) !*ResourceType {
            return self.impl().getResource(ResourceType);
        }

        pub fn allocator(self: *Self) std.mem.Allocator {
            return self.impl().allocator();
        }

        pub fn io(self: *Self) std.Io {
            return self.impl().io;
        }
    };
}
