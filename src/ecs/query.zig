const std = @import("std");

const ComponentId = @import("component.zig").ComponentId;
const Arch = @import("arch.zig").Arch;

const validatePOD = @import("utils").types.validatePOD;

pub const QueryMarker = opaque {};

pub const QueryComponent = struct {
    id: ComponentId,
    mutable: bool,
};

pub const QueryInfo = struct {
    components: std.ArrayList(QueryComponent) = .empty,
    archetypes: std.ArrayList(*Arch) = .empty,
    bitmask: u64 = 0,
};

pub fn QueryIterator(comptime Components: anytype) type {
    return struct {
        query: *QueryInfo,
        arch_index: usize = 0,
        block_index: usize = 0,
        slot_index: usize = 0,
        component_indices: [Components.len]usize = undefined,
        mapping_ready: bool = false,

        pub fn next(self: *@This()) ?@Tuple(&Components) {
            while (self.arch_index < self.query.archetypes.items.len) {
                const arch = self.query.archetypes.items[self.arch_index];

                if (!self.mapping_ready) {
                    inline for (Components, 0..) |_, i| {
                        self.component_indices[i] = arch.componentIndex(
                            self.query.components.items[i].id,
                        ) orelse unreachable;
                    }

                    self.mapping_ready = true;
                }

                if (self.block_index >= arch.blockCount()) {
                    self.arch_index += 1;
                    self.block_index = 0;
                    self.slot_index = 0;
                    self.mapping_ready = false;
                    continue;
                }

                if (self.slot_index >= arch.blockTop(self.block_index)) {
                    self.block_index += 1;
                    self.slot_index = 0;
                    continue;
                }

                const slot = self.slot_index;
                self.slot_index += 1;

                var result: @Tuple(&Components) = undefined;

                inline for (Components, 0..) |_, i| {
                    const ptr = arch.componentPtr(
                        self.block_index,
                        slot,
                        self.component_indices[i],
                    );

                    result[i] = @ptrCast(@alignCast(ptr));
                }

                return result;
            }

            return null;
        }
    };
}

pub fn Query(comptime Components: anytype) type {
    inline for (Components) |Component| {
        if (@typeInfo(Component) != .pointer)
            @compileError("Query components must be pointers!");

        validatePOD(@typeInfo(Component).pointer.child);
    }

    return struct {
        pub const query_marker = QueryMarker;
        pub const component_types = Components;

        info: *QueryInfo,

        pub fn iter(self: @This()) QueryIterator(Components) {
            return .{
                .query = self.info,
            };
        }
    };
}

pub fn isQuery(comptime T: type) bool {
    if (@typeInfo(T) != .@"struct")
        return false;

    if (!@hasDecl(T, "query_marker"))
        return false;

    return T.query_marker == QueryMarker;
}

pub fn validateQuery(comptime QueryType: type) void {
    if (comptime !isQuery(QueryType))
        @compileError("System parameter must be a Query!");
}
