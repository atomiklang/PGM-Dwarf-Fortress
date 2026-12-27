// Descriptions d'objets (fiche d'un objet, artefacts) : une phrase anglaise connue -> une phrase fran‡aise entiŠre.
// Fichier en cp850. Inclus par le moteur aprŠs apply_modeles ; aucune adresse du jeu ici.
// RŠgle : si la phrase n'est pas reconnue, on rend 0 et le moteur continue comme avant.
static char *traduire_etiquettes(const char *s, size_t n, size_t *outn);

typedef struct { char *b; size_t n, c; } tampon_t;
static void tp(tampon_t *t, const char *s, size_t l) { buf_add(&t->b, &t->n, &t->c, s, l); }
static void tz(tampon_t *t, const char *s) { tp(t, s, strlen(s)); }
static int ob_deb(const char *p, size_t l, const char *m) { size_t z = strlen(m); return l > z && !memcmp(p, m, z); }
static int ob_fin(const char *p, size_t l, const char *m) { size_t z = strlen(m); return l > z && !memcmp(p + l - z, m, z); }
static int ob_maj(char c) { return c >= 'A' && c <= 'Z'; }

// Genre du premier mot fran‡ais. Liste relue ; le reste est masculin.
static const char *OB_FEM = " autobiographie biographie chronique encyclop‚die g‚n‚alogie histoire lettre nouvelle r‚daction taverne tour ville cit‚ colonie forteresse bibliothŠque retraite aigue-marine amulette anche araign‚e arbalŠte armoire armure assiette attelle autruche bague balle bibliothŠque biche bille bˆte botte boucle bouilloire bouteille boŒte brouette b‚quille b–che cage cagoule caisse calotte canne cape capsule carapace chaise chalemie chaussette chausse chaussure chauve-souris chemise chŠvre chope chouette chaŒne coiffe corde corne cornemuse coquille coulisse coupe couronne cr‚ature cruche cuillŠre cuirasse cymbalette dague d‚fense dent ‚caille ‚cuelle enclume ‚pauliŠre ‚p‚e ‚toile faucille faux femme femme-serpent feuille figurine flasque fleur flŠche fl‚chette fl–te forge forteresse fourche fourchette fourmi fourrure fronde gemme girafe graine grande grenouille grille griffe hache hachette hallebarde harpe houe hydre image jarre jupe laine lame lampe lance lanterne licorne limace loupe loutre louche lune lyre machette main marmite marmotte masse massue meule mini-forge mitaine montagne monture mouche opale outre peau pelle perle piŠce pierre pioche pique plante plume poche pochette pointe porte potion poudre poup‚e poutre poˆle presse-pur‚e p‚dale queue racine rƒpe reine reliure robe roche roue ruche sacqueboute sandale sarbacane scie section sirŠne soie statue statuette stŠle sorciŠre souris table tablette taupe tariŠre tasse tˆte tige toge tong torche tortue tour tourmaline trappe tunique turquoise urne vache vague vanne vase-de-nuit veste vielle vigne vitrine voile ";
static int ob_fem(const char *p, size_t l) {
    size_t w = 0; while (w < l && p[w] != ' ' && p[w] != ',') w++;
    if (!w || w > 30) return 0;
    char k[40]; k[0] = ' '; memcpy(k + 1, p, w); if (ob_maj(k[1])) k[1] = (char)(k[1] + 32); k[w + 1] = ' '; k[w + 2] = 0;
    return strstr(OB_FEM, k) != NULL;
}
static int ob_plur(const char *p, size_t l) {                 // premier mot au pluriel ?
    static const char *sing = " chaos codex bras os corps pavois harnais gilet-harnais carquois obus bois cuirs ours souris chauve-souris jaspis talus faux houx noix choix ananas sas poids lapis lynx sphinx ";
    size_t w = 0; while (w < l && p[w] != ' ' && p[w] != ',') w++;
    if (w < 2 || (p[w-1] != 's' && p[w-1] != 'x') || w > 30) return 0;
    char k[40]; k[0] = ' '; memcpy(k + 1, p, w); k[w + 1] = ' '; k[w + 2] = 0;
    return strstr(sing, k) == NULL;
}
// Ajoute un adjectif juste avant ® en ... ¯ : ® ‚p‚e longue en mithril ¯ -> ® ‚p‚e longue runique en mithril ¯
static void ob_inserer(tampon_t *t, const char *adj) {
    char *e = t->b ? memmem(t->b, t->n, " en ", 4) : NULL; size_t pos = e ? (size_t)(e - t->b) : t->n, z = strlen(adj);
    tp(t, adj, z);
    if (pos + z < t->n) { memmove(t->b + pos + z, t->b + pos, t->n - z - pos); memcpy(t->b + pos, adj, z); }
}
static int ob_exact(const char *p, size_t l, tampon_t *t) {
    if (!l) return 0;
    const entry_t *e = tab_get(p, l); if (e) { tp(t, e->val, e->vlen); return 1; }
    size_t on = 0; char *o = NULL;
    if (memchr(p, '[', l)) o = traduire_etiquettes(p, l, &on);
    else { o = apply_modeles(p, l, &on); if (!o) o = casse_inverse(p, l, &on); }
    if (o) { tp(t, o, on); free(o); return 1; }
    return 0;
}
static const char *OB_QUAL[][2] = {{"well-crafted "," de bonne facture"},{"finely-crafted "," de belle facture"},{"superior "," de qualit‚ sup‚rieure"},
    {"superior quality "," de qualit‚ sup‚rieure"},{"exceptional "," d'une qualit‚ exceptionnelle"},{"masterful "," d'une qualit‚ magistrale"},{NULL,NULL}};
