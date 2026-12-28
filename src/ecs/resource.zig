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

    if (!@hasDecl(info.pointer.child, "init"))
        @compileError("Resource type must provide init()!");

    return PointerType;
}

pub fn isResource(comptime T: type) bool {
    const info = @typeInfo(T);

    if (info != .pointer or info.pointer.size != .one)
        return false;

    const Child = info.pointer.child;

    return switch (@typeInfo(Child)) {
        .@"struct", .@"enum", .@"union", .@"opaque" => @hasDecl(Child, "init"),
        else => false,
    };
}
