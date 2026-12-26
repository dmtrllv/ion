const std = @import("std");

const validatePOD = @import("utils").types.validatePOD;

fn ComponentPointers(comptime Components: anytype) type {
    var types: [Components.len]type = undefined;

    inline for (Components, 0..) |Component, i| {
        types[i] = *Component;
    }

    return @Tuple(&types);
}

pub fn Query(comptime Components: anytype) type {
    inline for (Components) |Component| {
        validatePOD(Component);
    }

    return struct {
        components: ComponentPointers(Components),
    };
}
