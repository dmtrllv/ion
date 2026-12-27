const std = @import("std");
const CStr = @import("utils").CStr;
const Console = @import("utils").Console;

const Schedule = @import("schedule.zig").Schedule;
const SchedulePoint = @import("schedule.zig").SchedulePoint;
const System = @import("system.zig").System;

const validateQuery = @import("query.zig").validateQuery;

pub const App = struct {
    allocator: std.mem.Allocator,
    schedules: [Schedule.count][3]std.ArrayList(System),

    pub fn init(allocator: std.mem.Allocator) App {
        return App{
            .allocator = allocator,
            .systems = @splat(@splat(.empty)),
        };
    }

    pub fn register(self: *App, schedule: SchedulePoint, system: anytype) void {
        if (@typeInfo(@TypeOf(system)) != .@"fn")
            @compileError("Expected a function!");

		const fn_info = @typeInfo(@TypeOf(system)).@"fn";

		if (fn_info.param_types.len == 0)
    		@compileError("Systems must have a Query as their first argument!");

		const QueryType = fn_info.param_types[0] orelse
    		@compileError("System parameters cannot be generic!");

		validateQuery(QueryType);

		
        const schedule_index = @backingInt(schedule.schedule);
        const phase_index = @backingInt(schedule.phase);

		self.schedules[schedule_index][phase_index].append(self.allocator, .{
			.system = system,
			.schedule = schedule,
			.query
		});
    }
};
