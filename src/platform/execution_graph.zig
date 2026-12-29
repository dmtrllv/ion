const std = @import("std");

const SystemId = @import("ecs").SystemId;
const Schedule = @import("ecs").Schedule;
const SchedulePhase = @import("ecs").SchedulePhase;

const ThreadPool = @import("thread_pool.zig").ThreadPool;

const Node = struct {
    id: SystemId,
    execute: *const fn (*anyopaque) anyerror!void,
    args: *anyopaque,
    indegree: u32 = 0,
};

const Edge = struct {
    from: u32,
    to: u32,
};

fn queriesConflict(a: anytype, b: anytype) bool {
    for (a.components.items) |component_a| {
        for (b.components.items) |component_b| {
            if (component_a.id == component_b.id and
                (component_a.mutable or component_b.mutable))
            {
                return true;
            }
        }
    }

    return false;
}

fn resourcesConflict(a: anytype, b: anytype) bool {
    for (a) |resource_a| {
        for (b) |resource_b| {
            if (resource_a.info == resource_b.info and
                (resource_a.mutable or resource_b.mutable))
            {
                return true;
            }
        }
    }

    return false;
}

fn systemsConflict(a: anytype, b: anytype) bool {
    if (a.query) |query_a| {
        if (b.query) |query_b| {
            if (queriesConflict(query_a, query_b))
                return true;
        }
    }

    return resourcesConflict(a.resources, b.resources);
}

fn hasPath(edges: []const Edge, node_count: usize, from: u32, to: u32, visited: []bool, stack: []u32) bool {
    @memset(visited, false);

    var stack_len: usize = 1;
    stack[0] = from;
    visited[from] = true;

    while (stack_len > 0) {
        stack_len -= 1;
        const current = stack[stack_len];

        if (current == to)
            return true;

        for (edges) |edge| {
            if (edge.from != current or visited[edge.to])
                continue;

            visited[edge.to] = true;

            if (stack_len >= node_count)
                unreachable;

            stack[stack_len] = edge.to;
            stack_len += 1;
        }
    }

    return false;
}

const PhaseGraph = struct {
    nodes: std.ArrayList(Node) = .empty,
    edges: std.ArrayList(Edge) = .empty,
    execution_order: std.ArrayList(u32) = .empty,
    batch_ends: std.ArrayList(usize) = .empty,

    fn init(app: anytype, schedule: Schedule, phase: SchedulePhase) !PhaseGraph {
        const allocator = app.arenaAllocator();

        var graph: PhaseGraph = .{};

        const schedule_index = @backingInt(schedule);
        const phase_index = @backingInt(phase);

        const systems = app.schedules[schedule_index][phase_index].items;

        for (systems) |system| {
            try graph.nodes.append(allocator, .{
                .id = system.id,
                .execute = system.execute,
                .args = system.args,
            });
        }

        const invalid_index = std.math.maxInt(u32);

        const id_to_node = try allocator.alloc(u32, app.system_count);
        @memset(id_to_node, invalid_index);

        for (graph.nodes.items, 0..) |node, i| {
            id_to_node[@backingInt(node.id)] = @intCast(i);
        }

        for (app.ordering_edges.items) |edge| {
            const from_id = @backingInt(edge.from);
            const to_id = @backingInt(edge.to);

            if (from_id >= app.system_count or to_id >= app.system_count)
                return error.InvalidSystemId;

            const from = id_to_node[from_id];
            const to = id_to_node[to_id];

            if (from == invalid_index and to == invalid_index)
                continue;

            if (from == invalid_index or to == invalid_index)
                return error.CrossScheduleOrdering;

            try graph.edges.append(allocator, .{
                .from = from,
                .to = to,
            });

            graph.nodes.items[to].indegree += 1;
        }

        const path_visited = try allocator.alloc(bool, graph.nodes.items.len);
        const path_stack = try allocator.alloc(u32, graph.nodes.items.len);

        for (systems, 0..) |system_a, i| {
            for (systems[i + 1 ..], i + 1..) |system_b, j| {
                if (!systemsConflict(system_a, system_b))
                    continue;

                const from: u32 = @intCast(i);
                const to: u32 = @intCast(j);

                if (hasPath(graph.edges.items, graph.nodes.items.len, from, to, path_visited, path_stack)) {
                    continue;
                }

                if (hasPath(graph.edges.items, graph.nodes.items.len, to, from, path_visited, path_stack)) {
                    continue;
                }

                try graph.edges.append(allocator, .{
                    .from = from,
                    .to = to,
                });

                graph.nodes.items[to].indegree += 1;
            }
        }

        const indegrees = try allocator.alloc(u32, graph.nodes.items.len);

        for (graph.nodes.items, 0..) |node, i| {
            indegrees[i] = node.indegree;
        }

        var current: std.ArrayList(u32) = .empty;
        var next: std.ArrayList(u32) = .empty;

        for (indegrees, 0..) |indegree, i| {
            if (indegree == 0) {
                try current.append(allocator, @intCast(i));
            }
        }

        var visited_count: usize = 0;

        while (current.items.len > 0) {
            for (current.items) |node_index| {
                try graph.execution_order.append(allocator, node_index);
                visited_count += 1;
            }

            try graph.batch_ends.append(
                allocator,
                graph.execution_order.items.len,
            );

            for (current.items) |node_index| {
                for (graph.edges.items) |edge| {
                    if (edge.from != node_index)
                        continue;

                    indegrees[edge.to] -= 1;

                    if (indegrees[edge.to] == 0) {
                        try next.append(allocator, edge.to);
                    }
                }
            }

            std.mem.swap(std.ArrayList(u32), &current, &next);

            next.clearRetainingCapacity();
        }

        if (visited_count != graph.nodes.items.len)
            return error.DependencyCycle;

        return graph;
    }

    fn execute(self: *PhaseGraph, thread_pool: *ThreadPool, allocator: std.mem.Allocator) !void {
        var jobs: std.ArrayList(ThreadPool.Job) = .empty;
        defer jobs.deinit(allocator);

        var start: usize = 0;

        for (self.batch_ends.items) |end| {
            jobs.clearRetainingCapacity();

            for (self.execution_order.items[start..end]) |node_index| {
                const node = self.nodes.items[node_index];

                try jobs.append(allocator, .{
                    .execute = node.execute,
                    .args = node.args,
                });
            }

            try thread_pool.run(jobs.items);

            start = end;
        }
    }
};

pub const ExecutionGraph = struct {
    graphs: [Schedule.count][SchedulePhase.count]PhaseGraph,

    pub fn init(app: anytype) !ExecutionGraph {
        var self: ExecutionGraph = .{
            .graphs = @splat(@splat(.{})),
        };

        for (0..Schedule.count) |schedule_index| {
            const schedule: Schedule = @fromBackingInt(@intCast(schedule_index));

            for (0..SchedulePhase.count) |phase_index| {
                const phase: SchedulePhase = @fromBackingInt(@intCast(phase_index));

                self.graphs[schedule_index][phase_index] = try PhaseGraph.init(
                    app,
                    schedule,
                    phase,
                );
            }
        }

        return self;
    }

    pub fn execute(self: *ExecutionGraph, schedule: Schedule, phase: SchedulePhase, thread_pool: *ThreadPool, allocator: std.mem.Allocator) !void {
        const schedule_index = @backingInt(schedule);
        const phase_index = @backingInt(phase);

        try self.graphs[schedule_index][phase_index].execute(
            thread_pool,
            allocator,
        );
    }
};
