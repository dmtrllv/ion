const std = @import("std");

const SchedulePoint = @import("schedule.zig").SchedulePoint;
const QueryInfo = @import("query.zig").QueryInfo;
const ResourceAccess = @import("resource.zig").ResourceAccess;

const isQuery = @import("query.zig").isQuery;
const isResource = @import("resource.zig").isResource;
const validateQuery = @import("query.zig").validateQuery;

pub const System = struct {
    execute: *const fn (*anyopaque) void,
    schedule: SchedulePoint,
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

pub fn ArgsType(comptime fn_info: std.builtin.Type.Fn) type {
    var types: [fn_info.param_types.len]type = undefined;

    inline for (fn_info.param_types, 0..) |param_type, i| {
        types[i] = param_type orelse
            @compileError("System parameters cannot be generic!");
    }

    return @Tuple(&types);
}

pub fn createSystem(comptime system: anytype) *const fn (*anyopaque) void {
    const fn_info = @typeInfo(@TypeOf(system)).@"fn";

    validateSystem(fn_info);

    return struct {
        fn call(data: *anyopaque) void {
            const Args = ArgsType(fn_info);
            const args: *Args = @ptrCast(@alignCast(data));

            @call(.auto, system, args.*);
        }
    }.call;
}
