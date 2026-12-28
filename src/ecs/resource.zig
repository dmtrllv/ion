pub const ResourceInfo = struct {
    ptr: *anyopaque,
};

pub fn Resource(comptime resource_type: type) type {
    return struct {
        pointer: resource_type,
    };
}
