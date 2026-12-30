pub const Input = struct {
    pub const KeyboardBuffer = [256]bool;

    pub const Gamepad = struct {
        pub const Button = enum(u8) {
            a,
            b,
            x,
            y,
            left_bumper,
            right_bumper,
            back,
            start,
            guide,
            left_thumb,
            right_thumb,
            dpad_up,
            dpad_right,
            dpad_down,
            dpad_left,
        };

        pub const Axis = enum(u8) {
            left_x,
            left_y,
            right_x,
            right_y,
            left_trigger,
            right_trigger,
        };

        pub const State = struct {
            connected: bool = false,
            buttons: [15]bool = @splat(false),
            axes: [6]f32 = @splat(0.0),
        };
    };

    pub const Buffer = struct {
        keyboard: KeyboardBuffer = @splat(false),
        gamepads: [16]Gamepad.State = @splat(.{}),
    };

    _buffers: [2]Buffer = @splat(.{}),
    _activeBuffer: u1 = 0,

    pub fn init(_: anytype) !Input {
        return .{};
    }

    pub fn isKeyDown(self: *const Input, key: u8) bool {
        return self._buffers[self._activeBuffer].keyboard[key];
    }

    pub fn isKeyUp(self: *const Input, key: u8) bool {
        return !self.isKeyDown(key);
    }

    pub fn isGamepadConnected(self: *const Input, gamepad: u8) bool {
        return self._buffers[self._activeBuffer].gamepads[gamepad].connected;
    }

    pub fn isGamepadButtonDown(self: *const Input, gamepad: u8, button: Gamepad.Button) bool {
        return self._buffers[self._activeBuffer].gamepads[gamepad].buttons[@backingInt(button)];
    }

    pub fn isGamepadButtonUp(self: *const Input, gamepad: u8, button: Gamepad.Button) bool {
        return !self.isGamepadButtonDown(gamepad, button);
    }

    pub fn getGamepadAxis(self: *const Input, gamepad: u8, axis: Gamepad.Axis) f32 {
        return self._buffers[self._activeBuffer].gamepads[gamepad].axes[@backingInt(axis)];
    }

    pub fn connectedGamepadCount(self: *const Input) u8 {
        var count: u8 = 0;

        for (self._buffers[self._activeBuffer].gamepads) |gamepad| {
            if (gamepad.connected)
                count += 1;
        }

        return count;
    }

    pub fn swap(self: *Input) *Buffer {
        const recording_buffer = self._activeBuffer ^ 1;

        self._buffers[recording_buffer] = self._buffers[self._activeBuffer];
        self._activeBuffer = recording_buffer;

        return &self._buffers[self._activeBuffer];
    }
};
