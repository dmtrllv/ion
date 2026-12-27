pub const Schedule = enum {
    Init,
    Start,
    Update,
    Render,
    Stop,

    pub const count = @typeInfo(Schedule).@"enum".field_names.len;

    pub fn pre(self: Schedule) SchedulePoint {
        return .{
            .schedule = self,
            .phase = .Pre,
        };
    }

    pub fn post(self: Schedule) SchedulePoint {
        return .{
            .schedule = self,
            .phase = .Post,
        };
    }

    pub fn main(self: Schedule) SchedulePoint {
        return .{
            .schedule = self,
            .phase = .Main,
        };
    }
};

pub const SchedulePhase = enum {
    Pre,
    Main,
    Post,

    pub const count = @typeInfo(SchedulePhase).@"enum".fields.len;
};

pub const SchedulePoint = struct {
    schedule: Schedule,
    phase: SchedulePhase,
};
