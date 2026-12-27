// PGM (volet 10) : passe de lueur en OpenGL, pendant Linux de glow_d3d9.
// Même scène, même programme (traduit en GLSL), même contrat : ajoute la lueur à la
// cible courante du moteur SDL « opengl » et remet tout l'état OpenGL comme avant.
#pragma once

#include "glow_d3d9.h" // glow::Quad, glow::Clip

#include <string>
#include <vector>

namespace glow_gl {

using GetProc = void *(*)(const char *name);

// Charge les fonctions OpenGL et compile le programme. Fil du rendu seulement
// (le contexte du jeu doit être courant). Faux avec un message en cas d'échec.
bool init(GetProc get_proc, std::string &error);

// target_w/target_h : taille de la cible en pixels (SDL_GetRendererOutputSize).
bool draw(const glow::Scene &scene, int world_x0, int world_y0, const glow::Quad &quad,
          const glow::Clip &clip, int target_w, int target_h, float seconds, std::string &error,
          float bounce = 0.0f);

// Retouche des couleurs sur la zone de carte (strength dans [0,1]).
bool grade(const glow::Clip &clip, int target_w, int target_h, float strength, std::string &error);

// Libère textures et programme. Fil du rendu ; sans effet si rien n'est créé.
void release();

// Le contexte OpenGL a été remplacé (nouveau moteur SDL) : oublie les anciens numéros sans
// rien détruire, ils peuvent désigner autre chose dans le nouveau contexte.
void forget();

} // namespace glow_gl
