const std = @import("std");
const Io = std.Io;

const stealth = @import("stealth");
const rl = @import("raylib");

const map = @embedFile("map.txt");

const map_type = [16][16]block_type;

const block_type = enum {
    ramp_north,
    ramp_east,
    ramp_south,
    ramp_west,

    empty,
    platform,
    block,

    wall_lat,
    wall_long,
};

fn parseMap(map_string: []const u8, map_data: *map_type) void {
    var lines = std.mem.splitAny(u8, map_string, "\n");

    var j: usize = 0;
    while (lines.next()) |line| {
        for (0.., line) |i, c| {
            std.debug.print("i: {d}, j: {d}, c: {c}\n", .{ i, j, c });
            map_data[j][i] = switch (c) {
                'x' => .platform,
                'H' => .block,
                '0' => .empty,
                '^' => .ramp_north,
                '>' => .ramp_east,
                'v' => .ramp_south,
                '<' => .ramp_west,
                '|' => .wall_long,
                '-' => .wall_lat,
                else => continue,
            };
        }
        j += 1;
    }
}

pub const RampDirection = enum { north, south, east, west };

fn drawRamp(pos: rl.Vector3, height: f32, direction: RampDirection, color: rl.Color) void {
    const x0 = pos.x;
    const x1 = pos.x + 1.0;
    const y0 = pos.y;
    const y1 = pos.y + height;
    const z0 = pos.z;
    const z1 = pos.z + 1.0;

    // four corners of the unit cell at ground level
    const p00 = rl.Vector3{ .x = x0, .y = y0, .z = z0 };
    const p10 = rl.Vector3{ .x = x1, .y = y0, .z = z0 };
    const p11 = rl.Vector3{ .x = x1, .y = y0, .z = z1 };
    const p01 = rl.Vector3{ .x = x0, .y = y0, .z = z1 };

    // a0/a1 = the low edge (ground level), b0/b1 = the high edge (also ground level,
    // gets raised into c0/c1). Which pair is which depends on facing.
    var a0: rl.Vector3 = undefined;
    var a1: rl.Vector3 = undefined;
    var b0: rl.Vector3 = undefined;
    var b1: rl.Vector3 = undefined;
    switch (direction) {
        .east => {
            a0 = p00;
            a1 = p01;
            b0 = p10;
            b1 = p11;
        }, // rises toward +x
        .west => {
            a0 = p10;
            a1 = p11;
            b0 = p00;
            b1 = p01;
        }, // rises toward -x
        .south => {
            a0 = p00;
            a1 = p10;
            b0 = p01;
            b1 = p11;
        }, // rises toward +z
        .north => {
            a0 = p01;
            a1 = p11;
            b0 = p00;
            b1 = p10;
        }, // rises toward -z
    }
    const c0 = rl.Vector3{ .x = b0.x, .y = y1, .z = b0.z };
    const c1 = rl.Vector3{ .x = b1.x, .y = y1, .z = b1.z };

    // slope (the ramp surface)
    rl.drawTriangle3D(c0, a0, a1, color);
    rl.drawTriangle3D(c0, a1, c1, color);
    // bottom
    rl.drawTriangle3D(a0, b0, b1, color);
    rl.drawTriangle3D(a0, b1, a1, color);
    // back wall
    rl.drawTriangle3D(b0, c0, c1, color);
    rl.drawTriangle3D(b0, c1, b1, color);
    // end caps
    rl.drawTriangle3D(a0, c0, b0, color);
    rl.drawTriangle3D(a1, b1, c1, color);
}

const Box_Collidable = struct {
    position: rl.Vector3,
    dimensions: rl.Vector3
};

fn detect_hits(ray: rl.Ray, collidables: []Box_Collidable, out_hits: []rl.RayCollision) []rl.RayCollision {

    for (0..collidables.len) |i| {
        out_hits[i] = rl.getRayCollisionBox(ray, .{
            .min = rl.math.vector3Subtract(collidables[i].position, rl.math.vector3Scale(collidables[i].dimensions, 0.5)),
            .max = rl.math.vector3Add(collidables[i].position, rl.math.vector3Scale(collidables[i].dimensions, 0.5)),
        });
        if (out_hits[i].hit) {
            std.debug.print("Hit column {any}!\n", .{i});
        }
    }
    return out_hits;
}

