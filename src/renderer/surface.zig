const vk = @import("vulkan");
const glfw = @import("zglfw");

const Instance = @import("instance.zig").Instance;

pub const Surface = struct {
    handle: vk.SurfaceKHR,

    pub fn init(instance: *const Instance, window: *glfw.Window) !Surface {
        var handle: vk.SurfaceKHR = undefined;
        try glfw.createWindowSurface(instance.handle, window, null, &handle);

        return .{
            .handle = handle,
        };
    }

    pub fn deinit(self: *Surface, instance: *const Instance) void {
        instance.wrapper.destroySurfaceKHR(instance.handle, self.handle, null);
    }
};
