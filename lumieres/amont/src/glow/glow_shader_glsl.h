// PGM (volet 10) : la passe de lueur en GLSL 1.30, traduite de glow_shader.h (Luca, HLSL).
// Généré par une traduction mécanique puis relu ; garder les deux en phase.
#pragma once

namespace glow_gl {

constexpr const char *VERTEX_SOURCE = R"glsl(#version 130
uniform vec4 Target; // xy = taille de la cible en pixels
in vec2 a_pos;
in vec2 a_tile;
out vec2 v_tile;
void main() {
    gl_Position = vec4(a_pos.x / Target.x * 2.0 - 1.0, 1.0 - a_pos.y / Target.y * 2.0, 0.0, 1.0);
    v_tile = a_tile;
}
)glsl";

constexpr const char *FRAGMENT_SOURCE = R"glsl(#version 130
uniform sampler2D Map;
uniform sampler2D Lights;
uniform sampler2D Bounce;
uniform vec4 MapInfo;
uniform vec4 Scene;
uniform vec4 BounceInfo;
uniform vec4 LightRow;
in vec2 v_tile;
float sat(float x) { return clamp(x, 0.0, 1.0); }
vec2 sat(vec2 x) { return clamp(x, 0.0, 1.0); }
vec3 sat(vec3 x) { return clamp(x, 0.0, 1.0); }
const int MAX_LIGHTS = 64;
const int STEPS = 28;
const float SUB = 4.0;
const float SOURCE = 0.5; // light source radius in tiles: penumbra width
const float TONE_SCALE = 0.8771; // see glow::tone

vec4 fetch(vec2 p) { return textureLod(Map, p * SUB * MapInfo.zw, 0.0); }

float medium(vec2 from, vec2 to) {
    vec2 delta = abs(to - from);
    vec2 dir = sign(to - from);
    float err = delta.x - delta.y;
    float factor = 1.0;
    for (int i = 0; i < 12; ++i) {
        float packed_g = floor(fetch(from + 0.5).g * 255.0 + 0.5);
        factor *= mod(packed_g, 64.0) / 63.0;
        if (all(equal(from, to)) || factor <= 0.002)
            break;
        float e2 = 2.0 * err;
        if (e2 >= -delta.y) {
            err -= delta.y;
            from.x += dir.x;
        }
        if (e2 <= delta.x) {
            err += delta.x;
            from.y += dir.y;
        }
    }
    return factor;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
                mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// ACES filmic fit by Krzysztof Narkowicz (CC0), as glow::tone.
float tone(float total) {
    float x = total * TONE_SCALE;
    return sat((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14));
}

// As glow::dither.
float dither(vec2 pixel) {
    float v = 2.0 * fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715)))) - 1.0;
    return (v < 0.0 ? -1.0 : 1.0) * (1.0 - sqrt(sat(1.0 - abs(v))));
}

// 1 = the light at distance len along dir is fully visible from p.
float visibility(vec2 p, vec2 dir, float len, float start) {
    float vis = 1.0;
    float t = start;
    for (int i = 0; i < STEPS; ++i) {
        if (t >= len || vis <= 0.01)
            break;
        float d = fetch(p + dir * t).r * 2.0 - 1.0;
        float cone = 0.04 + SOURCE * t / len;
        vis = min(vis, sat((d + cone) / (2.0 * cone)));
        t += clamp(d, 0.12, 1.0);
    }
    return vis * vis * (3.0 - 2.0 * vis);
}

bool open_at(vec2 p) { return fetch(p).r > 0.5; }

// Walls are lit on the faces that border open space, fading to nothing before
// the far side.
float wall_visibility(vec2 p, vec2 tile, vec2 light) {
    vec2 toward = step(0.0, light - (tile + 0.5)) * 2.0 - 1.0;
    vec2 inside = clamp(p - tile, 0.04, 0.96);
    vec2 u = p - tile;
    float best = 0.0;
    for (int face = 0; face < 3; ++face) {
        // The two faces turned to the light, then the corner between them.
        vec2 side = face == 0 ? vec2(toward.x, 0) : face == 1 ? vec2(0, toward.y) : toward;
        bool corner = face == 2;
        if ((!corner || best == 0.0) && open_at(tile + 0.5 + side)) {
            vec2 q = tile + inside;
            vec2 depth = vec2(0, 0); // from the face or corner lit
            if (face != 1) {
                q.x = tile.x + 0.5 + 0.6 * side.x;
                depth.x = side.x > 0.0 ? 1.0 - u.x : u.x;
            }
            if (face != 0) {
                q.y = tile.y + 0.5 + 0.6 * side.y;
                depth.y = side.y > 0.0 ? 1.0 - u.y : u.y;
            }
            vec2 to = light - q;
            float len = max(length(to), 0.001);
            best = max(best, visibility(q, to / len, len, 0.0) *
                             (1.0 - smoothstep(0.1, 0.8, length(depth))));
        }
    }
    return best;
}

// rgb = bounce light of a tile, a = 1 if the tile is open.
vec4 bounce_tile(vec2 tile) {
    return textureLod(Bounce, (tile + 0.5) * BounceInfo.yz, 0.0);
}

