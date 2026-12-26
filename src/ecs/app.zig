const std = @import("std");
const CStr = @import("utils").CStr;
const Console = @import("utils").Console;

pub const App = struct {
    name: CStr,

    pub fn init(name: CStr) App {
        return App{ .name = name };
    }

    pub fn register(_: *App, system: anytype) void {
        if (@typeInfo(@TypeOf(system)) != .@"fn")
            @compileError("Expected a function!");

        // todo: register in some way
    }
};
