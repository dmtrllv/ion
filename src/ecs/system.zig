const std = @import("std");

const SchedulePhase = @import("schedule.zig").SchedulePhase;
const Schedule = @import("schedule.zig").Schedule;
const QueryInfo = @import("query.zig").QueryInfo;
const ResourceAccess = @import("resource.zig").ResourceAccess;

const isQuery = @import("query.zig").isQuery;
const isResource = @import("resource.zig").isResource;
const validateQuery = @import("query.zig").validateQuery;

pub const SystemId = enum(u32) { _ };

pub const System = struct {
    id: SystemId,
    execute: *const fn (*anyopaque) anyerror!void,
    schedule: Schedule,
    phase: SchedulePhase,
    query: ?*QueryInfo,
    resources: []ResourceAccess,
    args: *anyopaque,
};

pub fn validateSystem(comptime fn_info: std.builtin.Type.Fn) void {
    if (fn_info.param_types.len == 0)
        @compileError("Systems must have at least one parameter!");

    comptime var query_count: usize = 0;

    inline for (fn_info.param_types) |param_type| {
        const T = param_type orelse
            @compileError("System parameters cannot be generic!");

        if (comptime isQuery(T)) {
            query_count += 1;
            validateQuery(T);
        } else if (comptime isResource(T)) {
            const pointer_info = @typeInfo(T).pointer;

            if (pointer_info.size != .one)
                @compileError("Resources must use single pointers!");
        } else {
            @compileError("System parameters must be Query or Resource!");
        }
    }

    if (comptime query_count > 1)
        @compileError("Systems can only have one Query!");
}

pub fn argsType(comptime fn_info: std.builtin.Type.Fn) type {
    var types: [fn_info.param_types.len]type = undefined;

    inline for (fn_info.param_types, 0..) |param_type, i| {
        types[i] = param_type orelse
            @compileError("System parameters cannot be generic!");
    }

    return @Tuple(&types);
}

pub fn createSystem(comptime system: anytype) *const fn (*anyopaque) anyerror!void {
    const fn_info = @typeInfo(@TypeOf(system)).@"fn";

    validateSystem(fn_info);

    return struct {
        fn call(data: *anyopaque) !void {
            const Args = argsType(fn_info);
            const args: *Args = @ptrCast(@alignCast(data));

            return @call(.auto, system, args.*);
        }
    }.call;
}
