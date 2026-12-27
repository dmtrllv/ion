const SchedulePoint = @import("schedule.zig").SchedulePoint;
const QueryInfo = @import("query.zig").QueryInfo;

pub const System = struct {
    system: *const fn (*SystemContext) void,
    schedule: SchedulePoint,
    query: QueryInfo,

    pub fn init(comptime system: anytype) *const fn (*SystemContext) void {
        return struct {
            fn call(context: *SystemContext) void {
                context.execute(system);
            }
        }.call;
    }
};

pub const SystemContext = struct {
    pub fn execute(self: *SystemContext, comptime system: anytype) void {
        _ = self;
        _ = system;
        // TODO: resolve and invoke system
    }
};