static const char *OB_TAILLE[][3] = {   // anglais, taille d'une gemme, forme d'un cabochon (pluriel)
    {"rectangular ","rectangulaire","rectangulaires"},{"round brilliant cut ","brillant rond",NULL},{"round ","ronde","ronds"},{"oval ","ovale","ovales"},
    {"square cut ","carr‚e",NULL},{"square ","carr‚e","carr‚s"},{"cushion cut ","coussin",NULL},{"cushion ","coussin","coussin"},{"pear cut ","poire",NULL},{"table cut ","table",NULL},
    {"emerald cut ","‚meraude",NULL},{"triangle cut ","triangle",NULL},{"triangular ","triangulaire","triangulaires"},{"baguette cut ","baguette",NULL},{"marquise cut ","marquise",NULL},
    {"briolette cut ","briolette",NULL},{"rose cut ","rose",NULL},{"trilliant cut ","trillant",NULL},{"princess cut ","princesse",NULL},{"heart cut ","coeur",NULL},{"single cut ","simple",NULL},{NULL,NULL,NULL}};
static void ob_sujet(const char *p, size_t l, tampon_t *t);
#ifdef _WIN32
#define PAR_FIL                                                               // Windows : le moteur est toujours appel‚ sous verrou
#else
#define PAR_FIL __thread
#endif
static PAR_FIL int ob_rate;                                                 // un nom n'a pas pu ˆtre traduit
// Nom d'objet ou de matiŠre. Rend 1 si traduit ; sinon recopie l'anglais et rend 0.
static int ob_nom(const char *p, size_t l, tampon_t *t) {
    for (int k = 0; OB_QUAL[k][0]; k++) if (ob_deb(p, l, OB_QUAL[k][0]) && !tab_get(p, l)) { size_t z = strlen(OB_QUAL[k][0]); int r = ob_nom(p + z, l - z, t); tz(t, OB_QUAL[k][1]); return r; }
    if (ob_deb(p, l, "runeforged ")) { tampon_t a = {0}; int r = ob_nom(p + 11, l - 11, &a); ob_inserer(&a, " runique"); tp(t, a.b, a.n); free(a.b); return r; }
    for (int k = 0; OB_TAILLE[k][0]; k++) if (ob_deb(p, l, OB_TAILLE[k][0])) {
        const char *q = p + strlen(OB_TAILLE[k][0]); size_t m = l - strlen(OB_TAILLE[k][0]);
        if (OB_TAILLE[k][2] && m == 9 && !memcmp(q, "cabochons", 9)) { tz(t, "cabochons "); tz(t, OB_TAILLE[k][2]); return 1; }
        if (OB_TAILLE[k][2] && ob_fin(q, m, " cabochons")) { tz(t, "cabochons "); tz(t, OB_TAILLE[k][2]); tz(t, " de "); return ob_nom(q, m - 10, t); }
        if (memmem(OB_TAILLE[k][0], strlen(OB_TAILLE[k][0]), " cut ", 5)) {
            int r = 1; if (m == 4 && !memcmp(q, "gems", 4)) tz(t, "gemmes"); else if (m == 3 && !memcmp(q, "gem", 3)) tz(t, "gemme"); else r = ob_nom(q, m, t);
            tz(t, " en taille "); tz(t, OB_TAILLE[k][1]); return r; }
    }
    static const char *cote[][3] = {{" left "," gauche"," gauche"},{" right "," droit"," droite"},{NULL,NULL,NULL}};
    for (int k = 0; cote[k][0]; k++) { const char *c = memmem(p, l, cote[k][0], strlen(cote[k][0])); size_t z = strlen(cote[k][0]);
        if (c && l < 200 && !memchr(c + z, ' ', (size_t)(p + l - c - z))) {
            char s[208]; size_t a = (size_t)(c - p); memcpy(s, p, a + 1); memcpy(s + a + 1, c + z, l - a - z);
            tampon_t r = {0}; int ok = ob_nom(s, l - z + 1, &r); ob_inserer(&r, cote[k][ob_fem(r.b, r.n) ? 2 : 1]); tp(t, r.b, r.n); free(r.b); return ok; } }
    static const char *repr[] = {" statue of "," figurine of "," statuette of ",NULL};
    for (int k = 0; repr[k]; k++) { const char *c = memmem(p, l, repr[k], strlen(repr[k])); if (c) {
        size_t z = strlen(repr[k]); int r = ob_nom(p, (size_t)(c - p) + z - 4, t); tz(t, " repr‚sentant "); ob_sujet(c + z, (size_t)(p + l - c) - z, t); return r; } }
    if (ob_fin(p, l, "-bound codex")) { tz(t, "codex reli‚ en "); return ob_nom(p, l - 12, t); }
    if (ob_exact(p, l, t)) return 1;
    if (l > 4 && p[l-1] == 's' && p[l-2] != 's' && !memchr(p, '[', l)) {      // pluriel inconnu, singulier connu : ® milk opals ¯
        tampon_t r = {0};
        if (ob_exact(p, l - 1, &r) || (ob_fin(p, l, "es") && ob_exact(p, l - 2, &r))) {
            size_t i = 0;
            while (i < r.n) { size_t j = i; while (j < r.n && r.b[j] != ' ') j++;
                int lien = (j - i == 2 && (!memcmp(r.b + i, "de", 2) || !memcmp(r.b + i, "en", 2) || !memcmp(r.b + i, "du", 2) || !memcmp(r.b + i, "au", 2))) || (j - i > 2 && r.b[i+1] == '\'') || (j - i == 1);
                if (lien) break;
                tp(t, r.b + i, j - i); if (r.b[j-1] != 's' && r.b[j-1] != 'x' && r.b[j-1] != 'z') tz(t, "s"); if (j < r.n) tz(t, " "); i = j + 1; }
            if (i < r.n) tp(t, r.b + i, r.n - i);
            free(r.b); return 1; }
        free(r.b); }
    ob_rate = 1; tp(t, p, l); return 0;
}
static size_t ob_article(const char *p, size_t l) { return ob_deb(p, l, "an ") ? 3 : ob_deb(p, l, "a ") ? 2 : 0; }
// Un ‚l‚ment d'une image : ® a tower-cap ¯, ® two sparrows ¯, ® dwarves ¯, ® Iden the dwarf ¯, ® the dwarf Iden ¯
static void ob_un(const char *p, size_t l, tampon_t *t) {
    static const char *nb[][2] = {{"two ","deux "},{"three ","trois "},{"four ","quatre "},{"five ","cinq "},{"six ","six "},{"seven ","sept "},{"eight ","huit "},{"nine ","neuf "},{"ten ","dix "},{NULL,NULL}};
    size_t a = ob_article(p, l);
    if (a) { tampon_t r = {0}; ob_nom(p + a, l - a, &r); tz(t, ob_fem(r.b, r.n) ? "une " : "un "); tp(t, r.b, r.n); free(r.b); return; }
    for (int k = 0; nb[k][0]; k++) if (ob_deb(p, l, nb[k][0])) { size_t z = strlen(nb[k][0]); tz(t, nb[k][1]); ob_nom(p + z, l - z, t); return; }
    if (ob_deb(p, l, "the ") || (ob_deb(p, l, "The ") && !ob_maj(p[4]))) {
        const char *q = p + 4; size_t m = l - 4, i = 0;                       // ® the dwarf Iden ¯ : le nom propre commence … la premiŠre majuscule
        while (i < m && !((ob_maj(q[i]) || (unsigned char)q[i] >= 0x80) && (!i || q[i-1] == ' '))) i++;
        if (!i) { tp(t, p, l); return; }
        size_t f = i; while (f && q[f-1] == ' ') f--;
        tampon_t r = {0}; ob_nom(q, f, &r);
        if (r.n > 3 && (!memcmp(r.b, "la ", 3) || !memcmp(r.b, "le ", 3))) { memmove(r.b, r.b + 3, r.n - 3); r.n -= 3; }     // l'article est d‚j… dans l'entr‚e
        tz(t, ob_plur(r.b, r.n) ? "les " : r.n && voyelle((unsigned char)r.b[0]) ? "l'" : ob_fem(r.b, r.n) ? "la " : "le ");
        tp(t, r.b, r.n); free(r.b); if (i < m) { tz(t, " "); tp(t, q + i, m - i); } return; }
    if (l && (ob_maj(p[0]) || (unsigned char)p[0] >= 0x80)) {
        const char *c = NULL; for (size_t i = 1; i + 5 < l; i++) if (!memcmp(p + i, " the ", 5) && !ob_maj(p[i+5])) c = p + i;
        if (c) { tp(t, p, (size_t)(c - p)); tz(t, " ("); ob_nom(c + 5, (size_t)(p + l - c) - 5, t); tz(t, ")"); return; }
        tp(t, p, l); return; }
    tz(t, "des "); ob_nom(p, l, t);
}
static size_t ob_sep(const char *p, size_t l, size_t i, size_t *z) {          // prochain ® , ¯ / ® and ¯
    for (size_t j = i; j < l; j++) {
        if (j + 6 < l && !memcmp(p + j, ", and ", 6)) { *z = 6; return j; }
        if (j + 5 < l && !memcmp(p + j, " and ", 5)) { *z = 5; return j; }
        if (j + 2 < l && !memcmp(p + j, ", ", 2)) { *z = 2; return j; }
    }
    *z = 0; return l;
}
static void ob_liste(const char *p, size_t l, tampon_t *t, int sujet) {
    size_t i = 0, z = 0;
    while (i < l) { size_t j = ob_sep(p, l, i, &z); if (sujet) ob_un(p + i, j - i, t); else ob_nom(p + i, j - i, t);
        if (!z) break; tz(t, z == 2 ? ", " : sujet ? " et " : " et de "); i = j + z; }
}
static void ob_sujet(const char *p, size_t l, tampon_t *t) { ob_liste(p, l, t, 1); }
static void ob_de(const char *p, size_t l, tampon_t *t) {                     // ® de ¯ + sujet, avec contraction
    tampon_t r = {0}; ob_sujet(p, l, &r);
    if (r.n > 3 && !memcmp(r.b, "le ", 3)) { tz(t, "du "); tp(t, r.b + 3, r.n - 3); }
    else if (r.n > 4 && (!memcmp(r.b, "les ", 4) || !memcmp(r.b, "des ", 4))) { tz(t, "des "); tp(t, r.b + 4, r.n - 4); }
    else { tz(t, "de "); tp(t, r.b, r.n); }
    free(r.b);
}
static void ob_date(const char *p, size_t l, tampon_t *t) {                   // ® 32 ¯, ® the early spring of 96 during ... ¯
    static const char *sai[][3] = {{"spring","du printemps","printemps"},{"summer","de l'‚t‚","‚t‚"},{"autumn","de l'automne","automne"},{"winter","de l'hiver","hiver"},{NULL,NULL,NULL}};
    const char *d = memmem(p, l, " during ", 8); size_t f = d ? (size_t)(d - p) : l, i = 0; int q = 0;
    if (ob_deb(p, f, "the ")) i = 4;
    if (ob_deb(p + i, f - i, "early ")) { q = 1; i += 6; } else if (ob_deb(p + i, f - i, "late ")) { q = 2; i += 5; } else if (ob_deb(p + i, f - i, "mid")) { q = 3; i += 3; if (p[i] == '-' || p[i] == ' ') i++; }
    int k = 0; for (; sai[k][0]; k++) if (ob_deb(p + i, f - i, sai[k][0])) break;
    if (sai[k][0]) { i += strlen(sai[k][0]); if (ob_deb(p + i, f - i, " of ")) i += 4;
        tz(t, q == 1 ? "au d‚but " : q == 2 ? "… la fin " : q == 3 ? "… la mi-" : k ? "… l'" : "au "); tz(t, q == 1 || q == 2 ? sai[k][1] : sai[k][2]); tz(t, " "); tp(t, p + i, f - i); }
    else { tz(t, "en "); tp(t, p, f); }
    if (d) { tz(t, ", pendant "); tp(t, d + 8, (size_t)(p + l - d) - 8); }
}
static const char *OB_PARE[][2] = {{"encrusted with ","incrust‚ de "},{"decorated with ","d‚cor‚ de "},{"encircled with bands of ","cercl‚ de bandes de "},{"studded with ","clout‚ de "},
    {"adorned with hanging rings of ","orn‚ d'anneaux de "},{"menaces with spikes of ","h‚riss‚ de pointes de "},{NULL,NULL}};
