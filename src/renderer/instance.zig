const std = @import("std");
const builtin = @import("builtin");
const glfw = @import("zglfw");
const vk = @import("vulkan");

fn getInstanceProcAddr(instance: ?vk.Instance, procname: [*:0]const u8) vk.PfnVoidFunction {
    const fn_ptr = glfw.getInstanceProcAddress(instance orelse undefined, procname);
    return @ptrCast(fn_ptr);
}

pub const Instance = struct {
    handle: vk.Instance,
    wrapper: vk.InstanceWrapper,
    debug_messenger: ?vk.DebugUtilsMessengerEXT,

    pub fn init(allocator: std.mem.Allocator) !Instance {
        if (!glfw.isVulkanSupported())
            return error.VulkanUnavailable;

        const extensions = try getExtensions(allocator);
        defer allocator.free(extensions);

        const validation_layers = if (builtin.mode == .debug)
            [_][*:0]const u8{"VK_LAYER_KHRONOS_validation"}
        else
            [_][*:0]const u8{};

        const vkb = vk.BaseWrapper.load(getInstanceProcAddr);

        const app_info = vk.ApplicationInfo{
            .p_application_name = "Ion",
            .application_version = 1,
            .p_engine_name = "Ion",
            .engine_version = 1,
            .api_version = @bitCast(vk.API_VERSION_1_4),
        };

        const debug_info = vk.DebugUtilsMessengerCreateInfoEXT{
            .s_type = .debug_utils_messenger_create_info_ext,
            .p_next = null,
            .flags = .{},
            .message_severity = .{
                .verbose_ext = true,
                .info_ext = true,
                .warning_ext = true,
                .error_ext = true,
            },
            .message_type = .{
                .general_ext = true,
                .validation_ext = true,
                .performance_ext = true,
            },
            .pfn_user_callback = debugCallback,
            .p_user_data = null,
        };

        const create_info = vk.InstanceCreateInfo{
            .p_application_info = &app_info,
            .enabled_extension_count = @intCast(extensions.len),
            .pp_enabled_extension_names = extensions.ptr,
            .enabled_layer_count = @intCast(validation_layers.len),
            .pp_enabled_layer_names = if (validation_layers.len > 0) &validation_layers else null,
            .p_next = if (builtin.mode == .debug) &debug_info else null,
        };

        const handle = try vkb.createInstance(&create_info, null);
        const wrapper = vk.InstanceWrapper.load(handle, getInstanceProcAddr);
        errdefer wrapper.destroyInstance(handle, null);

        const debug_messenger = if (builtin.mode == .debug)
            try wrapper.createDebugUtilsMessengerEXT(handle, &debug_info, null)
        else
            null;

        return .{
            .handle = handle,
            .wrapper = wrapper,
            .debug_messenger = debug_messenger,
        };
    }

    fn getExtensions(allocator: std.mem.Allocator) ![][*:0]const u8 {
        const glfw_extensions = try glfw.getRequiredInstanceExtensions();
        var extensions_size = glfw_extensions.len;

        if (builtin.mode == .debug) {
            extensions_size += 1;
        }

        const extensions = try allocator.alloc([*:0]const u8, extensions_size);
        @memcpy(extensions[0..glfw_extensions.len], glfw_extensions);

        if (builtin.mode == .debug) {
            extensions[glfw_extensions.len] = "VK_EXT_debug_utils";
        }

        return extensions;
    }

    fn debugCallback(severity: vk.DebugUtilsMessageSeverityFlagsEXT, message_type: vk.DebugUtilsMessageTypeFlagsEXT, callback_data: ?*const vk.DebugUtilsMessengerCallbackDataEXT, user_data: ?*anyopaque) callconv(.c) vk.Bool32 {
        _ = message_type;
        _ = user_data;

        const data = callback_data orelse return .false;
        const message_ptr = data.p_message orelse return .false;
        const message = std.mem.span(message_ptr);

        if (severity.error_ext) {
            std.log.err("Vulkan: {s}", .{message});
        } else if (severity.warning_ext) {
            std.log.warn("Vulkan: {s}", .{message});
        } else if (severity.info_ext) {
            std.log.info("Vulkan: {s}", .{message});
        } else {
            std.log.debug("Vulkan: {s}", .{message});
        }

        return .false;
    }

    pub fn deinit(self: *Instance) void {
        if (self.debug_messenger) |messenger| {
            self.wrapper.destroyDebugUtilsMessengerEXT(self.handle, messenger, null);
        }

        self.wrapper.destroyInstance(self.handle, null);
    }
};