fn get_closest_hit(hits: []rl.RayCollision) rl.RayCollision {
    var closest : rl.RayCollision = rl.RayCollision{
        .distance = std.math.floatMax(f32),
        .hit = false,
        .normal = .{ .x = 1.0, .y = 0, .z = 0 },
        .point = .{ .x = 0, .y = 0, .z = 0 },
    };
    for (0..hits.len) |i| {
        if (hits[i].hit and hits[i].distance < closest.distance) {
            closest = hits[i];
        }
    }

    return closest;
}

pub fn main() !void {
    const window_width = 800;
    const window_height = 450;

    const level_height = 5.0;
    var map_data: map_type = @splat(@splat(.empty));
    parseMap(map, &map_data);

    var camera: rl.Camera = .{
        .position = rl.Vector3{ .x = 0.0, .y = 2.0, .z = 4.0 }, // Camera position
        .target = rl.Vector3{ .x = 0.0, .y = 2.0, .z = 0.0 }, // Camera looking at point
        .up = rl.Vector3{ .x = 0.0, .y = 1.0, .z = 0.0 }, // Camera up vector (rotation towards target)
        .fovy = 60.0, // Camera field-of-view Y
        .projection = .perspective, // Camera projection type
    };

    rl.setConfigFlags(.{ .window_resizable = true, .window_highdpi = true });
    rl.initWindow(window_width, window_height, "portapong");
    rl.setTargetFPS(60);
    rl.disableCursor();
    
    var collidables : [1]Box_Collidable = @splat(Box_Collidable{.position = .{ .x = 0.0, .y = 0.0, .z = 0.0 }, 
        .dimensions = .{ .x = 2.0, .y = 2.0, .z = 2.0 }});
    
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

        for (map_data, 0..) |row, j| {
            for (row, 0..) |cell, i| {
                const position: rl.Vector3 = .{ .x = @floatFromInt(i), .y = 0.0, .z = @floatFromInt(j) };
                switch (cell) {
                    .block => rl.drawCube(position, 1.0, level_height, 1.0, .{ .r = 0x00, .g = 0xFF, .b = 0xFF, .a = 0xFF }),
                    .platform => rl.drawPlane(position, .{ .x = 1, .y = 1 }, .{ .r = 0xFF, .g = 0x00, .b = 0xFF, .a = 0xFF }),
                    .wall_lat => rl.drawCube(position, 1.0, level_height, 1.0, rl.Color.blue), // Draw a blue wall
                    .wall_long => rl.drawCube(position, 1.0, level_height, 1.0, rl.Color.blue), // Draw a blue wall
                    .ramp_north => drawRamp(position, level_height, .north, rl.Color.dark_purple),
                    .ramp_east => drawRamp(position, level_height, .east, rl.Color.dark_purple),
                    .ramp_south => drawRamp(position, level_height, .south, rl.Color.dark_purple),
                    .ramp_west => drawRamp(position, level_height, .west, rl.Color.dark_purple),
                    .empty => continue,
                }
            }
        }
        for (0..collidables.len) |i| {
            rl.drawCube(collidables[i].position, collidables[i].dimensions.x, collidables[i].dimensions.y, collidables[i].dimensions.z, rl.Color.red);
        }
        if (fire) {
            rl.drawCylinderEx(.{
                .x = camera.position.x + (view_dir.x * 0.2),
                .y = camera.position.y - 1.0 + (view_dir.y * 0.2),
                .z = camera.position.z + (view_dir.z * 0.2),
            }, camera.target, 0.1, 0.1, 16, .black);

            const ray : rl.Ray = .{ .position = camera.position, .direction = view_dir };
            var in_hits : [collidables.len]rl.RayCollision = @splat(rl.RayCollision{
                .distance = 0,
                .hit = false,
                .normal = .{ .x = 1.0, .y = 0, .z = 0 },
                .point = .{ .x = 0, .y = 0, .z = 0 },
            });
            
            const hits = detect_hits(ray, &collidables, &in_hits);
            const closest = get_closest_hit(hits);
            if (closest.hit) {
                std.debug.print("Closest hit at: {any} units\n", .{closest.distance});
            }
        }

        rl.endMode3D();

        rl.endDrawing();
    }
    rl.closeWindow();
}
