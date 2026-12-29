const std = @import("std");

pub const ThreadPool = struct {
    pub const Job = struct {
        execute: *const fn (*anyopaque) anyerror!void,
        args: *anyopaque,
    };

    const State = struct {
        io: std.Io,
        mutex: std.Io.Mutex = .init,
        condition: std.Io.Condition = .init,
        shutdown: bool = false,
        generation: u64 = 0,
        jobs: []const Job = &.{},
        next_job: std.atomic.Value(usize) = .init(0),
        remaining: std.atomic.Value(usize) = .init(0),
        workers_remaining: usize = 0,
        failure: ?anyerror = null,
    };

    state: *State,
    threads: []std.Thread,

    pub fn init(io: std.Io, allocator: std.mem.Allocator, count: usize) !ThreadPool {
        const state = try allocator.create(State);
        state.* = .{
            .io = io,
        };

        errdefer allocator.destroy(state);

        const threads = try allocator.alloc(std.Thread, count);
        errdefer allocator.free(threads);

        var started: usize = 0;

        errdefer {
            state.mutex.lockUncancelable(io);
            state.shutdown = true;
            state.condition.broadcast(io);
            state.mutex.unlock(io);

            for (threads[0..started]) |thread| {
                thread.join();
            }
        }

        for (threads) |*thread| {
            thread.* = try std.Thread.spawn(.{}, worker, .{state});
            started += 1;
        }

        return .{
            .state = state,
            .threads = threads,
        };
    }

    pub fn deinit(self: *ThreadPool) void {
        const state = self.state;

        state.mutex.lockUncancelable(state.io);
        state.shutdown = true;
        state.condition.broadcast(state.io);
        state.mutex.unlock(state.io);

        for (self.threads) |thread| {
            thread.join();
        }
    }

    pub fn run(self: *ThreadPool, jobs: []const Job) !void {
        if (jobs.len == 0)
            return;

        const state = self.state;

        state.mutex.lockUncancelable(state.io);

        state.jobs = jobs;
        state.next_job.store(0, .monotonic);
        state.remaining.store(jobs.len, .release);
        state.workers_remaining = self.threads.len;
        state.failure = null;

        state.generation += 1;
        state.condition.broadcast(state.io);

        const batch = state.jobs;

        state.mutex.unlock(state.io);

        executeAvailable(state, batch);

        state.mutex.lockUncancelable(state.io);

        while (state.remaining.load(.acquire) != 0 or state.workers_remaining != 0) {
            state.condition.waitUncancelable(state.io, &state.mutex);
        }

        const failure = state.failure;
        state.failure = null;

        state.mutex.unlock(state.io);

        if (failure) |err|
            return err;
    }

    fn worker(state: *State) void {
        var generation: u64 = 0;

        while (true) {
            state.mutex.lockUncancelable(state.io);

            while (!state.shutdown and state.generation == generation) {
                state.condition.waitUncancelable(state.io, &state.mutex);
            }

            if (state.shutdown) {
                state.mutex.unlock(state.io);
                return;
            }

            generation = state.generation;

            const batch = state.jobs;

            state.mutex.unlock(state.io);

            executeAvailable(state, batch);

            state.mutex.lockUncancelable(state.io);
            state.workers_remaining -= 1;
            state.condition.broadcast(state.io);
            state.mutex.unlock(state.io);
        }
    }

    fn executeAvailable(state: *State, jobs: []const Job) void {
        while (true) {
            const index = state.next_job.fetchAdd(1, .monotonic);

            if (index >= jobs.len)
                return;

            const job = jobs[index];

            job.execute(job.args) catch |err| {
                state.mutex.lockUncancelable(state.io);

                if (state.failure == null)
                    state.failure = err;

                state.mutex.unlock(state.io);
            };

            if (state.remaining.fetchSub(1, .acq_rel) == 1) {
                state.mutex.lockUncancelable(state.io);
                state.condition.broadcast(state.io);
                state.mutex.unlock(state.io);
            }
        }
    }
};
