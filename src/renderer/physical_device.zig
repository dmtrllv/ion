const std = @import("std");
const vk = @import("vulkan");

const Instance = @import("instance.zig").Instance;
const Surface = @import("surface.zig").Surface;

pub const PhysicalDevice = struct {
    handle: vk.PhysicalDevice,
    queue_family: u32,

    pub fn init(allocator: std.mem.Allocator, instance: *const Instance, surface: *const Surface) !PhysicalDevice {
        var physical_device_count: u32 = 0;

        _ = try instance.wrapper.enumeratePhysicalDevices(instance.handle, &physical_device_count, null);

        if (physical_device_count == 0)
            return error.NoPhysicalDevices;

        const physical_devices = try allocator.alloc(vk.PhysicalDevice, physical_device_count);
        defer allocator.free(physical_devices);

        _ = try instance.wrapper.enumeratePhysicalDevices(instance.handle, &physical_device_count, physical_devices.ptr);

        var best_score: u32 = 0;
        var best_device: ?PhysicalDevice = null;

        for (physical_devices) |physical_device| {
            var queue_family_count: u32 = 0;

            instance.wrapper.getPhysicalDeviceQueueFamilyProperties(physical_device, &queue_family_count, null);

            const queue_families = try allocator.alloc(vk.QueueFamilyProperties, queue_family_count);
            defer allocator.free(queue_families);

            instance.wrapper.getPhysicalDeviceQueueFamilyProperties(physical_device, &queue_family_count, queue_families.ptr);

            for (queue_families, 0..) |queue_family, i| {
                if (queue_family.queue_count == 0)
                    continue;

                if (!queue_family.queue_flags.graphics)
                    continue;

                const present_support = try instance.wrapper.getPhysicalDeviceSurfaceSupportKHR(physical_device, @intCast(i), surface.handle);

                if (present_support == .false)
                    continue;

                var driver_properties: vk.PhysicalDeviceDriverProperties = std.mem.zeroes(vk.PhysicalDeviceDriverProperties);
                driver_properties.s_type = .physical_device_driver_properties;

                var properties2: vk.PhysicalDeviceProperties2 = .{
                    .s_type = .physical_device_properties_2,
                    .p_next = @ptrCast(&driver_properties),
                    .properties = std.mem.zeroes(vk.PhysicalDeviceProperties),
                };

                instance.wrapper.getPhysicalDeviceProperties2(physical_device, &properties2);

                const properties = properties2.properties;
                const score = getDeviceScore(properties, driver_properties);

                std.log.info("GPU: {s} (type: {}, vendor: 0x{x}, device: 0x{x}) score: {any}", .{
                    std.mem.sliceTo(&properties.device_name, 0),
                    properties.device_type,
                    properties.vendor_id,
                    properties.device_id,
                    score,
                });

                if (best_device == null or score > best_score) {
                    best_score = score;
                    best_device = .{
                        .handle = physical_device,
                        .queue_family = @intCast(i),
                    };
                }

                break;
            }
        }

        std.process.exit(0);

        return best_device orelse error.NoSuitablePhysicalDevice;
    }

    fn getDeviceScore(properties: vk.PhysicalDeviceProperties, driver: vk.PhysicalDeviceDriverProperties) u32 {
        const device_score: u32 = switch (properties.device_type) {
            .discrete_gpu => 1000,
            .integrated_gpu => 500,
            .virtual_gpu => 100,
            .cpu => 0,
            else => 0,
        };

        const driver_score: u32 = switch (driver.driver_id) {
            .mesa_dozen => 0,
            else => 100,
        };

        return device_score + driver_score;
    }
};
