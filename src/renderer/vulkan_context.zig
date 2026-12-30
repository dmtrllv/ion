const std = @import("std");

const glfw = @import("zglfw");
const vk = @import("vulkan");

fn getInstanceProcAddr(instance: ?vk.Instance, procname: [*:0]const u8) vk.PfnVoidFunction {
    const fn_ptr = glfw.getInstanceProcAddress(instance orelse undefined, procname);
    return @ptrCast(fn_ptr);
}

pub const VulkanContext = struct {
    instance: vk.Instance,
    instance_wrapper: vk.InstanceWrapper,
    //surface: vk.SurfaceKHR,
    //vki: vk.InstanceWrapper,

    //physical_device: vk.PhysicalDevice,
    //device: vk.Device,
    //vkd: vk.DeviceWrapper,

    //queue: vk.Queue,
    //queue_family: u32,

    pub fn init(_: std.mem.Allocator, window: *glfw.Window) !VulkanContext {
        if (!glfw.isVulkanSupported())
            return error.VulkanUnavailable;

        const instance = try createInstance();

        const instance_wrapper = vk.InstanceWrapper.load(instance, getInstanceProcAddr);
        errdefer instance_wrapper.destroyInstance(instance, null);

        var surface: vk.SurfaceKHR = undefined;

        try glfw.createWindowSurface(instance, window, null, &surface);

        errdefer instance_wrapper.destroySurfaceKHR(instance, surface, null);

        return .{
            .instance = instance,
            .instance_wrapper = instance_wrapper,
        };
    }

    fn createInstance() !vk.Instance {
        const extensions = try glfw.getRequiredInstanceExtensions();

        const vkb = vk.BaseWrapper.load(getInstanceProcAddr);

        const app_info = vk.ApplicationInfo{
            .p_application_name = "Ion",
            .application_version = 1,
            .p_engine_name = "Ion",
            .engine_version = 1,
            .api_version = @bitCast(vk.API_VERSION_1_0),
        };

        const create_info = vk.InstanceCreateInfo{
            .p_application_info = &app_info,
            .enabled_extension_count = @intCast(extensions.len),
            .pp_enabled_extension_names = extensions.ptr,
        };

        return try vkb.createInstance(&create_info, null);
    }

    fn deinit(_: *VulkanContext) void {}
};
