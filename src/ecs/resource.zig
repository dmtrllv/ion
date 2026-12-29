const std = @import("std");

const SystemId = @import("system.zig").SystemId;

pub const ResourceInfo = struct {
    ptr: *anyopaque,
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

        pub fn appAllocator(self: *Self) std.mem.Allocator {
            return self.impl().allocator();
        }

        pub fn createArenaAllocator(self: *Self) std.heap.ArenaAllocator {
            return std.heap.ArenaAllocator.init(self.impl().parentAllocator());
        }

        pub fn io(self: *Self) std.Io {
            return self.impl().io;
        }
    };
}
