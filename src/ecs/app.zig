const std = @import("std");
const getFunctionName = @import("utils").getFunctionName;

const Schedule = @import("schedule.zig").Schedule;
const SchedulePoint = @import("schedule.zig").SchedulePoint;
const System = @import("system.zig").System;
const QueryInfo = @import("query.zig").QueryInfo;
const ComponentInfo = @import("component.zig").ComponentInfo;
const ComponentId = @import("component.zig").ComponentId;

const validateQuery = @import("query.zig").validateQuery;

const log = std.log.scoped(.ecs);

pub const App = struct {
    arena: std.heap.ArenaAllocator,
    components: std.ArrayList(ComponentInfo) = .empty,
    schedules: [Schedule.count][3]std.ArrayList(System),

    pub fn init(parent_allocator: std.mem.Allocator) App {
        return .{
            .arena = std.heap.ArenaAllocator.init(parent_allocator),
            .schedules = @splat(@splat(.empty)),
        };
    }

    pub fn deinit(self: *App) void {
        self.arena.deinit();
    }

    fn allocator(self: *App) std.mem.Allocator {
        return self.arena.allocator();
    }

    pub fn register(self: *App, schedule: SchedulePoint, system: anytype) !void {
        if (@typeInfo(@TypeOf(system)) != .@"fn")
            @compileError("Expected a function!");

        const fn_info = @typeInfo(@TypeOf(system)).@"fn";

        if (fn_info.param_types.len == 0)
            @compileError("Systems must have a Query as their first argument!");

        const QueryType = fn_info.param_types[0] orelse
            @compileError("System parameters cannot be generic!");

        validateQuery(QueryType);

        var query = QueryInfo{};

        inline for (QueryType.component_types) |Component| {
            const info = @typeInfo(Component).pointer;
            const ComponentType = info.child;

            const id = try self.registerComponent(ComponentType);

            try query.components.append(self.allocator(), .{
                .id = id,
                .mutable = !info.attrs.@"const",
            });
        }

        const schedule_index = @backingInt(schedule.schedule);
        const phase_index = @backingInt(schedule.phase);

        log.debug("Registering System: {s}", .{getFunctionName(system)});

        try self.schedules[schedule_index][phase_index].append(self.allocator(), .{
            .system = System.init(system),
            .schedule = schedule,
            .query = query,
        });
    }

    fn registerComponent(self: *App, comptime T: type) !ComponentId {
        const name = @typeName(T);

        log.debug("Registering Component: {s}", .{name});

        for (self.components.items) |c| {
            if (std.mem.eql(u8, c.type_name, name)) {
                return c.id;
            }
        }

        const id: ComponentId = @intCast(self.components.items.len);
        try self.components.append(self.allocator(), ComponentInfo.init(id, T));
        return id;
    }
};
