const std = @import("std");

const getFunctionName = @import("utils").types.getFunctionName;

const Schedule = @import("schedule.zig").Schedule;
const SchedulePoint = @import("schedule.zig").SchedulePoint;
const SystemId = @import("system.zig").SystemId;
const System = @import("system.zig").System;
const QueryInfo = @import("query.zig").QueryInfo;
const ComponentInfo = @import("component.zig").ComponentInfo;
const ComponentId = @import("component.zig").ComponentId;
const Arch = @import("arch.zig").Arch;
const Platform = @import("platform.zig").Platform;
const ResourceInfo = @import("resource.zig").ResourceInfo;
const ResourceAccess = @import("resource.zig").ResourceAccess;
const argsType = @import("system.zig").argsType;
const AppWorld = @import("world.zig").AppWorld;
const ResourceCtx = @import("resource.zig").ResourceCtx;

const validateSystem = @import("system.zig").validateSystem;
const createSystem = @import("system.zig").createSystem;
const isResource = @import("resource.zig").isResource;
const hasResourceDeinit = @import("resource.zig").hasResourceDeinit;
const isQuery = @import("query.zig").isQuery;

const validateQuery = @import("query.zig").validateQuery;

const log = std.log.scoped(.ecs);

const EntityLayout = struct {
    arch: *Arch,
    component_indices: []usize,
};

pub fn App(comptime PlatformImpl: type) type {
    const Impl = InternalApp(Platform(PlatformImpl));

    return opaque {
        const Self = @This();

        fn impl(self: *Self) *Impl {
            return @ptrCast(@alignCast(self));
        }

        pub fn deinit(self: *Self) void {
            const app = self.impl();
            const root_allocator = app.root_allocator;

            app.deinit();
            root_allocator.destroy(app);
        }

        pub fn register(self: *Self, schedule: anytype, comptime system: anytype) !SystemId {
            return self.impl().register(schedule, system);
        }

        pub fn initResource(self: *Self, comptime ResourceType: type) anyerror!*ResourceType {
            return self.impl().initResource(ResourceType);
        }

        pub fn registerResource(self: *Self, comptime ResourceType: type, resource: ResourceType) anyerror!*ResourceType {
            return self.impl().registerResource(ResourceType, resource);
        }

        pub fn run(self: *Self) !void {
            return self.impl().run();
        }
    };
}

pub fn createApp(comptime PlatformImpl: type, config: ?Platform(PlatformImpl).Config, io: std.Io) !*App(PlatformImpl) {
    const allocator = std.heap.smp_allocator;

    const Impl = InternalApp(Platform(PlatformImpl));

    const app = try allocator.create(Impl);
    errdefer allocator.destroy(app);

    app.* = try Impl.init(io, allocator, config);
    errdefer app.deinit();

    const World = AppWorld(PlatformImpl);
    const world = try World.create(allocator, app);

    _ = try app.registerResourcePtr(World, world);

    return @ptrCast(app);
}

