-- Même chose pour le moteur DFHack : luajit traduction/outils/rejouer-dfhack.lua fichier (depuis Refonte/tradfr)
package.path='./tests/?.lua;'..package.path; require('faux_dfhack')
local M=reqscript('tradfr/traduction/moteur')
local env=getfenv and getfenv(M.charger) or M
env._chemin_dico='traduction/donnees/dictionnaire.csv'; env._getenv=function() return '0' end; env.releve=function() end
M.charger()
for l in io.lines(arg[1]) do local s=l:match('^%[%w+%] (.*)$')
 if s then local t=M.traduire(s) if t==s then print('= '..s) else print('> '..s..'\t'..t) end end end