// Bilinear between tile centres, using only open tiles that connect to this one
// without passing through a wall or between two walls.
vec3 bounce_floor(vec2 p, vec2 tile) {
    vec2 off = p - tile - 0.5;
    vec2 side = step(0.0, off) * 2.0 - 1.0;
    vec2 f = abs(off);
    vec4 here = bounce_tile(tile);
    vec4 x = bounce_tile(tile + vec2(side.x, 0));
    vec4 y = bounce_tile(tile + vec2(0, side.y));
    vec4 d = bounce_tile(tile + side);
    float wh = (1.0 - f.x) * (1.0 - f.y) * here.a;
    float wx = f.x * (1.0 - f.y) * x.a;
    float wy = (1.0 - f.x) * f.y * y.a;
    float wd = f.x * f.y * d.a * max(x.a, y.a);
    return (here.rgb * wh + x.rgb * wx + y.rgb * wy + d.rgb * wd) /
           max(wh + wx + wy + wd, 0.0001);
}

// A wall shows the bounce of the open tile it faces, fading out before the
// middle of the wall, so nothing reaches the far side.
vec3 bounce_wall(vec2 p, vec2 tile) {
    vec2 off = p - tile - 0.5;
    vec2 side = step(0.0, off) * 2.0 - 1.0;
    vec2 reach = sat(abs(off) * 2.0); // 1 at the face, 0 at the middle
    vec4 x = bounce_tile(tile + vec2(side.x, 0));
    vec4 y = bounce_tile(tile + vec2(0, side.y));
    vec4 d = bounce_tile(tile + side);
    vec3 best = max(x.rgb * x.a * reach.x, y.rgb * y.a * reach.y);
    // The inside corner of a room faces it only diagonally.
    float corner = d.a * (1.0 - x.a) * (1.0 - y.a) * min(reach.x, reach.y);
    return max(best, d.rgb * corner) * 0.8;
}

// Bounce light at p: its colour times how strongly it shows.
vec3 bounce_light(vec2 p, vec2 tile, bool wall) {
    vec3 b;
    if (wall)
        b = bounce_wall(p, tile);
    else
        b = bounce_floor(p, tile);
    float peak = max(b.r, max(b.g, b.b));
    if (peak <= 0.0)
        return vec3(0, 0, 0);
    // The power lifts the faint far end.
    return b / peak * sat(pow(peak, 0.7) * BounceInfo.x);
}

vec4 shade(vec2 p, vec2 pixel) {
    if (any(lessThan(p, vec2(0.0))) || any(greaterThanEqual(p, MapInfo.xy)))
        return vec4(0, 0, 0, 0);
    vec4 flags = fetch((floor(p * SUB) + 0.5) / SUB);
    float packed_g = floor(flags.g * 255.0 + 0.5);
    if (packed_g >= 128.0) // undiscovered: reveal nothing
        return vec4(0, 0, 0, 0);
    bool sky = packed_g >= 64.0;
    bool wall = flags.b > 0.75;
    vec2 tile = floor(p);
    // Daylit tiles need no fill light.
    vec3 fill = vec3(0, 0, 0);
    if (BounceInfo.x > 0.0 && !sky)
        fill = bounce_light(p, tile, wall);
    // Drawn first, as dst * (1 + this): it brings out the dark map art, which
    // adding light alone would only wash over.
    if (BounceInfo.w > 0.0)
        return vec4(fill, 1.0);

    vec3 color = vec3(0, 0, 0);
    float total = 0.0;
    for (int i = 0; i < MAX_LIGHTS; ++i) {
        if (float(i) >= Scene.x)
            break;
        vec4 l = textureLod(Lights, vec2((float(i) + 0.5) / float(2 * MAX_LIGHTS), LightRow.x), 0.0);
        float len = max(length(l.xy - p), 0.001);
        float fall = sat(1.0 - len / l.z);
        float strength = fall * fall * l.w;
        // Nested "if" rather than "continue": fxc turned an early continue
        // here into skipping the remaining lights as well.
        if (strength > 0.002) {
            // Shadows are cast from near the middle of the light's tile: a wall
            // torch sits close to its wall, which would otherwise shade it.
            vec2 source = floor(l.xy) + clamp(fract(l.xy), 0.4, 0.6);
            vec2 to = source - p;
            float far = max(length(to), 0.001);
            if (wall)
                strength *= wall_visibility(p, tile, source);
            else
                strength *= visibility(p, to / far, far, 0.03);
            if (LightRow.y > 0.0 && strength > 0.002)
                strength *= medium(floor(source), tile);
            color += textureLod(Lights, vec2((float(i + MAX_LIGHTS) + 0.5) / float(2 * MAX_LIGHTS), LightRow.x), 0.0).rgb * strength;
            total += strength;
        }
    }

    // Overlapping lights saturate softly instead of clipping to white.
    vec3 add = color / max(total, 0.0001) * 0.55 * tone(total);
    if (wall)
        add *= 0.85;

    add += fill * 0.11;

    // Magma and fire shine by themselves, with slowly moving hot spots.
    float shine = textureLod(Map, p * SUB * MapInfo.zw, 0.0).a;
    if (shine > 0.0) {
        vec2 world = p + Scene.zw;
        bool fire = flags.b > 0.25 && !wall;
        float speed = fire ? 3.0 : 0.7;
        float n = noise(world * 1.7 + vec2(0.6, 0.35) * Scene.y * speed) * 0.6 +
                  noise(world * 3.9 - vec2(0.3, 0.8) * Scene.y * speed) * 0.4;
        vec3 hot = fire ? vec3(0.50, 0.34, 0.12) : vec3(0.46, 0.22, 0.05);
        add += hot * shine * (0.45 + 1.1 * n * n);
    }

    if (sky)
        add *= LightRow.z;
    // Dither away banding in the long falloff.
    add += dither(pixel) / 255.0 * step(0.002, max(add.r, max(add.g, add.b)));
    return vec4(sat(add), 1.0);
}

void main() { gl_FragColor = shade(v_tile, vec2(gl_FragCoord.x, gl_FragCoord.y)); }
)glsl";

} // namespace glow_gl