static int ob_pare(const char *p, size_t l) { for (int k = 0; OB_PARE[k][0]; k++) if (ob_deb(p, l, OB_PARE[k][0])) return k; return -1; }
static const struct { const char *en, *un, *des; } OB_VERBE[] = {   // actions des images ; ® ... S2 ¯ quand l'anglais finit par une espace
    {"laboring","travaille","travaillent"},{"traveling","voyage","voyagent"},{"striking a menacing pose","prend une pose mena‡ante","prennent une pose mena‡ante"},
    {"making a plaintive gesture","fait un geste plaintif","font un geste plaintif"},{"making a submissive gesture","fait un geste de soumission","font un geste de soumission"},
    {"cringing","se recroqueville","se recroquevillent"},{"weeping","pleure","pleurent"},{"praying","prie","prient"},{"burning","br–le","br–lent"},{"screaming","hurle","hurlent"},
    {"laughing","rit","rient"},{"in a fetal position","est en position foetale","sont en position foetale"},{"starving","meurt de faim","meurent de faim"},
    {"surrounded by ","entoure ","entourent "},{"contemplating ","contemple ","contemplent "},{"admiring ","admire ","admirent "},{"greeting ","salue ","saluent "},{"refusing ","repousse ","repoussent "},
    {"speaking with ","parle avec ","parlent avec "},{"embracing ","‚treint ","‚treignent "},{"striking down ","terrasse ","terrassent "},{"devouring ","d‚vore ","d‚vorent "},{"torturing ","torture ","torturent "},
    {"fighting with ","combat ","combattent "},{"prostrating himself before ","se prosterne devant ","se prosternent devant "},{"prostrating herself before ","se prosterne devant ","se prosternent devant "},
    {"prostrating itself before ","se prosterne devant ","se prosternent devant "},{"prostrating themselves before ","se prosterne devant ","se prosternent devant "},{NULL,NULL,NULL}};
