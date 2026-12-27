// PGM (volet 10) : passe de lueur en OpenGL (Linux). Voir glow_gl.h.
// Les fonctions OpenGL sont chargées par SDL_GL_GetProcAddress : le plugin ne se lie
// pas à libGL. Contexte de compatibilité (celui du moteur « opengl » de SDL2).

#include "glow_gl.h"
#include "grade_glsl.h"

#ifndef _WIN32 // Windows garde son rendu Direct3D 9
#include "glow_shader_glsl.h"

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <vector>

namespace glow_gl {
namespace {

using GLenum = unsigned int; using GLuint = unsigned int; using GLint = int; using GLsizei = int;
using GLboolean = unsigned char; using GLfloat = float; using GLchar = char; using GLbitfield = unsigned int;

constexpr GLenum TEXTURE_2D = 0x0DE1, TEXTURE0 = 0x84C0, RGBA = 0x1908, BGRA = 0x80E1,
    UNSIGNED_BYTE = 0x1401, FLOAT = 0x1406, RGBA8 = 0x8058, RGBA32F = 0x8814,
    TEXTURE_MIN_FILTER = 0x2801, TEXTURE_MAG_FILTER = 0x2800, LINEAR = 0x2601, NEAREST = 0x2600,
    TEXTURE_WRAP_S = 0x2802, TEXTURE_WRAP_T = 0x2803, CLAMP_TO_EDGE = 0x812F,
    VERTEX_SHADER = 0x8B31, FRAGMENT_SHADER = 0x8B30, COMPILE_STATUS = 0x8B81, LINK_STATUS = 0x8B82,
    BLEND = 0x0BE2, SCISSOR_TEST = 0x0C11, DEPTH_TEST = 0x0B71, CULL_FACE = 0x0B44,
    ONE = 1, DST_COLOR = 0x0306, FUNC_ADD = 0x8006,
    BLEND_SRC_RGB = 0x80C9, BLEND_DST_RGB = 0x80C8, BLEND_SRC_ALPHA = 0x80CB, BLEND_DST_ALPHA = 0x80CA,
    BLEND_EQUATION_RGB = 0x8009, BLEND_EQUATION_ALPHA = 0x883D,
    VIEWPORT = 0x0BA2, SCISSOR_BOX = 0x0C10, COLOR_WRITEMASK = 0x0C23, CURRENT_PROGRAM = 0x8B8D,
    ACTIVE_TEXTURE = 0x84E0, TEXTURE_BINDING_2D = 0x8069, ARRAY_BUFFER = 0x8892,
    ARRAY_BUFFER_BINDING = 0x8894, VERTEX_ATTRIB_ARRAY_ENABLED = 0x8622,
    UNPACK_ALIGNMENT = 0x0CF5, UNPACK_ROW_LENGTH = 0x0CF2, TRIANGLE_STRIP = 0x0005, NO_ERROR = 0,
    VERTEX_ARRAY_BINDING = 0x85B5;

#define GL_FUNCS(X) \
    X(void, CreateShader_, GLuint, (GLenum)) X(void, ShaderSource, void, (GLuint, GLsizei, const GLchar *const *, const GLint *)) \
    X(void, CompileShader, void, (GLuint)) X(void, GetShaderiv, void, (GLuint, GLenum, GLint *)) \
    X(void, GetShaderInfoLog, void, (GLuint, GLsizei, GLsizei *, GLchar *)) X(void, CreateProgram_, GLuint, ()) \
    X(void, AttachShader, void, (GLuint, GLuint)) X(void, BindAttribLocation, void, (GLuint, GLuint, const GLchar *)) \
    X(void, LinkProgram, void, (GLuint)) X(void, GetProgramiv, void, (GLuint, GLenum, GLint *)) \
    X(void, GetProgramInfoLog, void, (GLuint, GLsizei, GLsizei *, GLchar *)) X(void, DeleteShader, void, (GLuint)) \
    X(void, DeleteProgram, void, (GLuint)) X(void, UseProgram, void, (GLuint)) \
    X(void, GetUniformLocation_, GLint, (GLuint, const GLchar *)) X(void, Uniform4f, void, (GLint, GLfloat, GLfloat, GLfloat, GLfloat)) \
    X(void, Uniform1i, void, (GLint, GLint)) X(void, GenTextures, void, (GLsizei, GLuint *)) \
    X(void, DeleteTextures, void, (GLsizei, const GLuint *)) X(void, BindTexture, void, (GLenum, GLuint)) \
    X(void, ActiveTexture, void, (GLenum)) X(void, TexImage2D, void, (GLenum, GLint, GLint, GLsizei, GLsizei, GLint, GLenum, GLenum, const void *)) \
    X(void, TexParameteri, void, (GLenum, GLenum, GLint)) X(void, PixelStorei, void, (GLenum, GLint)) \
    X(void, GetIntegerv, void, (GLenum, GLint *)) X(void, GetBooleanv, void, (GLenum, GLboolean *)) \
    X(void, IsEnabled_, GLboolean, (GLenum)) X(void, Enable, void, (GLenum)) X(void, Disable, void, (GLenum)) \
    X(void, BlendFuncSeparate, void, (GLenum, GLenum, GLenum, GLenum)) X(void, BlendEquationSeparate, void, (GLenum, GLenum)) \
    X(void, ColorMask, void, (GLboolean, GLboolean, GLboolean, GLboolean)) X(void, Viewport, void, (GLint, GLint, GLsizei, GLsizei)) \
    X(void, Scissor, void, (GLint, GLint, GLsizei, GLsizei)) X(void, BindBuffer, void, (GLenum, GLuint)) \
    X(void, VertexAttribPointer, void, (GLuint, GLint, GLenum, GLboolean, GLsizei, const void *)) \
    X(void, EnableVertexAttribArray, void, (GLuint)) X(void, DisableVertexAttribArray, void, (GLuint)) \
    X(void, GetVertexAttribiv, void, (GLuint, GLenum, GLint *)) X(void, DrawArrays, void, (GLenum, GLint, GLsizei)) \
    X(void, GetError_, GLenum, ()) X(void, BindVertexArray, void, (GLuint)) \
    X(void, CopyTexSubImage2D, void, (GLenum, GLint, GLint, GLint, GLint, GLint, GLsizei, GLsizei))

struct Gl {
#define DECLARE(unused, name, ret, args) ret (*name) args = nullptr;
    GL_FUNCS(DECLARE)
#undef DECLARE
} gl;

bool loaded = false;

struct GradeResources {
    GLuint program = 0, copy = 0;
    int copy_w = 0, copy_h = 0;
    GLint target = -1, area = -1, grade = -1;
} grade_res;

struct Resources {
    GLuint program = 0, map = 0, lights = 0, bounce = 0;
    int map_w = 0, map_h = 0, light_rows = 0, bounce_w = 0, bounce_h = 0;
    GLint target = -1, map_info = -1, scene_u = -1, bounce_info = -1, light_row = -1;
    std::vector<std::uint32_t> uploaded, bounce_uploaded;
    int uploaded_w = 0, bounce_uploaded_w = 0; // mêmes pixels, autre largeur : à renvoyer
    glow::LightGrid grid;
    std::vector<glow::Frame> frames;
} res;

int power_of_two(int n) { int p = 64; while (p < n) p *= 2; return p; }

GLuint shader(GLenum kind, const char *source, std::string &error) {
    const GLuint s = gl.CreateShader_(kind);
    gl.ShaderSource(s, 1, &source, nullptr);
    gl.CompileShader(s);
    GLint ok = 0;
    gl.GetShaderiv(s, COMPILE_STATUS, &ok);
    if (!ok) {
        char log[1024] = {};
        gl.GetShaderInfoLog(s, sizeof(log) - 1, nullptr, log);
        error = std::string(kind == VERTEX_SHADER ? "vertex" : "fragment") + " shader: " + log;
        gl.DeleteShader(s);
        return 0;
    }
    return s;
}

bool build(std::string &error) {
    if (res.program) return true;
    const GLuint vs = shader(VERTEX_SHADER, VERTEX_SOURCE, error);
    if (!vs) return false;
    const GLuint fs = shader(FRAGMENT_SHADER, FRAGMENT_SOURCE, error);
    if (!fs) { gl.DeleteShader(vs); return false; }
    const GLuint p = gl.CreateProgram_();
    gl.AttachShader(p, vs);
    gl.AttachShader(p, fs);
    gl.BindAttribLocation(p, 0, "a_pos");
    gl.BindAttribLocation(p, 1, "a_tile");
    gl.LinkProgram(p);
    gl.DeleteShader(vs);
    gl.DeleteShader(fs);
    GLint ok = 0;
    gl.GetProgramiv(p, LINK_STATUS, &ok);
    if (!ok) {
        char log[1024] = {};
        gl.GetProgramInfoLog(p, sizeof(log) - 1, nullptr, log);
        error = std::string("link: ") + log;
        gl.DeleteProgram(p);
        return false;
    }
    res.program = p;
    res.target = gl.GetUniformLocation_(p, "Target");
    res.map_info = gl.GetUniformLocation_(p, "MapInfo");
    res.scene_u = gl.GetUniformLocation_(p, "Scene");
    res.bounce_info = gl.GetUniformLocation_(p, "BounceInfo");
    res.light_row = gl.GetUniformLocation_(p, "LightRow");
    gl.UseProgram(p);
    gl.Uniform1i(gl.GetUniformLocation_(p, "Map"), 0);
    gl.Uniform1i(gl.GetUniformLocation_(p, "Lights"), 1);
    gl.Uniform1i(gl.GetUniformLocation_(p, "Bounce"), 2);
    return true;
}

void texture_params(bool linear) {
    gl.TexParameteri(TEXTURE_2D, TEXTURE_MIN_FILTER, linear ? LINEAR : NEAREST);
    gl.TexParameteri(TEXTURE_2D, TEXTURE_MAG_FILTER, linear ? LINEAR : NEAREST);
    gl.TexParameteri(TEXTURE_2D, TEXTURE_WRAP_S, CLAMP_TO_EDGE);
    gl.TexParameteri(TEXTURE_2D, TEXTURE_WRAP_T, CLAMP_TO_EDGE);
}

// Comme glow_d3d9 : texture puissance de deux, le reste lu comme roche non découverte.
void upload_map(const glow::Scene &s) {
    const int w = s.w * glow::SUB, h = s.h * glow::SUB;
    const int tw = power_of_two(w), th = power_of_two(h);
    if (!res.map) gl.GenTextures(1, &res.map);
    gl.ActiveTexture(TEXTURE0);
    gl.BindTexture(TEXTURE_2D, res.map);
    if (tw != res.map_w || th != res.map_h) {
        res.map_w = tw; res.map_h = th; res.uploaded.clear();
        texture_params(true);
    }
    if (res.uploaded_w == w && res.uploaded == s.texels) return;
    std::vector<std::uint32_t> full(static_cast<size_t>(tw) * th, 0x0000ff00u);
    for (int y = 0; y < h; ++y)
        std::memcpy(&full[static_cast<size_t>(y) * tw], &s.texels[static_cast<size_t>(y) * w], w * 4);
    // A8R8G8B8 petit-boutiste = octets B, G, R, A.
    gl.TexImage2D(TEXTURE_2D, 0, RGBA8, tw, th, 0, BGRA, UNSIGNED_BYTE, full.data());
    res.uploaded = s.texels;
    res.uploaded_w = w;
}

void upload_bounce(const glow::Scene &s) {
    const int tw = power_of_two(s.w), th = power_of_two(s.h);
    if (!res.bounce) gl.GenTextures(1, &res.bounce);
    gl.ActiveTexture(TEXTURE0 + 2);
    gl.BindTexture(TEXTURE_2D, res.bounce);
    if (tw != res.bounce_w || th != res.bounce_h) {
        res.bounce_w = tw; res.bounce_h = th; res.bounce_uploaded.clear();
        texture_params(false);
    }
    if (res.bounce_uploaded_w == s.w && res.bounce_uploaded == s.bounce) return;
    std::vector<std::uint32_t> full(static_cast<size_t>(tw) * th, 0);
    for (int y = 0; y < s.h; ++y)
        std::memcpy(&full[static_cast<size_t>(y) * tw], &s.bounce[static_cast<size_t>(y) * s.w], s.w * 4);
    gl.TexImage2D(TEXTURE_2D, 0, RGBA8, tw, th, 0, BGRA, UNSIGNED_BYTE, full.data());
    res.bounce_uploaded = s.bounce;
    res.bounce_uploaded_w = s.w;
}

struct Region {
    glow::Quad quad;
    const std::vector<int> *lights; // dans res.grid, valable le temps du dessin
};

// Même découpage que glow_d3d9 (régions de REGION cases, lumières qui les atteignent).
std::vector<Region> split(const glow::Scene &s, int world_x0, int world_y0, const glow::Quad &q,
                          const glow::Clip &clip) {
    res.grid.update(s, world_x0, world_y0);
    std::vector<Region> regions;
    const float sx = (q.right - q.left) / (q.tile_right - q.tile_left);
    const float sy = (q.bottom - q.top) / (q.tile_bottom - q.tile_top);
    const auto first = [](int world0, float tile) {
        const int w = world0 + static_cast<int>(std::floor(tile));
        return glow::detail::floor_div(w, glow::REGION) * glow::REGION - world0;
    };
    for (int y = first(world_y0, q.tile_top); y < q.tile_bottom; y += glow::REGION) {
        for (int x = first(world_x0, q.tile_left); x < q.tile_right; x += glow::REGION) {
            Region r;
            r.quad.tile_left = std::fmax(q.tile_left, static_cast<float>(x));
            r.quad.tile_top = std::fmax(q.tile_top, static_cast<float>(y));
            r.quad.tile_right = std::fmin(q.tile_right, static_cast<float>(x + glow::REGION));
            r.quad.tile_bottom = std::fmin(q.tile_bottom, static_cast<float>(y + glow::REGION));
            r.quad.left = q.left + (r.quad.tile_left - q.tile_left) * sx;
            r.quad.top = q.top + (r.quad.tile_top - q.tile_top) * sy;
            r.quad.right = q.left + (r.quad.tile_right - q.tile_left) * sx;
            r.quad.bottom = q.top + (r.quad.tile_bottom - q.tile_top) * sy;
            if (r.quad.right <= clip.left || r.quad.left >= clip.right ||
                r.quad.bottom <= clip.top || r.quad.top >= clip.bottom)
                continue;
            r.lights = &res.grid.at(x, y);
            regions.push_back(std::move(r));
        }
    }
    return regions;
}

void upload_lights(const glow::Scene &s, const std::vector<Region> &regions, float seconds) {
    const int rows = power_of_two(static_cast<int>(regions.size()));
    if (!res.lights) gl.GenTextures(1, &res.lights);
    gl.ActiveTexture(TEXTURE0 + 1);
    gl.BindTexture(TEXTURE_2D, res.lights);
    if (rows != res.light_rows) { res.light_rows = rows; texture_params(false); }
    std::vector<float> data(static_cast<size_t>(rows) * 2 * glow::MAX_LIGHTS * 4, 0.0f);
    res.frames.clear();
    for (const auto &light : s.lights) res.frames.push_back(glow::animate(light, seconds));
    for (size_t row = 0; row < regions.size(); ++row) {
        float *out = &data[row * 2 * glow::MAX_LIGHTS * 4];
        for (size_t i = 0; i < regions[row].lights->size(); ++i) {
            const glow::Frame &f = res.frames[(*regions[row].lights)[i]];
            out[i * 4 + 0] = f.x; out[i * 4 + 1] = f.y; out[i * 4 + 2] = f.radius; out[i * 4 + 3] = f.intensity;
            float *color = out + (glow::MAX_LIGHTS + i) * 4;
            color[0] = f.r; color[1] = f.g; color[2] = f.b;
        }
    }
    gl.TexImage2D(TEXTURE_2D, 0, RGBA32F, 2 * glow::MAX_LIGHTS, rows, 0, RGBA, FLOAT, data.data());
}

// Tout ce que la passe touche, pour le remettre à l'identique (SDL garde son propre
// cache d'état et ne le réapplique pas).
struct Saved {
    GLint program, active, tex[3], array_buffer, vao, viewport[4], scissor[4], unpack_align, unpack_row;
    GLint src_rgb, dst_rgb, src_a, dst_a, eq_rgb, eq_a, attrib_on[2];
    GLboolean blend, scissor_on, depth, cull, mask[4];
};

bool build_grade(std::string &error) {
    if (grade_res.program) return true;
    const GLuint vs = shader(VERTEX_SHADER, VERTEX_SOURCE, error);
    if (!vs) return false;
    const GLuint fs = shader(FRAGMENT_SHADER, GRADE_FRAGMENT, error);
    if (!fs) { gl.DeleteShader(vs); return false; }
    const GLuint p = gl.CreateProgram_();
    gl.AttachShader(p, vs);
    gl.AttachShader(p, fs);
    gl.BindAttribLocation(p, 0, "a_pos");
    gl.BindAttribLocation(p, 1, "a_tile");
    gl.LinkProgram(p);
    gl.DeleteShader(vs);
    gl.DeleteShader(fs);
    GLint ok = 0;
    gl.GetProgramiv(p, LINK_STATUS, &ok);
    if (!ok) { error = "grade link failed"; gl.DeleteProgram(p); return false; }
    grade_res.program = p;
    grade_res.target = gl.GetUniformLocation_(p, "Target");
    grade_res.area = gl.GetUniformLocation_(p, "Area");
    grade_res.grade = gl.GetUniformLocation_(p, "Grade");
    gl.UseProgram(p);
    gl.Uniform1i(gl.GetUniformLocation_(p, "Copy"), 0);
    return true;
}

Saved save() {
    Saved s{};
    gl.GetIntegerv(CURRENT_PROGRAM, &s.program);
    gl.GetIntegerv(ACTIVE_TEXTURE, &s.active);
    for (int i = 0; i < 3; ++i) { gl.ActiveTexture(TEXTURE0 + i); gl.GetIntegerv(TEXTURE_BINDING_2D, &s.tex[i]); }
    gl.GetIntegerv(ARRAY_BUFFER_BINDING, &s.array_buffer);
    s.vao = 0;
    if (gl.BindVertexArray) gl.GetIntegerv(VERTEX_ARRAY_BINDING, &s.vao);
    gl.GetIntegerv(VIEWPORT, s.viewport);
    gl.GetIntegerv(SCISSOR_BOX, s.scissor);
    gl.GetIntegerv(UNPACK_ALIGNMENT, &s.unpack_align);
    gl.GetIntegerv(UNPACK_ROW_LENGTH, &s.unpack_row);
    gl.GetIntegerv(BLEND_SRC_RGB, &s.src_rgb); gl.GetIntegerv(BLEND_DST_RGB, &s.dst_rgb);
    gl.GetIntegerv(BLEND_SRC_ALPHA, &s.src_a); gl.GetIntegerv(BLEND_DST_ALPHA, &s.dst_a);
    gl.GetIntegerv(BLEND_EQUATION_RGB, &s.eq_rgb); gl.GetIntegerv(BLEND_EQUATION_ALPHA, &s.eq_a);
    for (int i = 0; i < 2; ++i) gl.GetVertexAttribiv(i, VERTEX_ATTRIB_ARRAY_ENABLED, &s.attrib_on[i]);
    s.blend = gl.IsEnabled_(BLEND); s.scissor_on = gl.IsEnabled_(SCISSOR_TEST);
    s.depth = gl.IsEnabled_(DEPTH_TEST); s.cull = gl.IsEnabled_(CULL_FACE);
    gl.GetBooleanv(COLOR_WRITEMASK, s.mask);
    return s;
}

void set_enabled(GLenum cap, GLboolean on) { if (on) gl.Enable(cap); else gl.Disable(cap); }

void restore(const Saved &s) {
    for (int i = 0; i < 2; ++i) if (!s.attrib_on[i]) gl.DisableVertexAttribArray(i);
    if (gl.BindVertexArray) gl.BindVertexArray(s.vao);
    gl.BindBuffer(ARRAY_BUFFER, s.array_buffer);
    gl.UseProgram(s.program);
    for (int i = 2; i >= 0; --i) { gl.ActiveTexture(TEXTURE0 + i); gl.BindTexture(TEXTURE_2D, s.tex[i]); }
    gl.ActiveTexture(s.active);
    gl.Viewport(s.viewport[0], s.viewport[1], s.viewport[2], s.viewport[3]);
    gl.Scissor(s.scissor[0], s.scissor[1], s.scissor[2], s.scissor[3]);
    gl.PixelStorei(UNPACK_ALIGNMENT, s.unpack_align);
    gl.PixelStorei(UNPACK_ROW_LENGTH, s.unpack_row);
    gl.BlendFuncSeparate(s.src_rgb, s.dst_rgb, s.src_a, s.dst_a);
    gl.BlendEquationSeparate(s.eq_rgb, s.eq_a);
    set_enabled(BLEND, s.blend); set_enabled(SCISSOR_TEST, s.scissor_on);
    set_enabled(DEPTH_TEST, s.depth); set_enabled(CULL_FACE, s.cull);
    gl.ColorMask(s.mask[0], s.mask[1], s.mask[2], s.mask[3]);
}

} // namespace

bool init(GetProc get_proc, std::string &error) {
    if (loaded) return true;
    if (!get_proc) { error = "SDL_GL_GetProcAddress unavailable"; return false; }
    // Noms OpenGL : « glCreateShader »… (les suffixes _ évitent des macros système).
#define LOAD(unused, name, ret, args) { \
        std::string n = std::string("gl") + #name; if (n.back() == '_') n.pop_back(); \
        gl.name = reinterpret_cast<ret (*) args>(get_proc(n.c_str())); \
        if (!gl.name && n != "glBindVertexArray") { error = "missing " + n; return false; } }
    GL_FUNCS(LOAD)
#undef LOAD
    loaded = true;
    return true;
}

