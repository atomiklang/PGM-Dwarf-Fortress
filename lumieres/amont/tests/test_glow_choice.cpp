// Choix du rendu de la lueur (PGM, volet 10).
// g++ -std=c++20 -Isrc -Isrc/glow tests/test_glow_choice.cpp
#include "settings.h"
#include "glow_choice.h"
#include <cstdio>

static int failures = 0;
#define CHECK(c) do { if (!(c)) { std::printf("FAIL %s:%d %s\n", __FILE__, __LINE__, #c); ++failures; } } while (0)
using settings::GlowBackend;

int main() {
    // choix_auto_opengl_donne_gl
    CHECK(glow::choose(GlowBackend::Auto, "opengl", false, false) == GlowBackend::Gl);
    // choix_rendu_hors_opengl_reste_sdl
    CHECK(glow::choose(GlowBackend::Auto, "software", false, false) == GlowBackend::Sdl);
    CHECK(glow::choose(GlowBackend::Auto, "vulkan", false, false) == GlowBackend::Sdl);
    CHECK(glow::choose(GlowBackend::Auto, "opengles2", false, false) == GlowBackend::Sdl);
    // choix_rendu_apres_echec_gl_reste_sdl
    CHECK(glow::choose(GlowBackend::Auto, "opengl", true, false) == GlowBackend::Sdl);
    CHECK(glow::choose(GlowBackend::Gl, "opengl", true, false) == GlowBackend::Sdl);
    // choix_force_sdl
    CHECK(glow::choose(GlowBackend::Sdl, "opengl", false, false) == GlowBackend::Sdl);
    // choix_windows_inchange
    CHECK(glow::choose(GlowBackend::Auto, "direct3d", false, true) == GlowBackend::D3D9);
    CHECK(std::string(settings::backend_name(GlowBackend::Gl)) == "gl");
    std::printf(failures ? "%d échec(s)\n" : "OK\n", failures);
    return failures ? 1 : 0;
}
