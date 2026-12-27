#pragma once
// PGM (volet 10) : choix du rendu de la lueur. Sous Linux, OpenGL quand le moteur SDL
// du jeu est « opengl » ; après un échec GL, version processeur (sdl) jusqu'à la fin.
#include "settings.h"
#include <string_view>

namespace glow {

inline settings::GlowBackend choose(settings::GlowBackend requested, std::string_view sdl_renderer_name,
                                    bool gl_failed, bool d3d9_ready) {
    using settings::GlowBackend;
    if (requested == GlowBackend::Sdl) return GlowBackend::Sdl;
    if (requested == GlowBackend::D3D9) return d3d9_ready ? GlowBackend::D3D9 : GlowBackend::Sdl;
    if (requested == GlowBackend::Auto && d3d9_ready) return GlowBackend::D3D9;
    if (!gl_failed && sdl_renderer_name == "opengl") return GlowBackend::Gl;
    return GlowBackend::Sdl;
}

} // namespace glow
