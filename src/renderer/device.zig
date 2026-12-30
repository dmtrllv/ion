const vk = @import("vulkan");

const Instance = @import("instance.zig").Instance;
const PhysicalDevice = @import("physical_device.zig").PhysicalDevice;

pub const Device = struct {
    handle: vk.Device,
    wrapper: vk.DeviceWrapper,
    queue: vk.Queue,

    pub fn init(instance: *const Instance, physical_device: *const PhysicalDevice) !Device {
        const priorities = [_]f32{1.0};

        const queue_create_info = vk.DeviceQueueCreateInfo{
            .queue_family_index = physical_device.queue_family,
            .queue_count = 1,
            .p_queue_priorities = &priorities,
        };

        const device_extensions = [_][*:0]const u8{"VK_KHR_swapchain"};

        const device_create_info = vk.DeviceCreateInfo{
            .queue_create_info_count = 1,
            .p_queue_create_infos = @ptrCast(&queue_create_info),
            .enabled_extension_count = 1,
            .pp_enabled_extension_names = &device_extensions,
        };

        const handle = try instance.wrapper.createDevice(physical_device.handle, &device_create_info, null);

        const wrapper = vk.DeviceWrapper.load(handle, instance.wrapper.dispatch.vkGetDeviceProcAddr.?);

        const queue = wrapper.getDeviceQueue(handle, physical_device.queue_family, 0);

        return .{
            .handle = handle,
            .wrapper = wrapper,
            .queue = queue,
        };
    }

    pub fn deinit(self: *Device) void {
        self.wrapper.destroyDevice(self.handle, null);
    }
};
