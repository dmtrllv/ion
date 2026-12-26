const std = @import("std");

pub const Console = struct {
    io: std.Io,

    pub fn init(io: std.Io) Console {
        return .{
            .io = io,
        };
    }

    pub fn print(self: *const Console, comptime fmt: []const u8, args: anytype) !void {
        var writer = std.Io.File.stdout().writerStreaming(self.io, &.{});
        try writer.interface.print(fmt, args);
    }

    pub fn println(self: *const Console, comptime fmt: []const u8, args: anytype) !void {
        var writer = std.Io.File.stdout().writerStreaming(self.io, &.{});
        try writer.interface.print(fmt ++ "\n", args);
    }

    pub fn info(self: *const Console, comptime fmt: []const u8, args: anytype) !void {
        var writer = std.Io.File.stdout().writerStreaming(self.io, &.{});
        try writer.interface.print("[INFO] " ++ fmt ++ "\n", args);
    }

    pub fn warn(self: *const Console, comptime fmt: []const u8, args: anytype) !void {
        var writer = std.Io.File.stderr().writerStreaming(self.io, &.{});
        try writer.interface.print("[WARN] " ++ fmt ++ "\n", args);
    }

    pub fn err(self: *const Console, comptime fmt: []const u8, args: anytype) !void {
        var writer = std.Io.File.stderr().writerStreaming(self.io, &.{});
        try writer.interface.print("[ERROR] " ++ fmt ++ "\n", args);
    }
};
