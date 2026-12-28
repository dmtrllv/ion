const std = @import("std");

pub fn validatePOD(comptime T: type) void {
    if (@typeInfo(T) != .@"struct")
        @compileError("POD components can only be a struct!");

    validatePODFields(T, "");
}

fn validatePODFields(comptime T: type, comptime path: []const u8) void {
    const info = @typeInfo(T).@"struct";

    inline for (info.field_names, info.field_types) |field, FieldType| {
        const field_path = if (path.len == 0)
            field
        else
            path ++ "." ++ field;

        if (isFnPointer(FieldType))
            @compileError("POD cannot contain function pointer: " ++ field_path);

        validatePODType(FieldType, field_path);
    }
}

fn validatePODType(comptime T: type, comptime path: []const u8) void {
    switch (@typeInfo(T)) {
        .int, .float, .bool, .@"enum", .pointer => {},
        .array => |info| validatePODType(info.child, path ++ "[]"),
        .@"struct" => validatePODFields(T, path),
        else => @compileError("Unsupported POD field type: " ++ path),
    }
}

pub fn isFnPointer(comptime T: type) bool {
    const info = @typeInfo(T);

    if (info != .pointer)
        return false;

    return @typeInfo(info.pointer.child) == .@"fn";
}

fn FunctionName(comptime function: anytype) type {
    return struct {
        const value = function;
    };
}

pub fn getFunctionName(comptime function: anytype) []const u8 {
    const name = @typeName(FunctionName(function));

    var it = std.mem.splitSequence(u8, name, ".FunctionName((function '");
    _ = it.first();

    const rest = it.next().?;
    return rest[0 .. rest.len - 3];
}