static const char *ob_der(const char *p, size_t l, const char *m) {           // derniŠre occurrence
    size_t z = strlen(m); if (l < z) return NULL;
    for (size_t i = l - z + 1; i-- > 0; ) if (!memcmp(p + i, m, z)) return p + i;
    return NULL;
}
static const entry_t *ob_style(const char *p, size_t l) {                     // jugement sur le style : entr‚e propre aux livres d'abord
    char k[160]; if (!l || l > 120) return NULL;
    memcpy(k, "style: ", 7); memcpy(k + 7, p, l); const entry_t *e = tab_get(k, l + 7); return e ? e : tab_get(p, l);
}
static void ob_lieu(const char *p, size_t l, tampon_t *t) { while (l && *p == ' ') { p++; l--; } tz(t, ", … "); tp(t, p, l); }
// R‚cit d'un ‚vŠnement : ® the marriage of A and B in 19 ¯. {W} = quelqu'un (de + nom), {S} = quelqu'un, {N} = nom propre, {P} = m‚tier ou fonction.
static const struct { const char *en, *fr; } OB_EVEN[] = {
    {"the appointment of {W} to the position of {P} of {N}","la nomination {W} au poste de {P} de {N}"},{"the appointment of {W} to the position of {P}","la nomination {W} au poste de {P}"},
    {"the election of {W} to the position of {P} of {N}","l'‚lection {W} au poste de {P} de {N}"},{"the election of {W} to the position of {P}","l'‚lection {W} au poste de {P}"},
    {"the ascension of {W} to the position of {P} of {N}","l'accession {W} au poste de {P} de {N}"},{"the ascension of {W} to the position of {P}","l'accession {W} au poste de {P}"},
    {"the rise of {W} as an enemy of {N}","l'hostilit‚ croissante {W} envers {N}"},
    {"the acceptance of {W} as a member of {N}","l'admission {W} parmi {N}"},
    {"the career change from {P} to {P} of {W}{L}","la reconversion {W}, de {P} … {P}{L}"},
    {"the start as a {P} of {W}{L}","les d‚buts {W} comme {P}{L}"},{"the start as an {P} of {W}{L}","les d‚buts {W} comme {P}{L}"},
    {"the settling of {W}{L}","l'installation {W}{L}"},{"the visit of {W}{L}","la visite {W}{L}"},{"the exile of {W}{L}","l'exil {W}{L}"},
    {"the denial of apprenticeship of {W} under {W}{L}","le refus d'apprentissage {W} auprŠs {W}{L}"},
    {"the apprenticeship of {W} under {W}{L}","l'apprentissage {W} auprŠs {W}{L}"},
    {"the studies of {W}{L} in order to be with the master","les ‚tudes {W} auprŠs de son maŒtre{L}"},{"the studies of {W}{L}","les ‚tudes {W}{L}"},
    {"the working of {W} at {N}{L}","le travail {W} dans {N}{L}"},
    {"the marriage of {W} and {W}{L}","le mariage {W} et {W}{L}"},{"the divorce of {W} and {W}{L}","le divorce {W} et {W}{L}"},
    {"the authoring of {N} by {S}{L}","l'‚criture de {N} par {S}{L}"},
    {"the storing of {N} in {N} by {S}","le d‚p“t de {N} … {N} par {S}"},{"the creation of {N} in {N} by {S}","la construction de {N} … {N} par {S}"},
    {"the foundation of {N} by {N} of {N}","la fondation de {N} par {N}, de {N}"},{"the foundation of {N} by {N}","la fondation de {N} par {N}"},
    {"the abduction of {W} by {S}{L}","l'enlŠvement {W} par {S}{L}"},{"the killing of {W} by {S}{L}","la mort {W}, sous les coups de {S}{L}"},
    {"{W}'s attack on {S}","l'attaque {W} contre {S}"},{NULL,NULL}};
