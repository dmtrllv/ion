pub fn validatePOD(comptime T: type) void {
    if (@typeInfo(T) != .@"struct")
        @compileError("POD components can only be a struct!");

    validateNoMethods(T);
    validateFields(T, "");
}

fn validateFields(comptime T: type, comptime path: []const u8) void {
    const info = @typeInfo(T).@"struct";

    inline for (info.field_names, info.field_types) |field, FieldType| {
        const field_path = if (path.len == 0)
            field
        else
            path ++ "." ++ field;

        if (isFnPointer(FieldType))
            @compileError("POD cannot contain function pointer: " ++ field_path);

        validateType(FieldType, field_path);
    }
}

fn validateType(comptime T: type, comptime path: []const u8) void {
    switch (@typeInfo(T)) {
        .int, .float, .bool, .@"enum" => {},
        .array => |info| validateType(info.child, path ++ "[]"),
        .@"struct" => {
            validateNoMethods(T);
            validateFields(T, path);
        },
        else => @compileError("Unsupported POD field type: " ++ path),
    }
}

fn validateNoMethods(comptime T: type) void {
    inline for (@typeInfo(T).@"struct".decl_names) |decl| {
        const DeclType = @TypeOf(@field(T, decl));

        if (@typeInfo(DeclType) == .@"fn")
            @compileError("POD components cannot have methods: " ++ decl);
    }
}

pub fn isFnPointer(comptime T: type) bool {
    const info = @typeInfo(T);

    if (info != .pointer)
        return false;

    return @typeInfo(info.pointer.child) == .@"fn";
}
