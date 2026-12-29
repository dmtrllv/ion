pub const Input = struct {
    pub const KeyboardBuffer = [256]bool;

    _keyboardBuffers: [2]Input.KeyboardBuffer = @splat(@splat(false)),
    _activeBuffer: u1 = 0,

    pub fn init(_: anytype) !Input {
        return .{};
    }

    pub fn isKeyDown(self: *const Input, key: u8) bool {
        return self._keyboardBuffers[self._activeBuffer][key];
    }

    pub fn isKeyUp(self: *const Input, key: u8) bool {
        return !self._keyboardBuffers[self._activeBuffer][key];
    }

    pub fn swap(self: *Input) *KeyboardBuffer {
        const recording_buffer = self._activeBuffer;
        self._activeBuffer ^= 1;

        @memcpy(&self._keyboardBuffers[recording_buffer], &self._keyboardBuffers[self._activeBuffer]);

        return &self._keyboardBuffers[recording_buffer];
    }
};