bool draw(const glow::Scene &scene, int world_x0, int world_y0, const glow::Quad &q,
          const glow::Clip &clip, int target_w, int target_h, float seconds, std::string &error,
          float bounce) {
    if (!loaded) { error = "OpenGL functions not loaded"; return false; }
    if (scene.texels.empty() || clip.right <= clip.left || clip.bottom <= clip.top) return true;
    const std::vector<Region> regions = split(scene, world_x0, world_y0, q, clip);
    if (regions.empty()) return true;
    while (gl.GetError_() != NO_ERROR) {} // erreurs antérieures : pas les nôtres

    const Saved saved = save();
    if (!build(error)) { restore(saved); return false; }
    gl.PixelStorei(UNPACK_ALIGNMENT, 4);
    gl.PixelStorei(UNPACK_ROW_LENGTH, 0);
    upload_map(scene);
    upload_lights(scene, regions, seconds);
    const bool bouncing = bounce > 0.0f && scene.bounce.size() == static_cast<size_t>(scene.w) * scene.h;
    if (bouncing) upload_bounce(scene);

    gl.UseProgram(res.program);
    if (gl.BindVertexArray) gl.BindVertexArray(0);
    gl.BindBuffer(ARRAY_BUFFER, 0);
    gl.Viewport(0, 0, target_w, target_h);
    gl.Enable(SCISSOR_TEST);
    // OpenGL compte le scissor depuis le bas.
    gl.Scissor(clip.left, target_h - clip.bottom, clip.right - clip.left, clip.bottom - clip.top);
    gl.Enable(BLEND);
    gl.BlendEquationSeparate(FUNC_ADD, FUNC_ADD);
    gl.BlendFuncSeparate(ONE, ONE, 0, ONE);
    gl.ColorMask(1, 1, 1, 0);
    gl.Disable(DEPTH_TEST);
    gl.Disable(CULL_FACE);
    gl.Uniform4f(res.target, static_cast<float>(target_w), static_cast<float>(target_h), 0, 0);
    gl.Uniform4f(res.map_info, static_cast<float>(scene.w), static_cast<float>(scene.h),
                 1.0f / res.map_w, 1.0f / res.map_h);
    const float wx = static_cast<float>(world_x0), wy = static_cast<float>(world_y0);
    const float bounce_strength = bouncing ? std::fmin(1.3f, 2.0f * bounce) : 0.0f;
    const float bw = bouncing ? 1.0f / res.bounce_w : 0.0f, bh = bouncing ? 1.0f / res.bounce_h : 0.0f;
    gl.ActiveTexture(TEXTURE0); gl.BindTexture(TEXTURE_2D, res.map);
    gl.ActiveTexture(TEXTURE0 + 1); gl.BindTexture(TEXTURE_2D, res.lights);
    gl.ActiveTexture(TEXTURE0 + 2); gl.BindTexture(TEXTURE_2D, bouncing ? res.bounce : 0);

    const auto quad = [&](const glow::Quad &r) {
        const float v[4][4] = {{r.left, r.top, r.tile_left, r.tile_top},
                               {r.right, r.top, r.tile_right, r.tile_top},
                               {r.left, r.bottom, r.tile_left, r.tile_bottom},
                               {r.right, r.bottom, r.tile_right, r.tile_bottom}};
        gl.VertexAttribPointer(0, 2, FLOAT, 0, sizeof(v[0]), &v[0][0]);
        gl.VertexAttribPointer(1, 2, FLOAT, 0, sizeof(v[0]), &v[0][2]);
        gl.EnableVertexAttribArray(0);
        gl.EnableVertexAttribArray(1);
        gl.DrawArrays(TRIANGLE_STRIP, 0, 4);
    };
    if (bouncing) { // éclaircir ce qui est là : dst * (1 + fill)
        gl.Uniform4f(res.bounce_info, bounce_strength, bw, bh, 1.0f);
        gl.BlendFuncSeparate(DST_COLOR, ONE, 0, ONE);
        gl.Uniform4f(res.scene_u, 0.0f, seconds, wx, wy);
        gl.Uniform4f(res.light_row, 0.0f, 0.0f, scene.sky_dimming, 0.0f);
        quad(q);
        gl.BlendFuncSeparate(ONE, ONE, 0, ONE);
    }
    gl.Uniform4f(res.bounce_info, bounce_strength, bw, bh, 0.0f);
    for (size_t row = 0; row < regions.size(); ++row) {
        const Region &r = regions[row];
        gl.Uniform4f(res.scene_u, static_cast<float>(r.lights->size()), seconds, wx, wy);
        gl.Uniform4f(res.light_row, (row + 0.5f) / res.light_rows, scene.has_medium ? 1.0f : 0.0f,
                     scene.sky_dimming, 0.0f);
        quad(r.quad);
    }
    const GLenum err = gl.GetError_();
    restore(saved);
    if (err != NO_ERROR) { error = "OpenGL error " + std::to_string(err); return false; }
    return true;
}

