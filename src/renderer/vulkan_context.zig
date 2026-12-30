//const std = @import("std");

//const glfw = @import("zglfw");
//const vk = @import("vulkan");

//fn getInstanceProcAddr(instance: ?vk.Instance, procname: [*:0]const u8) vk.PfnVoidFunction {
//    const fn_ptr = glfw.getInstanceProcAddress(instance orelse undefined, procname);
//    return @ptrCast(fn_ptr);
//}

//pub const Surface = struct {
//    handle: vk.SurfaceKHR,

//    fn init(instance: *const Instance, window: *glfw.Window) !Surface {
//        var handle: vk.SurfaceKHR = undefined;
//        try glfw.createWindowSurface(instance.handle, window, null, &handle);

//        return .{
//            .handle = handle,
//        };
//    }

//    fn deinit(self: *Surface, instance: *const Instance) void {
//        instance.wrapper.destroySurfaceKHR(instance.handle, self.handle, null);
//    }
//};

//pub const PhysicalDevice = struct {
//    handle: vk.PhysicalDevice,
//    queue_family: u32,

//    fn init(allocator: std.mem.Allocator, instance: *const Instance, surface: *const Surface) !PhysicalDevice {
//        var physical_device_count: u32 = 0;

//        _ = try instance.wrapper.enumeratePhysicalDevices(instance.handle, &physical_device_count, null);

//        if (physical_device_count == 0)
//            return error.NoPhysicalDevices;

//        const physical_devices = try allocator.alloc(vk.PhysicalDevice, physical_device_count);
//        defer allocator.free(physical_devices);

//        _ = try instance.wrapper.enumeratePhysicalDevices(instance.handle, &physical_device_count, physical_devices.ptr);

//        var best_score: u32 = 0;
//        var best_device: ?PhysicalDevice = null;

//        for (physical_devices) |physical_device| {
//            var queue_family_count: u32 = 0;

//            instance.wrapper.getPhysicalDeviceQueueFamilyProperties(physical_device, &queue_family_count, null);

//            const queue_families = try allocator.alloc(vk.QueueFamilyProperties, queue_family_count);
//            defer allocator.free(queue_families);

//            instance.wrapper.getPhysicalDeviceQueueFamilyProperties(physical_device, &queue_family_count, queue_families.ptr);

//            for (queue_families, 0..) |queue_family, i| {
//                if (queue_family.queue_count == 0)
//                    continue;

//                if (!queue_family.queue_flags.graphics)
//                    continue;

//                const present_support = try instance.wrapper.getPhysicalDeviceSurfaceSupportKHR(physical_device, @intCast(i), surface.handle);

//                if (present_support == .false)
//                    continue;

//                const properties = instance.wrapper.getPhysicalDeviceProperties(physical_device);
//                const score = getDeviceScore(properties);

//                if (best_device == null or score > best_score) {
//                    best_score = score;
//                    best_device = .{
//                        .handle = physical_device,
//                        .queue_family = @intCast(i),
//                    };
//                }

//                break;
//            }
//        }

//        return best_device orelse error.NoSuitablePhysicalDevice;
//    }

//    fn getDeviceScore(properties: vk.PhysicalDeviceProperties) u32 {
//        return switch (properties.device_type) {
//            .discrete_gpu => 1000,
//            .integrated_gpu => 500,
//            .virtual_gpu => 100,
//            .cpu => 0,
//            else => 0,
//        };
//    }
//};

//pub const Device = struct {
//    handle: vk.Device,
//    wrapper: vk.DeviceWrapper,
//    queue: vk.Queue,

//    fn init(instance: *const Instance, physical_device: *const PhysicalDevice) !Device {
//        const priorities = [_]f32{1.0};

//        const queue_create_info = vk.DeviceQueueCreateInfo{
//            .queue_family_index = physical_device.queue_family,
//            .queue_count = 1,
//            .p_queue_priorities = &priorities,
//        };

//        const device_extensions = [_][*:0]const u8{"VK_KHR_swapchain"};

//        const device_create_info = vk.DeviceCreateInfo{
//            .queue_create_info_count = 1,
//            .p_queue_create_infos = @ptrCast(&queue_create_info),
//            .enabled_extension_count = 1,
//            .pp_enabled_extension_names = &device_extensions,
//        };

//        const handle = try instance.wrapper.createDevice(physical_device.handle, &device_create_info, null);

//        const wrapper = vk.DeviceWrapper.load(handle, instance.wrapper.dispatch.vkGetDeviceProcAddr.?);

//        const queue = wrapper.getDeviceQueue(handle, physical_device.queue_family, 0);

//        return .{
//            .handle = handle,
//            .wrapper = wrapper,
//            .queue = queue,
//        };
//    }

//    fn deinit(self: *Device) void {
//        self.wrapper.destroyDevice(self.handle, null);
//    }
//};

//pub const VulkanContext = struct {
//    instance: Instance,
//    surface: Surface,
//    physical_device: PhysicalDevice,
//    device: Device,

//    pub fn init(allocator: std.mem.Allocator, window: *glfw.Window) !VulkanContext {
//        var instance = try Instance.init();
//        errdefer instance.deinit();

//        var surface = try Surface.init(&instance, window);
//        errdefer surface.deinit(&instance);

//        const physical_device = try PhysicalDevice.init(allocator, &instance, &surface);

//        const device = try Device.init(&instance, &physical_device);
//        errdefer {
//            var mutable_device = device;
//            mutable_device.deinit();
//        }

//        return .{
//            .instance = instance,
//            .surface = surface,
//            .physical_device = physical_device,
//            .device = device,
//        };
//    }

//    pub fn deinit(self: *VulkanContext) void {
//        self.device.deinit();
//        self.surface.deinit(&self.instance);
//        self.instance.deinit();
//    }
//};
