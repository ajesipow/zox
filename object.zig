const std = @import("std");
const Allocator = std.mem.Allocator;

/// A wrapper struct for holding various kinds of objects
pub const Obj = struct {
    type: ObjType,

    const Self = @This();

    pub fn is_string(self: *Self) bool {
        return self.is_obj_type(.string);
    }

    fn is_obj_type(self: *Self, ob_type: ObjType) bool {
        return @as(ObjType, self.type) == ob_type;
    }

    pub fn as_string(self: *Self) ?*ObjString {
        if (self.is_string()) {
            return @ptrCast(@alignCast(self));
        }
        return null;
    }

    pub fn as_cstring(self: *Self) ?[]const u8 {
        if (self.as_string()) |s| {
            return s.*.chars[0..s.*.len];
        }
        return null;
    }

    pub fn print(self: *Self) void {
        switch (self.type) {
            .string => {
                std.debug.print("{s}", .{self.as_cstring().?});
            },
        }
    }
};

/// The supported object kinds
pub const ObjType = enum { string };

/// The payload for a string object.
/// Memory layout is important so that we can cast `*ObjString` to `*Obj` and vice-versa.
pub const ObjString = extern struct {
    obj: Obj,
    chars: [*]const u8,
    len: usize,

    const Self = @This();

    pub fn takeString(allocator: *Allocator, str: []const u8) !*Self {
        var obj = try allocator.alloc(Self, 1);
        obj[0].obj = Obj{ .type = .string };
        obj[0].chars = str.ptr;
        obj[0].len = str.len;
        return &obj[0];
    }

    pub fn copyString(allocator: *Allocator, start: [*:0]const u8, length: usize) !*Self {
        return Self.allocateString(allocator, start, length);
    }

    fn allocateString(allocator: *Allocator, start: [*:0]const u8, length: usize) !*Self {
        const str = try allocator.alloc(u8, length);
        @memcpy(str, start[0..]);

        var obj = try allocator.alloc(Self, 1);
        obj[0].obj = Obj{ .type = .string };
        obj[0].chars = str.ptr;
        obj[0].len = str.len;
        return &obj[0];
    }
};
