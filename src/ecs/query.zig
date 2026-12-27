const std = @import("std");

const validatePOD = @import("utils").types.validatePOD;

pub const QueryMarker = opaque {};
pub const ComponentId = u64;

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
        pub const query_marker = QueryMarker;
        pub const component_types = Components;

        components: ComponentPointers(Components),
    };
}

const QueryComponent = struct {
    id: ComponentId,
    mutable: bool,
};

const QueryInfo = struct {
    components: std.ArrayList(QueryComponent) = .empty,
};

pub fn validateQuery(query: anytype) void {
    if (!@hasDecl(query, "query_marker"))
        @compileError("System parameter must be a Query!");

    if (query.query_marker != QueryMarker)
        @compileError("System parameter must be a Query!");
}
