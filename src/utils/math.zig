const std = @import("std");

pub const Vec2 = struct {
    x: f32 = 0,
    y: f32 = 0,

    pub fn init(x: f32, y: f32) Vec2 {
        return .{
            .x = x,
            .y = y,
        };
    }

    pub fn zero() Vec2 {
        return .{};
    }

    pub fn one() Vec2 {
        return .{
            .x = 1,
            .y = 1,
        };
    }

    pub fn format(self: *const Vec2, writer: *std.Io.Writer) std.Io.Writer.Error!void {
        try writer.print("Vec2({d:.3}, {d:.3})", .{
            self.x,
            self.y,
        });
    }
};

pub const Vec3 = struct {
    x: f32 = 0,
    y: f32 = 0,
    z: f32 = 0,

    pub fn init(x: f32, y: f32, z: f32) Vec3 {
        return .{
            .x = x,
            .y = y,
            .z = z,
        };
    }

    pub fn zero() Vec3 {
        return .{};
    }

    pub fn one() Vec3 {
        return .{
            .x = 1,
            .y = 1,
            .z = 1,
        };
    }

    pub fn format(self: *const Vec3, writer: *std.Io.Writer) std.Io.Writer.Error!void {
        try writer.print("Vec3({d:.3}, {d:.3}, {d:.3})", .{
            self.x,
            self.y,
            self.z,
        });
    }

    pub fn add(a: Vec3, b: Vec3) *Vec3 {
        return Vec3.init(a.x + b.x, a.y + b.y, a.z + b.z);
    }

    pub fn addAssign(self: *Vec3, other: *const Vec3) *Vec3 {
        self.x += other.x;
        self.y += other.y;
        self.z += other.z;
        return self;
    }

    pub fn mul(a: Vec3, b: Vec3) Vec3 {
        return Vec3.init(a.x * b.x, a.y * b.y, a.z * b.z);
    }

    pub fn mulAssign(self: *Vec3, other: *const Vec3) *Vec3 {
        self.x *= other.x;
        self.y *= other.y;
        self.z *= other.z;
        return self;
    }

    pub fn scale(a: Vec3, scalar: f32) Vec3 {
        return Vec3.init(a.x * scalar, a.y * scalar, a.z * scalar);
    }
};

pub const Vec4 = struct {
    x: f32 = 0,
    y: f32 = 0,
    z: f32 = 0,
    w: f32 = 0,

    pub fn init(x: f32, y: f32, z: f32, w: f32) Vec4 {
        return .{
            .x = x,
            .y = y,
            .z = z,
            .w = w,
        };
    }

    pub fn zero() Vec4 {
        return .{};
    }

    pub fn one() Vec4 {
        return .{
            .x = 1,
            .y = 1,
            .z = 1,
            .w = 1,
        };
    }

    pub fn format(self: *const Vec4, writer: *std.Io.Writer) std.Io.Writer.Error!void {
        try writer.print("Vec4({d:.3}, {d:.3}, {d:.3}, {d:.3})", .{
            self.x,
            self.y,
            self.z,
            self.w,
        });
    }
};
