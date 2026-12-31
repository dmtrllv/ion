const vk = @import("vulkan");

const Device = @import("device.zig").Device;

pub const FrameContext = struct {
    command_buffer: vk.CommandBuffer,
    image_available: vk.Semaphore,
    render_finished: vk.Semaphore,
    in_flight: vk.Fence,

    pub fn init(device: *Device, command_pool: *vk.CommandPool) !FrameContext {
        const semaphore_info = vk.SemaphoreCreateInfo{};

        const image_available = try device.wrapper.createSemaphore(device.handle, &semaphore_info, null);
        errdefer device.wrapper.destroySemaphore(device.handle, image_available, null);

        const render_finished = try device.wrapper.createSemaphore(device.handle, &semaphore_info, null);
        errdefer device.wrapper.destroySemaphore(device.handle, render_finished, null);

        const fence_info = vk.FenceCreateInfo{
            .flags = .{
                .signaled = true,
            },
        };

        const in_flight = try device.wrapper.createFence(device.handle, &fence_info, null);
        errdefer device.wrapper.destroyFence(device.handle, in_flight, null);

        const command_buffer_info = vk.CommandBufferAllocateInfo{
            .command_pool = command_pool.*,
            .level = .primary,
            .command_buffer_count = 1,
        };

        var command_buffer: vk.CommandBuffer = undefined;
        try device.wrapper.allocateCommandBuffers(device.handle, &command_buffer_info, @ptrCast(&command_buffer));

        return .{
            .command_buffer = command_buffer,
            .image_available = image_available,
            .render_finished = render_finished,
            .in_flight = in_flight,
        };
    }

    pub fn deinit(self: *FrameContext, device: *Device, command_pool: *vk.CommandPool) void {
        device.wrapper.freeCommandBuffers(device.handle, command_pool.*, &.{self.command_buffer});
        device.wrapper.destroySemaphore(device.handle, self.image_available, null);
        device.wrapper.destroySemaphore(device.handle, self.render_finished, null);
        device.wrapper.destroyFence(device.handle, self.in_flight, null);
    }
};