pub fn InternalApp(comptime PlatformType: type) type {
    const OrderingEdge = struct {
        from: SystemId,
        to: SystemId,
    };

    return struct {
        const Self = @This();

        const ResourceCtxImpl = struct {
            const Ctx = @This();

            app: *Self,

            pub fn register(self: *ResourceCtxImpl.Ctx, schedule: anytype, comptime system: anytype) !SystemId {
                return self.app.register(schedule, system);
            }

            pub fn initResource(self: *ResourceCtxImpl.Ctx, comptime ResourceType: type) anyerror!*ResourceType {
                return self.app.initResource(ResourceType);
            }

            pub fn registerResource(self: *ResourceCtxImpl.Ctx, comptime ResourceType: type, resource: ResourceType) anyerror!*ResourceType {
                return self.app.registerResource(ResourceType, resource);
            }

            pub fn getResource(self: *ResourceCtxImpl.Ctx, comptime ResourceType: type) anyerror!*ResourceType {
                return self.app.getResource(ResourceType) orelse
                    return error.ResourceNotRegistered;
            }

            pub fn allocator(self: *ResourceCtxImpl.Ctx) std.mem.Allocator {
                return self.app.root_allocator;
            }

            pub fn io(self: *ResourceCtxImpl.Ctx) std.Io {
                return self.app.io;
            }
        };

        const Ctx = ResourceCtx(ResourceCtxImpl);

        io: std.Io,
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
        system_count: u32 = 0,
        ordering_edges: std.ArrayList(OrderingEdge) = .empty,
        root_allocator: std.mem.Allocator,

        pub fn init(io: std.Io, root_allocator: std.mem.Allocator, config: ?PlatformType.Config) !Self {
            var self: Self = .{
                .io = io,
                .platform = undefined,
                .arena = std.heap.ArenaAllocator.init(root_allocator),
                .schedules = @splat(@splat(.empty)),
                .root_allocator = root_allocator,
            };
            errdefer self.arena.deinit();

            self.platform = try PlatformType.init(&self, config);

            return self;
        }

        pub fn deinit(self: *Self) void {
            var iter = self.resources.iterator();
            while (iter.next()) |r| {
                const info = r.value_ptr.*;
                if (info.deinit) |deinit_resource| {
                    deinit_resource(info.ptr);
                }
            }
            self.platform.deinit();
            self.arena.deinit();
        }

        pub fn arenaAllocator(self: *Self) std.mem.Allocator {
            return self.arena.allocator();
        }

        pub fn register(self: *Self, schedule: anytype, comptime system: anytype) anyerror!SystemId {
            if (@typeInfo(@TypeOf(system)) != .@"fn")
                @compileError("Expected a function!");

            const fn_info = @typeInfo(@TypeOf(system)).@"fn";

            validateSystem(fn_info);

            const gpa = self.arenaAllocator();
            const Args = argsType(fn_info);

            const args = try gpa.create(Args);

            var query: ?*QueryInfo = null;
            var resource_count: usize = 0;

            inline for (fn_info.param_types) |param_type| {
                const T = param_type orelse
                    @compileError("System parameters cannot be generic!");

                if (comptime isQuery(T)) {
                    query = try self.registerQuery(T);
                } else if (comptime isResource(T)) {
                    resource_count += 1;
                }
            }

            const resources = try gpa.alloc(ResourceAccess, resource_count);

            var resource_index: usize = 0;

            inline for (fn_info.param_types, 0..) |param_type, i| {
                const T = param_type orelse
                    @compileError("System parameters cannot be generic!");

                if (comptime isQuery(T)) {
                    args.*[i] = .{
                        .info = query.?,
                    };
                } else if (comptime isResource(T)) {
                    const pointer_info = @typeInfo(T).pointer;
                    const ResourceType = pointer_info.child;
                    const name = @typeName(ResourceType);

                    const resource = self.getResource(ResourceType) orelse
                        if (comptime @hasDecl(ResourceType, "init"))
                            try self.initResource(ResourceType)
                        else
                            return error.ResourceNotRegistered;

                    const info = self.resources.get(name) orelse unreachable;

                    resources[resource_index] = .{
                        .info = info,
                        .mutable = !pointer_info.attrs.@"const",
                    };

                    args.*[i] = @ptrCast(resource);

                    resource_index += 1;
                }
            }

            const schedule_index = @backingInt(schedule.schedule);
            const phase_index = @backingInt(schedule.phase);

            const id: SystemId = @fromBackingInt(@intCast(self.system_count));

            log.debug("Registering System: {s}", .{getFunctionName(system)});

            try self.schedules[schedule_index][phase_index].append(
                gpa,
                .{
                    .id = id,
                    .execute = createSystem(system),
                    .schedule = schedule.schedule,
                    .phase = schedule.phase,
                    .query = query,
                    .resources = resources,
                    .args = @ptrCast(args),
                },
            );

            errdefer _ = self.schedules[schedule_index][phase_index].pop();

            const Ordering = @TypeOf(schedule.ordering);

            if (comptime @hasField(Ordering, "before")) {
                inline for (schedule.ordering.before) |target| {
                    if (@backingInt(target) >= self.system_count)
                        return error.InvalidSystemId;

                    try self.ordering_edges.append(gpa, .{
                        .from = id,
                        .to = target,
                    });
                }
            }

            if (comptime @hasField(Ordering, "after")) {
                inline for (schedule.ordering.after) |target| {
                    if (@backingInt(target) >= self.system_count)
                        return error.InvalidSystemId;

                    try self.ordering_edges.append(gpa, .{
                        .from = target,
                        .to = id,
                    });
                }
            }

            self.system_count += 1;

            return id;
        }

        fn getResource(self: *Self, comptime ResourceType: type) ?*ResourceType {
            const name = @typeName(ResourceType);

            const info = self.resources.get(name) orelse return null;
            return @ptrCast(@alignCast(info.ptr));
        }

        pub fn initResource(self: *Self, comptime ResourceType: type) anyerror!*ResourceType {
            if (!@hasDecl(ResourceType, "init"))
                @compileError("Resource type must provide init()!");

            const gpa = self.arenaAllocator();
            const name = @typeName(ResourceType);

            if (self.resources.get(name)) |info| {
                return @ptrCast(@alignCast(info.ptr));
            }

            log.debug("Registering Resource: {s}", .{name});

            const resource = try gpa.create(ResourceType);
            errdefer gpa.destroy(resource);

            const info = try gpa.create(ResourceInfo);
            errdefer gpa.destroy(info);

            var deinit_fn: ?*const fn (*anyopaque) void = null;

            if (comptime hasResourceDeinit(ResourceType)) {
                deinit_fn = struct {
                    fn call(ctx: *anyopaque) void {
                        const resource_ptr: *ResourceType = @ptrCast(@alignCast(ctx));
                        resource_ptr.deinit();
                    }
                }.call;
            }

            info.* = .{
                .ptr = @ptrCast(resource),
                .deinit = deinit_fn,
            };

            try self.resources.put(gpa, name, info);
            errdefer _ = self.resources.remove(name);

            var ctx_impl: ResourceCtxImpl = .{
                .app = self,
            };

            const ctx: *Ctx = @ptrCast(&ctx_impl);

            resource.* = try ResourceType.init(ctx);

            return resource;
        }

        pub fn registerResource(self: *Self, comptime ResourceType: type, resource: ResourceType) !*ResourceType {
            const gpa = self.arenaAllocator();
            const name = @typeName(ResourceType);

            if (self.resources.contains(name)) {
                return error.ResourceAlreadyRegistered;
            }

            log.debug("Registering Resource: {s}", .{name});

            const instance = try gpa.create(ResourceType);
            errdefer gpa.destroy(instance);

            instance.* = resource;

            const info = try gpa.create(ResourceInfo);
            errdefer gpa.destroy(info);

            var deinit_fn: ?*const fn (*anyopaque) void = null;

            if (comptime hasResourceDeinit(ResourceType)) {
                deinit_fn = struct {
                    fn call(ctx: *anyopaque) void {
                        const resource_ptr: *ResourceType = @ptrCast(@alignCast(ctx));
                        resource_ptr.deinit();
                    }
                }.call;
            }

            info.* = .{
                .ptr = instance,
                .deinit = deinit_fn,
            };

            try self.resources.put(gpa, name, info);

            return instance;
        }

        fn registerResourcePtr(self: *Self, comptime ResourceType: type, resource: *ResourceType) !*ResourceType {
            const gpa = self.arenaAllocator();
            const name = @typeName(ResourceType);

            if (self.resources.contains(name))
                return error.ResourceAlreadyRegistered;

            log.debug("Registering Resource: {s}", .{name});

            const info = try gpa.create(ResourceInfo);
            errdefer gpa.destroy(info);

            var deinit_fn: ?*const fn (*anyopaque) void = null;

            if (comptime hasResourceDeinit(ResourceType)) {
                deinit_fn = struct {
                    fn call(ctx: *anyopaque) void {
                        const resource_ptr: *ResourceType = @ptrCast(@alignCast(ctx));
                        resource_ptr.deinit();
                    }
                }.call;
            }

            info.* = .{ .ptr = @ptrCast(resource), .deinit = deinit_fn };

            try self.resources.put(gpa, name, info);

            return resource;
        }

        fn registerQuery(self: *Self, comptime QueryType: type) !*QueryInfo {
            const gpa = self.arenaAllocator();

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

            const gpa = self.arenaAllocator();

            try query.archetypes.append(gpa, arch);
            try arch.queries.append(gpa, query);
        }

        fn registerComponent(self: *Self, comptime T: type) !ComponentId {
            const name = @typeName(T);

            if (self.component_ids.get(name)) |id|
                return id;

            const gpa = self.arenaAllocator();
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

            const gpa = self.arenaAllocator();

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
            const gpa = self.arenaAllocator();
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

        pub fn run(self: *Self) !void {
            return self.platform.run(self);
        }
    };
}