typedef struct { const char *p; size_t l; char k; } ob_part_t;
static int ob_apparier(const char *m, const char *p, size_t l, ob_part_t *v, int n) {   // apparie en essayant chaque coupure ; rend le nombre de parts ou -1
    if (!*m) return l ? -1 : n;
    if (*m != '{') { size_t z = 0; while (m[z] && m[z] != '{') z++; if (l < z || memcmp(p, m, z)) return -1; return ob_apparier(m + z, p + z, l - z, v, n); }
    char k = m[1]; const char *suite = m + 3; if (n >= 6) return -1;
    if (k == 'L') {                                                           // lieu facultatif : ® in Rockworship ¯
        v[n].k = k; v[n].p = p; v[n].l = 0;
        if (l > 4 && !memcmp(p, " in ", 4)) { size_t a = 4; while (a < l && p[a] == ' ') a++;
            if (a < l && (ob_maj(p[a]) || (unsigned char)p[a] >= 0x80)) for (size_t i = l; i > a; i--) { v[n].p = p + a; v[n].l = i - a; int r = ob_apparier(suite, p + i, l - i, v, n + 1); if (r >= 0) return r; } }
        v[n].l = 0; return ob_apparier(suite, p, l, v, n + 1);
    }
    for (size_t i = 1; i <= l; i++) {
        if (*suite && *suite != '{' && (i >= l || p[i] != *suite)) continue;   // la suite fixe doit commencer ici
        if (*suite == '{' && i < l && memcmp(p + i, " in ", l - i < 4 ? l - i : 4)) continue;
        if (!*suite && i < l) continue;
        if (k == 'W' && !(ob_deb(p, l, "the ") || ob_maj(p[0]) || (unsigned char)p[0] >= 0x80)) return -1;
        if (k == 'S' && !(ob_deb(p, l, "the ") || ob_maj(p[0]) || (unsigned char)p[0] >= 0x80)) return -1;
        if (k == 'N' && !(ob_maj(p[0]) || (unsigned char)p[0] >= 0x80)) return -1;
        if (k == 'P' && (ob_maj(p[0]) || i > 40)) return -1;
        v[n].p = p; v[n].l = i; v[n].k = k; int r = ob_apparier(suite, p + i, l - i, v, n + 1); if (r >= 0) return r;
    }
    return -1;
}
static int ob_evenement(const char *p, size_t l, tampon_t *t) {
    const entry_t *e = tab_get(p, l); if (e) { tp(t, e->val, e->vlen); return 1; }
    const char *in = NULL;                                                    // date en fin de phrase
    for (size_t i = 0; i + 4 < l; i++) if (!memcmp(p + i, " in ", 4)) { const char *x = p + i + 4; size_t xl = l - i - 4;
        if (x[0] >= '0' && x[0] <= '9') { in = p + i; break; }
        static const char *d[] = {"the early ","the late ","the mid","the spring ","the summer ","the autumn ","the winter ",NULL};
        int ok = 0; for (int k = 0; d[k]; k++) if (ob_deb(x, xl, d[k])) ok = 1;
        if (ok) { in = p + i; break; } }
    size_t c = in ? (size_t)(in - p) : l; tampon_t r = {0}; ob_part_t v[6]; int fait = 0;
    for (int m = 0; OB_EVEN[m].en && !fait; m++) {
        int n = ob_apparier(OB_EVEN[m].en, p, c, v, 0); if (n < 0) continue;
        r.n = 0; ob_rate = 0; char pris[6] = {0};
        for (const char *f = OB_EVEN[m].fr; *f; ) {
            if (*f != '{') { tp(&r, f, 1); f++; continue; }
            int k = 0; while (k < n && (pris[k] || v[k].k != f[1])) k++;
            if (k < n) { pris[k] = 1;
                if (f[1] == 'W') ob_de(v[k].p, v[k].l, &r); else if (f[1] == 'S') ob_sujet(v[k].p, v[k].l, &r); else if (f[1] == 'P') ob_nom(v[k].p, v[k].l, &r);
                else if (f[1] == 'L') { if (v[k].l) ob_lieu(v[k].p, v[k].l, &r); } else tp(&r, v[k].p, v[k].l); }
            f += 3;
        }
        fait = !ob_rate;
    }
    if (!fait && !in && ob_deb(p, l, "the ") && !ob_maj(p[4])) { r.n = 0; ob_rate = 0; ob_un(p, l, &r); fait = !ob_rate; }   // ® the hamlet Orbsheld ¯
    if (fait) { tp(t, r.b, r.n); if (in) { tz(t, " "); ob_date(in + 4, (size_t)(p + l - in) - 4, t); } }
    free(r.b); return fait;
}
static int k_entoure(const char *en) { return !strcmp(en, "surrounded by "); }     // ® X is surrounded by the Y ¯ -> ® Les Y entourent X ¯
static const char *OB_IMAGE[][2] = {{"a well-designed "," bien con‡ue"},{"a finely-designed "," finement con‡ue"},{"a superiorly designed "," sup‚rieurement con‡ue"},
    {"an exceptionally designed "," exceptionnellement con‡ue"},{"a masterfully designed "," magistralement con‡ue"},{"an ",""},{"a ",""},{NULL,NULL}};
