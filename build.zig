const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const utils = b.createModule(.{
        .root_source_file = b.path("src/utils/root.zig"),
        .target = target,
        .optimize = optimize,
    });

    const ecs = b.createModule(.{
        .root_source_file = b.path("src/ecs/root.zig"),
        .target = target,
        .optimize = optimize,
    });

    ecs.addImport("utils", utils);

    const platform = b.createModule(.{
        .root_source_file = b.path("src/platform/root.zig"),
        .target = target,
        .optimize = optimize,
    });

    platform.addImport("utils", utils);
    platform.addImport("ecs", ecs);

    const renderer = b.createModule(.{
        .root_source_file = b.path("src/renderer/root.zig"),
        .target = target,
        .optimize = optimize,
    });

    renderer.addImport("utils", utils);
    renderer.addImport("ecs", ecs);
    renderer.addImport("platform", platform);

    const exe = b.addExecutable(.{
        .name = "ion",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = target,
            .optimize = optimize,
            .link_libc = true,
            .imports = &.{
                .{ .name = "utils", .module = utils },
                .{ .name = "ecs", .module = ecs },
                .{ .name = "platform", .module = platform },
                .{ .name = "renderer", .module = renderer },
            },
        }),
    });

    const vulkan_headers = b.dependency("vulkan_headers", .{});

    const vulkan = b.dependency("vulkan", .{
        .registry = vulkan_headers.path("registry/vk.xml"),
    }).module("vulkan-zig");

    exe.root_module.addImport("vulkan", vulkan);

    if (target.result.os.tag == .windows) {
        const sdk = b.graph.environ_map.get("VULKAN_SDK") orelse
            @panic("VULKAN_SDK environment variable is not set!");

        const lib_dir = std.fs.path.join(b.allocator, &.{
            sdk,
            if (target.result.cpu.arch == .x86) "Lib32" else "Lib",
        }) catch @panic("Out of memory!");

        exe.root_module.addLibraryPath(.{
            .cwd_relative = lib_dir,
        });

        exe.root_module.linkSystemLibrary("vulkan-1", .{});
    } else {
        exe.root_module.linkSystemLibrary("vulkan", .{});
    }

    const zglfw = b.dependency("zglfw", .{
        .target = target,
        .optimize = optimize,
        .import_vulkan = true,
    });

    const zglfw_mod = zglfw.module("root");
    zglfw_mod.addImport("vulkan", vulkan);

    platform.addImport("zglfw", zglfw_mod);
    platform.linkLibrary(zglfw.artifact("glfw"));

    renderer.addImport("vulkan", vulkan);

    b.installArtifact(exe);

    const run_step = b.step("run", "Run the app");
    const run_cmd = b.addRunArtifact(exe);
    run_step.dependOn(&run_cmd.step);
    run_cmd.step.dependOn(b.getInstallStep());
    run_cmd.addPassthruArgs();
}
