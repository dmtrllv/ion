const std = @import("std");
const getFunctionName = @import("utils").types.getFunctionName;

const Schedule = @import("schedule.zig").Schedule;
const SchedulePoint = @import("schedule.zig").SchedulePoint;
const System = @import("system.zig").System;
const SystemContext = @import("system.zig").SystemContext;
const QueryInfo = @import("query.zig").QueryInfo;
const ComponentInfo = @import("component.zig").ComponentInfo;
const ComponentId = @import("component.zig").ComponentId;
const Arch = @import("arch.zig").Arch;
const Platform = @import("platform.zig").Platform;
const PlatformConfig = @import("platform.zig").PlatformConfig;
const ResourceInfo = @import("resource.zig").ResourceInfo;

const validateQuery = @import("query.zig").validateQuery;

const log = std.log.scoped(.ecs);

const EntityLayout = struct {
    arch: *Arch,
    component_indices: []usize,
};

pub fn createApp(comptime PlatformImpl: type, config: ?PlatformConfig, allocator: std.mem.Allocator) !App(Platform(PlatformImpl)) {
    return App(Platform(PlatformImpl)).init(allocator, config);
}

pub fn App(comptime PlatformType: type) type {
    return struct {
        const Self = @This();

        platform: PlatformType,
        arena: std.heap.ArenaAllocator,
        components: std.ArrayList(ComponentInfo) = .empty,
        component_ids: std.StringHashMapUnmanaged(ComponentId) = .empty,
        entity_layouts: std.StringHashMapUnmanaged(*EntityLayout) = .empty,
        schedules: [Schedule.count][3]std.ArrayList(System),
        queries: std.ArrayList(*QueryInfo) = .empty,
        arches: std.ArrayList(std.ArrayList(*Arch)) = .empty,
        arch_index: std.AutoHashMapUnmanaged(u64, *Arch) = .empty,
        resources: std.StringHashMapUnmanaged(*ResourceInfo) = .empty,

        pub fn init(parent_allocator: std.mem.Allocator, config: ?PlatformConfig) !Self {
            var self: Self = .{
                .platform = undefined,
                .arena = std.heap.ArenaAllocator.init(parent_allocator),
                .schedules = @splat(@splat(.empty)),
            };

            self.platform = try PlatformType.init(&self, config);

            return self;
        }

        pub fn deinit(self: *Self) void {
            self.platform.deinit();
            self.arena.deinit();
        }

        fn allocator(self: *Self) std.mem.Allocator {
            return self.arena.allocator();
        }

        pub fn register(self: *Self, schedule: SchedulePoint, system: anytype) !void {
            if (@typeInfo(@TypeOf(system)) != .@"fn")
                @compileError("Expected a function!");

            const fn_info = @typeInfo(@TypeOf(system)).@"fn";

            if (fn_info.param_types.len == 0)
                @compileError("Systems must have a Query as their first argument!");

            const QueryType = fn_info.param_types[0] orelse
                @compileError("System parameters cannot be generic!");

            validateQuery(QueryType);

            const query = try self.registerQuery(QueryType);

            const schedule_index = @backingInt(schedule.schedule);
            const phase_index = @backingInt(schedule.phase);

            log.debug("Registering System: {s}", .{getFunctionName(system)});

            try self.schedules[schedule_index][phase_index].append(
                self.allocator(),
                .{
                    .system = System.init(system),
                    .schedule = schedule,
                    .query = query,
                },
            );
        }

        pub fn registerResource(self: *Self, comptime ResourceType: type) !*ResourceType {
            const gpa = self.allocator();
            const name = @typeName(ResourceType);

            const resource = try gpa.create(ResourceType);
            resource.* = ResourceType.init();

            errdefer gpa.destroy(resource);

            const info = try gpa.create(ResourceInfo);
            info.* = .{ .ptr = resource };

            try self.resources.put(gpa, name, info);

            return resource;
        }

        fn registerQuery(self: *Self, comptime QueryType: type) !*QueryInfo {
            const gpa = self.allocator();

            const query = try gpa.create(QueryInfo);
            query.* = .{};

            inline for (QueryType.component_types) |com| {
                const info = @typeInfo(com).pointer;
                const ComponentType = info.child;

                const id = try self.registerComponent(ComponentType);

                try query.components.append(gpa, .{
                    .id = id,
                    .mutable = !info.attrs.@"const",
                });

                query.bitmask |= @as(u64, 1) << @intCast(id);
            }

            try self.queries.append(gpa, query);

            for (self.arches.items) |group| {
                for (group.items) |existing_arch| {
                    try self.linkQueryArch(query, existing_arch);
                }
            }

            return query;
        }

        fn linkQueryArch(self: *Self, query: *QueryInfo, arch: *Arch) !void {
            if (!arch.matches(query))
                return;

            const gpa = self.allocator();

            try query.archetypes.append(gpa, arch);
            try arch.queries.append(gpa, query);
        }

        fn registerComponent(self: *Self, comptime T: type) !ComponentId {
            const name = @typeName(T);

            if (self.component_ids.get(name)) |id|
                return id;

            const gpa = self.allocator();
            const id: ComponentId = @intCast(self.components.items.len);

            log.debug("Registering Component: {s}", .{name});

            try self.components.append(
                gpa,
                ComponentInfo.init(id, T),
            );

            errdefer _ = self.components.pop();

            try self.component_ids.put(gpa, name, id);

            return id;
        }

        fn getArch(self: *Self, components: anytype) !*Arch {
            if (components.len == 0)
                return error.EmptyArchetype;

            const gpa = self.allocator();

            var bitmask: u64 = 0;
            var component_ids: [components.len]ComponentId = undefined;

            inline for (components, 0..) |component, i| {
                const id = try self.registerComponent(@TypeOf(component));
                const bit = @as(u64, 1) << @intCast(id);

                if ((bitmask & bit) != 0)
                    return error.DuplicateComponent;

                bitmask |= bit;
                component_ids[i] = id;
            }

            if (self.arch_index.get(bitmask)) |existing_arch|
                return existing_arch;

            const idx = components.len - 1;

            while (self.arches.items.len <= idx) {
                try self.arches.append(gpa, .empty);
            }

            var arch_components: std.ArrayList(ComponentInfo) = .empty;

            for (component_ids) |id| {
                try arch_components.append(
                    gpa,
                    self.components.items[@intCast(id)],
                );
            }

            const arch = try gpa.create(Arch);
            arch.* = Arch.init(gpa, bitmask, arch_components);

            try self.arches.items[idx].append(gpa, arch);
            errdefer _ = self.arches.items[idx].pop();

            try self.arch_index.put(gpa, bitmask, arch);

            for (self.queries.items) |query| {
                try self.linkQueryArch(query, arch);
            }

            return arch;
        }

        fn getEntityLayout(self: *Self, components: anytype) !*EntityLayout {
            const gpa = self.allocator();
            const type_name = @typeName(@TypeOf(components));

            if (self.entity_layouts.get(type_name)) |layout|
                return layout;

            const arch = try self.getArch(components);

            const layout = try gpa.create(EntityLayout);
            layout.arch = arch;
            layout.component_indices = try gpa.alloc(usize, components.len);

            inline for (components, 0..) |component, i| {
                const id = try self.registerComponent(@TypeOf(component));

                layout.component_indices[i] = arch.componentIndex(id) orelse
                    unreachable;
            }

            try self.entity_layouts.put(gpa, type_name, layout);

            return layout;
        }

        pub fn entity(self: *Self, components: anytype) !usize {
            const layout = try self.getEntityLayout(components);

            return layout.arch.alloc(
                components,
                layout.component_indices,
            );
        }

        pub fn executeSchedule(self: *Self, schedule: SchedulePoint) !void {
            const schedule_index = @backingInt(schedule.schedule);
            const phase_index = @backingInt(schedule.phase);

            var context = SystemContext{};

            for (self.schedules[schedule_index][phase_index].items) |system| {
                for (self.arches.items) |group| {
                    for (group.items) |arch| {
                        arch.compact();
                    }
                }

                system.system(&context, system.query);
            }
        }

        pub fn run(self: *Self) void {
            self.platform.run(self);
        }
    };
}
