const std = @import("std");
const Allocator = std.mem.Allocator;

/// TODO
pub const ObjHead = struct {
    head: ?*Obj = null,
};

/// A wrapper struct for holding various kinds of objects
pub const Obj = extern struct {
    type: ObjType,
    // Pointer to the next Obj to form an intrusive linked list to track allocations
    next: ?*Self = null,

    const Self = @This();

    /// Allocates a new object of the specified type `T` which is expected to be a type
    /// that constains an `Obj` itself, such as `ObjString`.
    /// and keeps track of the previously allocated object.
    pub fn init(allocator: *Allocator, T: type, head: *ObjHead) !*T {
        // TODO add assertion that `T` is extern
        const obj_t = try allocator.create(T);
        // Cast the pointer to `T` as `Self` and
        const obj: *Self = @ptrCast(obj_t);
        obj.* = Self{ .type = .string, .next = head.*.head };
        head.*.head = @ptrCast(obj);
        return @ptrCast(obj_t);
    }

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

    pub fn takeString(allocator: *Allocator, str: []const u8, head: *ObjHead) !*Self {
        const self = try Obj.init(allocator, Self, head);
        self.*.chars = str.ptr;
        self.*.len = str.len;
        return self;
    }

    pub fn copyString(allocator: *Allocator, start: [*:0]const u8, length: usize, head: *ObjHead) !*Self {
        return Self.allocateString(allocator, start, length, head);
    }

    fn allocateString(allocator: *Allocator, start: [*:0]const u8, length: usize, head: *ObjHead) !*Self {
        const str = try allocator.alloc(u8, length);
        @memcpy(str, start[0..]);

        const self = try Obj.init(allocator, Self, head);
        self.*.chars = str.ptr;
        self.*.len = str.len;
        return self;
    }
};