static int ob_image(const char *p, size_t l, const char **qual, const char **s, size_t *sl, const char **m, size_t *ml) {
    for (int k = 0; OB_IMAGE[k][0]; k++) if (ob_deb(p, l, OB_IMAGE[k][0]) && ob_deb(p + strlen(OB_IMAGE[k][0]), l - strlen(OB_IMAGE[k][0]), "image of ")) {
        size_t z = strlen(OB_IMAGE[k][0]) + 9; *qual = OB_IMAGE[k][1]; *s = p + z; *sl = l - z; *m = NULL; *ml = 0;
        for (size_t i = *sl; i-- > 0; ) if (i + 4 < *sl && !memcmp(*s + i, " in ", 4)) { *m = *s + i + 4; *ml = *sl - i - 4; *sl = i; break; }
        return *sl > 0;
    }
    return 0;
}
// h muet : ® le humain ¯ -> ® l'humain ¯, ® du homme ¯ -> ® de l'homme ¯, ® de herboriste ¯ -> ® d'herboriste ¯
static void ob_muets(tampon_t *t) {
    static const char *mu[] = {"humain","homme","herbo","hippo","hydre","histo","huile",NULL}; tampon_t r = {0}; size_t i = 0;
    while (i < t->n) {
        int fait = 0;
        if (!i || t->b[i-1] == ' ') for (int k = 0; mu[k] && !fait; k++) { size_t z = strlen(mu[k]);
            if (i + 3 + z > t->n || memcmp(t->b + i + 3, mu[k], z)) continue;
            const char *a = !memcmp(t->b + i, "le ", 3) || !memcmp(t->b + i, "la ", 3) ? "l'" : !memcmp(t->b + i, "du ", 3) ? "de l'" : !memcmp(t->b + i, "de ", 3) ? "d'" : NULL;
            if (a) { tz(&r, a); i += 3; fait = 1; } }
        if (!fait) tp(&r, t->b + i++, 1);
    }
    free(t->b); *t = r;
}
static int objet_phrase(const char *s, size_t n, char **out, size_t *outn) {
    if (n < 10 || n > 600 || s[n-1] != '.' || !(ob_maj(s[0]) || (unsigned char)s[0] >= 0x80)) return 0;
    size_t l = n - 1; tampon_t t = {0}; const char *q, *m, *w; size_t ql, ml;
    if (ob_deb(s, l, "This is ") || ob_deb(s, l, "These are ")) {
        int pl = s[3] == 's' && s[4] == 'e'; size_t z = pl ? 10 : 8, a = ob_article(s + z, l - z);
        if (ob_maj(s[z + a]) || memmem(s, l, " that ", 6) || memmem(s, l, " which ", 7) || memmem(s, l, ", ", 2) || ob_fin(s, l, " log") || ob_fin(s, l, " logs")) return 0;
        tampon_t r = {0}; if (!ob_nom(s + z + a, l - z - a, &r)) { free(r.b); return 0; }
        int f = ob_fem(r.b, r.n);
        tz(&t, pl || ob_plur(r.b, r.n) ? "Ce sont des " : a ? (f ? "C'est une " : "C'est un ") : r.n && voyelle((unsigned char)r.b[0]) ? "C'est de l'" : f ? "C'est de la " : "C'est du ");
        tp(&t, r.b, r.n); free(r.b);
    } else if (ob_deb(s, l, "It is sized for ")) { tz(&t, "Cet objet est … la taille des "); ob_nom(s + 16, l - 16, &t); }
    else if (ob_deb(s, l, "By ") && ob_fin(s, l, ", I bind myself to this place")) { tz(&t, "Par "); tp(&t, s + 3, l - 32); tz(&t, ", je me lie … cet endroit"); }
    else if (ob_deb(s, l, "It is made from ")) { tampon_t r = {0}; if (!ob_nom(s + 16, l - 16, &r)) { free(r.b); return 0; } tz(&t, "Cet objet est fait en "); tp(&t, r.b, r.n); free(r.b); }
    else if (ob_deb(s, l, "The material is ")) { tz(&t, "Couleur : "); ob_nom(s + 16, l - 16, &t); }
    else if (ob_deb(s, l, "It is ") || ob_deb(s, l, "This object ")) {
        size_t i = s[0] == 'I' ? 6 : 12; if (ob_deb(s + i, l - i, "is ")) i += 3;
        if (ob_pare(s + i, l - i) < 0) return 0;
        tz(&t, "Cet objet est ");
        while (i < l) {
            int k = ob_pare(s + i, l - i); i += strlen(OB_PARE[k][0]); size_t j = i, suite = l;
            for (; j < l; j++) if (j + 5 < l && !memcmp(s + j, " and ", 5)) { size_t v = j + 5; if (ob_deb(s + v, l - v, "is ")) v += 3; if (ob_pare(s + v, l - v) >= 0) { suite = v; break; } }
            tz(&t, OB_PARE[k][1]); ob_liste(s + i, j - i, &t, 0);
            if (suite < l) tz(&t, " et "); i = suite;
        }
    } else if (ob_deb(s, l, "On the item is ") && ob_image(s + 15, l - 15, &w, &q, &ql, &m, &ml)) {
        tz(&t, "Une image"); tz(&t, w); tz(&t, " sur l'objet repr‚sente "); ob_sujet(q, ql, &t); if (m) { tz(&t, ", en "); ob_nom(m, ml, &t); }
    } else if (ob_deb(s, l, "The item is ") && ob_image(s + 12, l - 12, &w, &q, &ql, &m, &ml)) {
        tz(&t, "L'objet est une image"); tz(&t, w); tz(&t, " repr‚sentant "); ob_sujet(q, ql, &t); if (m) { tz(&t, ", en "); ob_nom(m, ml, &t); }
    } else if (ob_deb(s, l, "The written portion consists of ")) {            // ® a 35 page guide entitled T, authored by A ¯
        const char *g = memmem(s, l, " page ", 6), *e = memmem(s, l, " entitled ", 10), *a = memmem(s, l, ", authored by ", 14);
        size_t z = strlen("The written portion consists of "); z += ob_article(s + z, l - z);
        if (g && a && g >= s + z && a > g + 15 && !memcmp(g + 6, "untitled ", 9)) {
            tampon_t r = {0}; ob_nom(g + 15, (size_t)(a - g) - 15, &r); tz(&t, "La partie ‚crite est "); tz(&t, ob_fem(r.b, r.n) ? "une " : "un "); tp(&t, r.b, r.n); free(r.b);
            tz(&t, " sans titre de "); tp(&t, s + z, (size_t)(g - s) - z); tz(&t, g - s - z == 1 && s[z] == '1' ? " page, par " : " pages, par "); tp(&t, a + 14, (size_t)(s + l - a) - 14); goto fin; } if (!g || !e || !a || e < g + 7 || a < e + 11 || g < s + z) return 0;
        tampon_t r = {0}; ob_nom(g + 6, (size_t)(e - g) - 6, &r);
        tz(&t, "La partie ‚crite est "); tz(&t, ob_fem(r.b, r.n) ? "une " : "un "); tp(&t, r.b, r.n); free(r.b); tz(&t, " de "); tp(&t, s + z, (size_t)(g - s) - z);
        tz(&t, g - s - z == 1 && s[z] == '1' ? " page, ® " : " pages, ® "); tp(&t, e + 10, (size_t)(a - e) - 10); tz(&t, " ¯, par "); tp(&t, a + 14, (size_t)(s + l - a) - 14);
    } else if (ob_deb(s, l, "It concerns ") || ob_deb(s, l, "It covers ")) {
        size_t z = s[4] == 'o' && s[5] == 'n' ? 12 : 10; tz(&t, "Sujet : "); if (!ob_evenement(s + z, l - z, &t)) tp(&t, s + z, l - z);
    } else if (ob_deb(s, l, "The artwork relates to ")) { tz(&t, "ScŠne repr‚sent‚e : "); if (!ob_evenement(s + 23, l - 23, &t)) tp(&t, s + 23, l - 23); }
    else if (ob_deb(s, l, "The ") && (q = memmem(s, l, " chapter covers ", 16))) {
        static const char *rang[] = {"first","second","third","fourth","fifth","sixth","seventh","eighth","ninth","tenth","eleventh","twelfth",NULL};
        int k = 0; while (rang[k] && !(strlen(rang[k]) == (size_t)(q - s) - 4 && !memcmp(s + 4, rang[k], strlen(rang[k])))) k++;
        if (!rang[k]) return 0;
        char num[24]; snprintf(num, sizeof num, "Chapitre %d : ", k + 1); tz(&t, num); q += 16; ql = (size_t)(s + l - q); if (!ob_evenement(q, ql, &t)) tp(&t, q, ql);
    } else if (ob_deb(s, l, "The work has ") && ob_fin(s, l, " chapters")) {
        static const char *nb[][2] = {{"two","deux"},{"three","trois"},{"four","quatre"},{"five","cinq"},{"six","six"},{"seven","sept"},{"eight","huit"},{"nine","neuf"},{"ten","dix"},{"eleven","onze"},{"twelve","douze"},{NULL,NULL}};
        int k = 0; ql = l - 22; while (nb[k][0] && !(strlen(nb[k][0]) == ql && !memcmp(s + 13, nb[k][0], ql))) k++;
        tz(&t, "L'ouvrage compte "); if (nb[k][0]) tz(&t, nb[k][1]); else tp(&t, s + 13, ql); tz(&t, " chapitres");
    } else if (ob_deb(s, l, "The writing ")) {                                // deux jugements au plus : ® X and it Y ¯, ® X yet it Y ¯
        const char *p = s + 12; size_t pl = l - 12; const char *c = memmem(p, pl, " and it ", 8), *y = memmem(p, pl, " yet it ", 8); if (!c) c = y;
        const entry_t *e1 = ob_style(p, c ? (size_t)(c - p) : pl), *e2 = c ? ob_style(c + 8, (size_t)(p + pl - c) - 8) : NULL;
        if (!e1 || (c && !e2)) return 0;
        tz(&t, "Le style "); tp(&t, e1->val, e1->vlen); if (c) { tz(&t, c == y ? " mais " : " et "); tp(&t, e2->val, e2->vlen); }
    } else {                                                                  // ® The dwarves are laboring ¯
        for (size_t i = 1; i + 4 < l; i++) {
            size_t z = !memcmp(s + i, " is ", 4) ? 4 : i + 5 < l && !memcmp(s + i, " are ", 5) ? 5 : 0; if (!z) continue;
            const char *v = s + i + z; size_t vl = l - i - z;
            for (int k = 0; OB_VERBE[k].en; k++) { size_t el = strlen(OB_VERBE[k].en); int cible = OB_VERBE[k].en[el-1] == ' ';
                if (cible ? !ob_deb(v, vl, OB_VERBE[k].en) : vl != el || memcmp(v, OB_VERBE[k].en, el)) continue;
                if (!k_entoure(OB_VERBE[k].en)) ob_sujet(s, i, &t); else ob_sujet(v + el, vl - el, &t);
                if (t.n && t.b[0] >= 'a' && t.b[0] <= 'z') t.b[0] = (char)(t.b[0] - 32);
                tz(&t, " "); tz(&t, (k_entoure(OB_VERBE[k].en) ? ob_plur(v + el + 4, vl - el - 4) || ob_fin(v, vl, "s") || ob_fin(v, vl, "ves") || ob_fin(v, vl, "men") || memmem(v, vl, " and ", 5) != NULL : z == 5) ? OB_VERBE[k].des : OB_VERBE[k].un); if (k_entoure(OB_VERBE[k].en)) ob_sujet(s, i, &t); else if (cible) ob_sujet(v + el, vl - el, &t);
                goto fin; }
        }
        free(t.b); return 0;
    }
fin:
    tz(&t, "."); ob_muets(&t); t.n = elider(t.b, t.n); *out = t.b; *outn = t.n; return 1;
}
