const std = @import("std");

const ComponentInfo = @import("component.zig").ComponentInfo;
const ComponentId = @import("component.zig").ComponentId;
const QueryInfo = @import("query.zig").QueryInfo;

const BLOCK_CAPACITY = 1024;

pub const Arch = struct {
    allocator: std.mem.Allocator,
    components: std.ArrayList(ComponentInfo),
    blocks: std.ArrayList(ArchBlock),
    queries: std.ArrayList(*QueryInfo) = .empty,
    bitmask: u64,
    free_slot_count: usize = 0,

    pub fn init(allocator: std.mem.Allocator, bitmask: u64, components: std.ArrayList(ComponentInfo)) Arch {
        return .{
            .allocator = allocator,
            .components = components,
            .blocks = .empty,
            .bitmask = bitmask,
        };
    }

    pub fn matches(self: *const Arch, query: *const QueryInfo) bool {
        return (self.bitmask & query.bitmask) == query.bitmask;
    }

    fn nextFreeEntity(self: *Arch) !usize {
        if (self.free_slot_count > 0) {
            for (self.blocks.items, 0..) |*block, i| {
                if (block.free_slots.pop()) |slot| {
                    self.free_slot_count -= 1;
                    return i * BLOCK_CAPACITY + slot;
                }
            }

            unreachable;
        }

        if (self.blocks.items.len > 0) {
            const block_index = self.blocks.items.len - 1;
            const block = &self.blocks.items[block_index];

            if (block.top_ptr < BLOCK_CAPACITY) {
                const slot = block.top_ptr;
                block.top_ptr += 1;

                return block_index * BLOCK_CAPACITY + slot;
            }
        }

        const block = try ArchBlock.init(self.allocator, self.components);
        try self.blocks.append(self.allocator, block);

        const block_index = self.blocks.items.len - 1;
        self.blocks.items[block_index].top_ptr = 1;

        return block_index * BLOCK_CAPACITY;
    }

    pub fn alloc(self: *Arch, components: anytype, component_indices: []const usize) !usize {
        if (components.len != self.components.items.len or
            component_indices.len != components.len)
        {
            return error.ComponentCountMismatch;
        }

        const entity = try self.nextFreeEntity();

        const block_index = entity / BLOCK_CAPACITY;
        const slot = entity % BLOCK_CAPACITY;
        const block = &self.blocks.items[block_index];

        inline for (components, 0..) |component, i| {
            const component_index = component_indices[i];
            const info = self.components.items[component_index];

            const dst = block.columns.items[component_index].ptr + slot * info.size;
            const src: [*]const u8 = @ptrCast(&component);

            @memcpy(dst[0..info.size], src[0..info.size]);
        }

        return entity;
    }

    fn isFree(block: *const ArchBlock, slot: usize) bool {
        for (block.free_slots.items) |free_slot| {
            if (free_slot == slot)
                return true;
        }

        return false;
    }

    pub fn compact(self: *Arch) void {
        if (self.blocks.items.len == 0) {
            self.free_slot_count = 0;
            return;
        }

        const last = self.blocks.items[self.blocks.items.len - 1];
        const end = (self.blocks.items.len - 1) * BLOCK_CAPACITY + last.top_ptr;

        var live_count: usize = 0;

        for (self.blocks.items) |block| {
            live_count += block.top_ptr - block.free_slots.items.len;
        }

        var dst: usize = 0;
        var src = end;

        while (dst < live_count and dst < src) {
            const dst_block_index = dst / BLOCK_CAPACITY;
            const dst_slot = dst % BLOCK_CAPACITY;
            const dst_block = &self.blocks.items[dst_block_index];

            if (dst_slot < dst_block.top_ptr and !isFree(dst_block, dst_slot)) {
                dst += 1;
                continue;
            }

            src -= 1;

            const src_block_index = src / BLOCK_CAPACITY;
            const src_slot = src % BLOCK_CAPACITY;
            const src_block = &self.blocks.items[src_block_index];

            if (src_slot >= src_block.top_ptr or isFree(src_block, src_slot))
                continue;

            for (self.components.items, 0..) |component, i| {
                const size = component.size;
                const src_ptr = src_block.columns.items[i].ptr + src_slot * size;
                const dst_ptr = dst_block.columns.items[i].ptr + dst_slot * size;

                @memcpy(dst_ptr[0..size], src_ptr[0..size]);
            }

            dst += 1;
        }

        var remaining = live_count;

        for (self.blocks.items) |*block| {
            block.top_ptr = @min(remaining, BLOCK_CAPACITY);
            block.free_slots.items.len = 0;
            remaining -= block.top_ptr;
        }

        const used_blocks = (live_count + BLOCK_CAPACITY - 1) / BLOCK_CAPACITY;
        self.blocks.items.len = used_blocks;

        self.free_slot_count = 0;
    }

    pub fn componentIndex(self: *const Arch, id: ComponentId) ?usize {
        for (self.components.items, 0..) |component, i| {
            if (component.id == id)
                return i;
        }

        return null;
    }

    pub fn blockCount(self: *const Arch) usize {
        return self.blocks.items.len;
    }

    pub fn blockTop(self: *const Arch, block_index: usize) usize {
        return self.blocks.items[block_index].top_ptr;
    }

    pub fn componentPtr(
        self: *Arch,
        block_index: usize,
        slot: usize,
        component_index: usize,
    ) [*]u8 {
        const info = self.components.items[component_index];

        return self.blocks.items[block_index].columns.items[component_index].ptr + slot * info.size;
    }
};

const ArchBlock = struct {
    columns: std.ArrayList([]u8),
    top_ptr: usize = 0,
    free_slots: std.ArrayList(usize) = .empty,

    pub fn init(allocator: std.mem.Allocator, components: std.ArrayList(ComponentInfo)) !ArchBlock {
        var block = ArchBlock{
            .columns = .empty,
        };

        for (components.items) |component| {
            const size = std.math.mul(usize, component.size, BLOCK_CAPACITY) catch
                return error.OutOfMemory;

            const alignment = std.mem.Alignment.fromByteUnits(component.alignment);

            const ptr = allocator.rawAlloc(
                size,
                alignment,
                @returnAddress(),
            ) orelse return error.OutOfMemory;

            try block.columns.append(
                allocator,
                ptr[0..size],
            );
        }

        return block;
    }
};
