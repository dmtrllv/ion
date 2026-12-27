const SchedulePoint = @import("schedule.zig").SchedulePoint;
const QueryInfo = @import("query.zig").QueryInfo;

pub const System = struct {
    callback: *const fn () void,
    schedule: SchedulePoint,
    query: QueryInfo,
};
