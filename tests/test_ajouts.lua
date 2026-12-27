-- socle/ajouts : dossier « PGM - Ajouts » où le joueur dépose polices et musiques.
local T = {}
local function prepare()
    _n_ajouts = (_n_ajouts or 0) + 1
    local racine = (os.getenv('TMPDIR') or '/tmp') .. '/ajouts-' .. os.time() .. '-' .. _n_ajouts; os.execute('rm -rf "' .. racine .. '"'); os.execute('mkdir -p "' .. racine .. '"')
    dfhack.filesystem = {
        isdir = function(p) return os.execute('test -d "' .. p .. '"') == 0 or os.execute('test -d "' .. p .. '"') == true end,
        isfile = function(p) local f = io.open(p, 'r'); if f then f:close(); return true end; return false end,
        mkdir_recursive = function(p) os.execute('mkdir -p "' .. p .. '"'); return true end,
        listdir = function(p) local t = {}; local h = io.popen('ls -A "' .. p .. '" 2>/dev/null'); for l in h:lines() do t[#t+1] = l end; h:close(); return t end,
    }
    local A = reqscript('tradfr/socle/ajouts')
    A._racine = racine
    return A, racine
end
local function toucher(p) local f = io.open(p, 'w'); f:write('x'); f:close() end
function T.test_ajouts_dossier_absent_cree_avec_lisezmoi()
    local A, r = prepare()
    local d = A.dossier('Polices')
    assert(d == r .. '/PGM - Ajouts/Polices', tostring(d))
    assert(dfhack.filesystem.isdir(d))
    assert(dfhack.filesystem.isfile(r .. '/PGM - Ajouts/LISEZMOI - README.txt'))
end
function T.test_ajouts_lister_filtre_extensions()
    local A = prepare()
    local d = A.dossier('Polices')
    toucher(d .. '/b.TTF'); toucher(d .. '/a.png'); toucher(d .. '/c.otf'); toucher(d .. '/notes.txt')
    local l = A.lister('Polices', { 'png', 'ttf', 'otf' })
    assert(#l == 3, #l)
    assert(l[1].nom == 'a' and l[1].ext == 'png' and l[1].chemin == d .. '/a.png')
    assert(l[2].nom == 'b' and l[2].ext == 'ttf')
end
function T.test_ajouts_lister_noms_accentues()
    local A = prepare()
    local d = A.dossier('Polices')
    toucher(d .. '/Ma police élégante.ttf')
    local l = A.lister('Polices', { 'ttf' })
    assert(#l == 1 and l[1].nom == 'Ma police élégante', l[1] and l[1].nom)
end
function T.test_ajouts_lister_dossier_vide()
    local A = prepare()
    assert(#A.lister('Musiques', { 'ogg' }) == 0)
end
return T
