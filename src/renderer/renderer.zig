const std = @import("std");

const Resource = @import("ecs").Resource;
const Window = @import("platform").Window;

const Renderer = struct {
    pub fn init() Renderer {
        return .{};
    }

    pub fn initialize(self: Resource(*Renderer), window: Resource(*Window)) void {
        std.log.debug("Initialize renderer {any} {any}", .{ self, window });
    }

    pub fn render(self: Resource(*Renderer), window: Resource(*Window)) void {
        std.log.debug("render {any} {any}", .{ self, window });
    }
};
