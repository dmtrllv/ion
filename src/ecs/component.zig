pub const ComponentId = u64;

pub const ComponentInfo = struct {
    id: ComponentId,
    type_name: [:0]const u8,
    size: usize,
    alignment: usize,

    pub fn init(id: ComponentId, comptime T: type) ComponentInfo {
        const name = @typeName(T);
        return .{
            .id = id,
            .type_name = name,
            .size = @sizeOf(T),
            .alignment = @alignOf(T),
        };
    }
};
