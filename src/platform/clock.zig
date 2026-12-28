const std = @import("std");
const builtin = @import("builtin");

pub fn timestampNs() u64 {
    return switch (builtin.os.tag) {
        .windows => windowsTimestampNs(),
        .linux => linuxTimestampNs(),
        else => @compileError("Unsupported platform clock"),
    };
}

fn windowsTimestampNs() u64 {
    const windows = std.os.windows;
    const ntdll = windows.ntdll;

    var counter: windows.LARGE_INTEGER = 0;
    var frequency: windows.LARGE_INTEGER = 0;

    if (!ntdll.RtlQueryPerformanceCounter(&counter).toBool())
        unreachable;

    if (!ntdll.RtlQueryPerformanceFrequency(&frequency).toBool())
        unreachable;

    return @intCast(@as(u128, @intCast(counter)) * std.time.ns_per_s / @as(u128, @intCast(frequency)));
}

fn linuxTimestampNs() u64 {
    const linux = std.os.linux;

    var ts: linux.timespec = undefined;

    if (linux.clock_gettime(.MONOTONIC, &ts) != 0)
        unreachable;

    const seconds: u128 = @intCast(ts.sec);
    const nanoseconds: u128 = @intCast(ts.nsec);

    return @intCast(seconds * std.time.ns_per_s + nanoseconds);
}
