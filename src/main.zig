const std = @import("std");
const Io = std.Io;

const stealth = @import("stealth");
const rl = @import("raylib");

pub fn main(init: std.process.Init) !void {
    const window_width = 800;
    const window_height = 450;
    const max_columns = 20;

    const arena: std.mem.Allocator = init.arena.allocator();
    _ = arena; // autofix
    const io = init.io;
    _ = io; // autofix

    var camera: rl.Camera = .{
        .position = rl.Vector3{ .x = 0.0, .y = 2.0, .z = 4.0 }, // Camera position
        .target = rl.Vector3{ .x = 0.0, .y = 2.0, .z = 0.0 }, // Camera looking at point
        .up = rl.Vector3{ .x = 0.0, .y = 1.0, .z = 0.0 }, // Camera up vector (rotation towards target)
        .fovy = 60.0, // Camera field-of-view Y
        .projection = .perspective, // Camera projection type
    };
    var heights: [max_columns]f32 = @splat(0);
    var positions: [max_columns]rl.Vector3 = @splat(.{ .x = 0, .y = 0, .z = 0 });
    var colors: [max_columns]rl.Color = @splat(.{ .r = 0, .g = 0, .b = 0, .a = 0 });

    for (0..max_columns) |i| {
        heights[i] = @floatFromInt(rl.getRandomValue(1, 12));
        positions[i] = .{
            .x = @floatFromInt(rl.getRandomValue(-15, 15)),
            .y = heights[i] / 2.0,
            .z = @floatFromInt(rl.getRandomValue(-15, 15)),
        };
        colors[i] = .{
            .r = @intCast(rl.getRandomValue(20, 255)),
            .g = @intCast(rl.getRandomValue(10, 55)),
            .b = 30,
            .a = 255,
        };
    }

    rl.setConfigFlags(.{ .window_resizable = true, .window_highdpi = true });
    rl.initWindow(window_width, window_height, "portapong");
    rl.setTargetFPS(60);
    rl.disableCursor();

    // WindowShouldClose will return true if the user presses ESC.
    while (!rl.windowShouldClose()) {
        const x_axis = @as(f32, @floatFromInt(@intFromBool(rl.isKeyDown(.w) or rl.isKeyDown(.up)))) * 0.1 - @as(f32, @floatFromInt(@intFromBool(rl.isKeyDown(.s) or rl.isKeyDown(.down)))) * 0.1;
        const y_axis = @as(f32, @floatFromInt(@intFromBool(rl.isKeyDown(.d) or rl.isKeyDown(.right)))) * 0.1 -
            @as(f32, @floatFromInt(@intFromBool(rl.isKeyDown(.a) or rl.isKeyDown(.left)))) * 0.1;
        const fire = rl.isMouseButtonDown(.left);
        const view_dir = rl.math.vector3Normalize(rl.math.vector3Subtract(camera.target, camera.position));
        rl.updateCameraPro(
            &camera,
            rl.Vector3{
                .x = x_axis,
                .y = y_axis,
                .z = 0.0,
            },
            rl.Vector3{
                .x = rl.getMouseDelta().x * 0.05, // Rotation: yaw
                .y = rl.getMouseDelta().y * 0.05, // Rotation: pitch
                .z = 0.0, // Rotation: roll
            },
            rl.getMouseWheelMove() * 2.0,
        ); // Move to target (zoom)

        rl.beginDrawing();
        rl.clearBackground(rl.Color.ray_white);
        rl.beginMode3D(camera);

        rl.drawPlane(rl.Vector3{ .x = 0.0, .y = 0.0, .z = 0.0 }, rl.Vector2{ .x = 32.0, .y = 32.0 }, rl.Color.light_gray); // Draw ground
        rl.drawCube(rl.Vector3{ .x = -16.0, .y = 2.5, .z = 0.0 }, 1.0, 5.0, 32.0, rl.Color.blue); // Draw a blue wall
        rl.drawCube(rl.Vector3{ .x = 16.0, .y = 2.5, .z = 0.0 }, 1.0, 5.0, 32.0, rl.Color.lime); // Draw a green wall
        rl.drawCube(rl.Vector3{ .x = 0.0, .y = 2.5, .z = 16.0 }, 32.0, 5.0, 1.0, rl.Color.gold); // Draw a yellow wall
        // Draw some cubes around
        for (0..max_columns) |i| {
            rl.drawCube(positions[i], 2.0, heights[i], 2.0, colors[i]);
            rl.drawCubeWires(positions[i], 2.0, heights[i], 2.0, rl.Color.maroon);
        }
        if (fire) {
            rl.drawCylinderEx(.{.x = camera.position.x + (view_dir.x * 0.2), .y = camera.position.y - 1.0 + (view_dir.y * 0.2), .z = camera.position.z + (view_dir.z * 0.2)}, camera.target,
                0.1, 0.1, 16, .black);
            var collisions: [max_columns]rl.RayCollision = @splat(rl.RayCollision{.distance = 0, .hit = false, .normal = .{ .x = 1.0, .y = 0, .z = 0 }, .point = .{ .x = 0, .y = 0,.z = 0 }});
            for (0..max_columns) |i| {
                collisions[i] = rl.getRayCollisionBox(.{.position = camera.position, .direction = view_dir }, 
                    .{ .min = rl.math.vector3Add(positions[i], .{ .x = -1.0, .y = -heights[i] / 2.0, .z = -1.0 }), .max = rl.math.vector3Add(positions[i], .{ .x = 1.0, .y = heights[i] / 2.0, .z = 1.0 }) 
                    });
                if (collisions[i].hit) {
                    std.debug.print("Hit column {any}!\n", .{i});
                }
            }
        }

        rl.endMode3D();

        rl.endDrawing();
    }
    rl.closeWindow();
}

test "simple test" {
    const gpa = std.testing.allocator;
    var list: std.ArrayList(i32) = .empty;
    defer list.deinit(gpa); // Try commenting this out and see if zig detects the memory leak!
    try list.append(gpa, 42);
    try std.testing.expectEqual(@as(i32, 42), list.pop());
}

test "fuzz example" {
    try std.testing.fuzz({}, testOne, .{});
}

fn testOne(context: void, smith: *std.testing.Smith) !void {
    _ = context;
    // Try passing `--fuzz` to `zig build test` and see if it manages to fail this test case!

    const gpa = std.testing.allocator;
    var list: std.ArrayList(u8) = .empty;
    defer list.deinit(gpa);
    while (!smith.eos()) switch (smith.value(enum { add_data, dup_data })) {
        .add_data => {
            const slice = try list.addManyAsSlice(gpa, smith.value(u4));
            smith.bytes(slice);
        },
        .dup_data => {
            if (list.items.len == 0) continue;
            if (list.items.len > std.math.maxInt(u32)) return error.SkipZigTest;
            const len = smith.valueRangeAtMost(u32, 1, @min(32, list.items.len));
            const off = smith.valueRangeAtMost(u32, 0, @intCast(list.items.len - len));
            try list.appendSlice(gpa, list.items[off..][0..len]);
            try std.testing.expectEqualSlices(
                u8,
                list.items[off..][0..len],
                list.items[list.items.len - len ..],
            );
        },
    };
}
