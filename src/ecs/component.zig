pub const ComponentId = u64;

pub const ComponentInfo = struct {
    id: ComponentId,
    type_name: [:0]const u8,
    size: usize,
    alignment: usize,
    copy: *const fn (dst: [*]u8, src: *const anyopaque) void,

    pub fn init(id: ComponentId, comptime T: type) ComponentInfo {
        const name = @typeName(T);

        return .{
            .id = id,
            .type_name = name,
            .size = @sizeOf(T),
            .alignment = @alignOf(T),
            .copy = struct {
                fn copy(dst: [*]u8, src: *const anyopaque) void {
                    const source: *const T = @ptrCast(@alignCast(src));
                    const destination: *T = @ptrCast(@alignCast(dst));

                    destination.* = source.*;
                }
            }.copy,
        };
    }
};