bool grade(const glow::Clip &clip, int target_w, int target_h, float strength, std::string &error) {
    if (!loaded) { error = "OpenGL functions not loaded"; return false; }
    if (strength <= 0 || clip.right <= clip.left || clip.bottom <= clip.top) return true;
    while (gl.GetError_() != NO_ERROR) {}
    const Saved saved = save();
    if (!build_grade(error)) { restore(saved); return false; }
    const int cw = clip.right - clip.left, ch = clip.bottom - clip.top;
    const int gl_x = clip.left, gl_y = target_h - clip.bottom;
    gl.ActiveTexture(TEXTURE0);
    if (!grade_res.copy) gl.GenTextures(1, &grade_res.copy);
    gl.BindTexture(TEXTURE_2D, grade_res.copy);
    if (grade_res.copy_w != cw || grade_res.copy_h != ch) {
        texture_params(false);
        gl.TexImage2D(TEXTURE_2D, 0, RGBA8, cw, ch, 0, RGBA, UNSIGNED_BYTE, nullptr);
        grade_res.copy_w = cw;
        grade_res.copy_h = ch;
    }
    gl.CopyTexSubImage2D(TEXTURE_2D, 0, 0, 0, gl_x, gl_y, cw, ch);
    gl.UseProgram(grade_res.program);
    if (gl.BindVertexArray) gl.BindVertexArray(0);
    gl.BindBuffer(ARRAY_BUFFER, 0);
    gl.Viewport(0, 0, target_w, target_h);
    gl.Enable(SCISSOR_TEST);
    gl.Scissor(gl_x, gl_y, cw, ch);
    gl.Disable(BLEND);
    gl.ColorMask(1, 1, 1, 0);
    gl.Disable(DEPTH_TEST);
    gl.Disable(CULL_FACE);
    gl.Uniform4f(grade_res.target, static_cast<float>(target_w), static_cast<float>(target_h), 0, 0);
    gl.Uniform4f(grade_res.area, static_cast<float>(gl_x), static_cast<float>(gl_y), 1.0f / cw, 1.0f / ch);
    gl.Uniform4f(grade_res.grade, strength, 0, 0, 0);
    const float l = static_cast<float>(clip.left), r = static_cast<float>(clip.right);
    const float t = static_cast<float>(clip.top), b = static_cast<float>(clip.bottom);
    const float v[4][4] = {{l, t, 0, 0}, {r, t, 0, 0}, {l, b, 0, 0}, {r, b, 0, 0}};
    gl.VertexAttribPointer(0, 2, FLOAT, 0, sizeof(v[0]), &v[0][0]);
    gl.VertexAttribPointer(1, 2, FLOAT, 0, sizeof(v[0]), &v[0][2]);
    gl.EnableVertexAttribArray(0);
    gl.EnableVertexAttribArray(1);
    gl.DrawArrays(TRIANGLE_STRIP, 0, 4);
    const GLenum err = gl.GetError_();
    restore(saved);
    if (err != NO_ERROR) { error = "OpenGL error " + std::to_string(err) + " (grade)"; return false; }
    return true;
}

void release() {
    if (!loaded) return;
    if (grade_res.program) gl.DeleteProgram(grade_res.program);
    if (grade_res.copy) gl.DeleteTextures(1, &grade_res.copy);
    grade_res = GradeResources{};
    if (res.program) gl.DeleteProgram(res.program);
    const GLuint t[3] = {res.map, res.lights, res.bounce};
    for (GLuint id : t) if (id) gl.DeleteTextures(1, &id);
    res = Resources{};
}

void forget() {
    grade_res = GradeResources{};
    res = Resources{};
}

} // namespace glow_gl

#endif
