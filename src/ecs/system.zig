const SchedulePoint = @import("schedule.zig").SchedulePoint;
const QueryInfo = @import("query.zig").QueryInfo;

const validateQuery = @import("query.zig").validateQuery;

pub const System = struct {
    system: *const fn (*SystemContext, *QueryInfo) void,
    schedule: SchedulePoint,
    query: *QueryInfo,

    pub fn init(comptime system: anytype) *const fn (*SystemContext, *QueryInfo) void {
        return struct {
            fn call(context: *SystemContext, query: *QueryInfo) void {
                context.execute(system, query);
            }
        }.call;
    }
};

pub const SystemContext = struct {
    pub fn execute(
        self: *SystemContext,
        comptime system: anytype,
        query_info: *QueryInfo,
    ) void {
        _ = self;

        const fn_info = @typeInfo(@TypeOf(system)).@"fn";

        if (fn_info.param_types.len != 1)
            @compileError("Systems must have exactly one parameter!");

        const QueryType = fn_info.param_types[0] orelse
            @compileError("System parameters cannot be generic!");

        validateQuery(QueryType);

        const query = QueryType{
            .info = query_info,
        };

        @call(.auto, system, .{query});
    }
};
