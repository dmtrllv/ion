const std = @import("std");

const Resource = @import("ecs").Resource;
const Clock = @import("clock.zig");

pub const Time = struct {
    now: u64 = 0,
    delta: u64 = 0,
    last: u64 = 0,

    pub fn init(_: anytype) !Time {
        return .{};
    }

    pub fn start(time: Resource(*Time)) void {
        time.now = Clock.timestampNs();
        time.last = time.now;
    }

    pub fn update(time: Resource(*Time)) void {
        time.now = Clock.timestampNs();
        time.delta = time.now - time.last;
        time.last = time.now;
    }

    pub fn deltaSec(self: *const Time) f32 {
        return @as(f32, @floatFromInt(self.delta)) / std.time.ns_per_s;
    }

    pub fn elapsedSec(self: *const Time) f32 {
        return @as(f32, @floatFromInt(self.now)) / std.time.ns_per_s;
    }

    pub fn deltaMs(self: *const Time) f32 {
        return @as(f32, @floatFromInt(self.delta)) / std.time.ns_per_ms;
    }

    pub fn elapsedMs(self: *const Time) f32 {
        return @as(f32, @floatFromInt(self.now)) / std.time.ns_per_ms;
    }
};
