pub const std = @import("std");

pub const Schedule = enum {
    Init,
    Start,
    Update,
    Render,
    Stop,

    pub const count = @typeInfo(Schedule).@"enum".field_names.len;

    pub fn pre(self: Schedule, ordering: anytype) SchedulePoint(@TypeOf(ordering)) {
        return .{
            .schedule = self,
            .phase = .Pre,
            .ordering = ordering,
        };
    }

    pub fn post(self: Schedule, ordering: anytype) SchedulePoint(@TypeOf(ordering)) {
        return .{
            .schedule = self,
            .phase = .Post,
            .ordering = ordering,
        };
    }

    pub fn main(self: Schedule, ordering: anytype) SchedulePoint(@TypeOf(ordering)) {
        return .{
            .schedule = self,
            .phase = .Main,
            .ordering = ordering,
        };
    }
};

pub const SchedulePhase = enum {
    Pre,
    Main,
    Post,

    pub const count = @typeInfo(SchedulePhase).@"enum".field_names.len;
};

pub fn SchedulePoint(comptime Ordering: type) type {
    return struct {
        schedule: Schedule,
        phase: SchedulePhase,
        ordering: Ordering,
    };
}
