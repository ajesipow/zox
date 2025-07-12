const std = @import("std");
const object = @import("object.zig");
const Obj = object.Obj;
const ObjType = object.ObjType;
const ObjString = object.ObjString;

/// Built-in values
pub const Value = union(ValueType) {
    _bool: bool,
    _number: f64,
    _obj: *Obj,
    _nil,

    const Self = @This();

    pub fn boolean(val: bool) Self {
        return Self{ ._bool = val };
    }

    pub fn as_bool(self: Self) ?bool {
        return switch (self) {
            ._bool => |v| v,
            else => null,
        };
    }

    pub fn number(val: f64) Self {
        return Self{ ._number = val };
    }

    pub fn as_number(self: Self) ?f64 {
        return switch (self) {
            ._number => |v| v,
            else => null,
        };
    }

    pub fn nil() Self {
        return Self._nil;
    }

    pub fn is_nil(self: Self) bool {
        return switch (self) {
            ._nil => true,
            else => false,
        };
    }

    pub fn obj(val: *Obj) Self {
        return Self{ ._obj = val };
    }

    pub fn as_obj(self: Self) ?*Obj {
        return switch (self) {
            ._obj => |ob| ob,
            else => null,
        };
    }

    pub fn is_obj(self: Self) bool {
        return switch (self) {
            ._obj => true,
            else => false,
        };
    }

    pub fn is_falsey(self: Self) bool {
        return switch (self) {
            ._nil => true,
            ._bool => |b| !b,
            else => false,
        };
    }

    pub fn eql(a: Self, b: Self) bool {
        if (@as(ValueType, a) != @as(ValueType, b)) {
            return false;
        }
        return switch (a) {
            ._bool => |a_bool| a_bool == b.as_bool().?,
            ._number => |a_number| a_number == b.as_number().?,
            ._obj => |ob| {
                const a_str = ob.as_string().?;
                const b_str = ob.as_string().?;
                return a_str.len == b_str.len and std.mem.eql(u8, a_str.chars[0..a_str.len], b_str.chars[0..b_str.len]);
            },
            ._nil => true,
        };
    }
};

/// Possible types of values.
pub const ValueType = enum {
    _bool,
    _number,
    _obj,
    _nil,
};

pub const ValueArray = std.ArrayList(Value);

pub fn printValue(value: Value) void {
    switch (value) {
        Value._bool => {
            std.debug.print("{any}", .{value.as_bool().?});
        },
        Value._number => {
            std.debug.print("{any}", .{value.as_number().?});
        },
        Value._obj => |ob| {
            ob.print();
        },
        Value._nil => {
            std.debug.print("nil", .{});
        },
    }
}
