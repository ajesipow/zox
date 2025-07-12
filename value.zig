const std = @import("std");

/// Built-in values
pub const Value = union(ValueType) {
    _bool: bool,
    _number: f64,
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
};

/// Possible types of values.
pub const ValueType = enum {
    _bool,
    _number,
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
        Value._nil => {
            std.debug.print("nil", .{});
        },
    }
}
