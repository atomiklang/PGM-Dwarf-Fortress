/* Couche d'affichage commune Ö Linux et Ö Windows : textes balisÇs, paragraphes, lignes, infobulles, fiches, touches.
 * ä inclure apräs moteur.h. Le systäme fournit avant : cxxstr {ptr,len}, tmp_make/tmp_free, _Znwm/_ZdlPvm (mÇmoire du jeu),
 * GPS_DIMX_POS, BOITES_N, BOITE(k), FICHES_N, FICHE(k,i), VS_OPEN ; et apräs : lire_sur, changer_langue.
 * Les pointeurs g_*_orig appellent la fonction d'origine du jeu. */
static int lire_sur(const void *a, void *out, size_t n);      /* copie prudente : 0 si l'adresse est illisible */
static void changer_langue(int fr, const char *origine);
static int chaine_jeu(const void *p, cxxstr *v);              /* lit une std::string du jeu : ptr et len ; 0 si absente */
// ---------------------------------------------------------------- 2. mise en page des textes balis√©s (v3.7 : phrase par phrase + accords)
typedef void (*sink_fn)(void *, const cxxstr *);
static sink_fn g_sink_orig = NULL;
static unsigned long g_n_sink = 0;

static void sink_fr(void *self, const cxxstr *in) {
    const char *s = in->ptr; size_t n = in->len;
    if (!g_fr || !g_pidx || n < 2) { g_sink_orig(self, in); return; }
    size_t on = 0; char *out = traduire_texte(s, n, &on);
    if (!out) { note_miss("fenetre", s, n); g_sink_orig(self, in); return; }
    g_n_sink++;
    note_brut("fenetre", s, n, out, on);
    cxxstr t; tmp_make(&t, out, on); free(out);
    g_sink_orig(self, &t);
    tmp_free(&t);
}

// ---------------------------------------------------------------- 2b. paragraphes (infobulles, aides, annonces) : curses_text_boxst::add_paragraph
typedef void (*para_fn)(void *, const cxxstr *, int);
static para_fn g_para_orig = NULL;
static unsigned long g_n_para = 0;
static void para_fr(void *self, const cxxstr *in, int w) {
    if (!g_fr || !in || in->len < 2) { g_para_orig(self, in, w); return; }
    const char *s = in->ptr; size_t n = in->len;
    const entry_t *e = tab_get(s, n);
    if (e) { g_n_para++; cxxstr t; tmp_make(&t, e->val, e->vlen); g_para_orig(self, &t, w); tmp_free(&t); return; }
    size_t on = 0; char *out = traduire_texte(s, n, &on);
    if (!out) { char *mv; size_t ml; if (modele_lookup(s, n, &mv, &ml)) { out = mv; on = ml; } }
    if (out) { g_n_para++; note_brut("paragraphe", s, n, out, on); cxxstr t; tmp_make(&t, out, on); free(out); g_para_orig(self, &t, w); tmp_free(&t); return; }
    note_miss("paragraphe", s, n);
    g_para_orig(self, in, w);
}


static unsigned long g_n_addst = 0;
typedef void (*addst_fn)(void *, const cxxstr *, int, int);
typedef void (*addst_flag_fn)(void *, const cxxstr *, int, int, unsigned);
static addst_fn g_addst_orig = NULL, g_topaddst_orig = NULL;
static addst_flag_fn g_addstflag_orig = NULL, g_topaddstflag_orig = NULL;

static const entry_t *lookup_str(const cxxstr *s) {
    if (!g_fr || !s || s->len == 0) return NULL;
    return tab_get(s->ptr, s->len);
}
// ---------------------------------------------------------------- r√©glages (tradfr/reglages.txt, v3.7)
#define REGLAGES_PATH "./tradfr/reglages.txt"
static int g_fps_x = 0, g_fps_y = 0, g_fps_texte = 15, g_fps_fond = 0, g_fps_deplacer = 1;
static char g_decal[32][40]; static size_t g_decal_len[32]; static int g_ndecal = 0;
// v3.17 : touches de bascule FR/EN rÈglables (F12 = capture d'Ècran Steam chez certains joueurs)
typedef struct { int32_t sym; uint16_t mod; } touche_t;   // mod : 1 = Ctrl, 2 = Alt, 4 = Maj
static touche_t g_touches[2] = { { 0x40000045, 0 }, { 'f', 3 } };   // F12 ; Ctrl+Alt+F
static int lire_touche(const char *v, touche_t *t) {
    touche_t r = { 0, 0 }; char buf[64]; size_t n = strlen(v); if (!n || n >= sizeof buf) return 0;
    for (size_t i = 0; i <= n; i++) buf[i] = (char)((v[i] >= 'A' && v[i] <= 'Z') ? v[i] + 32 : v[i]);
    char *p = buf, *q;
    while ((q = strchr(p, '+'))) {
        *q = 0;
        if (!strcmp(p, "ctrl")) r.mod |= 1; else if (!strcmp(p, "alt")) r.mod |= 2; else if (!strcmp(p, "maj") || !strcmp(p, "shift")) r.mod |= 4; else return 0;
        p = q + 1;
    }
    if (!strcmp(p, "aucune")) { t->sym = 0; t->mod = 0; return 1; }
    if (p[0] == 'f' && p[1] >= '1' && p[1] <= '9') { int k = atoi(p + 1); if (k < 1 || k > 12) return 0; r.sym = 0x4000003A + (k - 1); }
    else if (p[0] && !p[1]) r.sym = (unsigned char)p[0];
    else return 0;
    *t = r; return 1;
}
static void load_reglages(void) {
    FILE *f = fopen(REGLAGES_PATH, "rb"); if (!f) return;
    char line[512];
    while (fgets(line, sizeof line, f)) {
        size_t n = strlen(line); while (n && (line[n-1] == '\n' || line[n-1] == '\r')) line[--n] = 0;
        if (!n || line[0] == '#') continue;
        char *eq = strchr(line, '='); if (!eq) continue; *eq = 0; char *v = eq + 1;
        if (!strcmp(line, "fps_deplacer")) g_fps_deplacer = atoi(v);
        else if (!strcmp(line, "fps_x")) g_fps_x = atoi(v);
        else if (!strcmp(line, "fps_y")) g_fps_y = atoi(v);
        else if (!strcmp(line, "fps_couleur_texte")) g_fps_texte = atoi(v);
        else if (!strcmp(line, "fps_couleur_fond")) g_fps_fond = atoi(v);
        else if (!strcmp(line, "touche_langue")) lire_touche(v, &g_touches[0]);
        else if (!strcmp(line, "touche_langue2")) lire_touche(v, &g_touches[1]);
        else if (!strcmp(line, "decaler_gauche")) {          // mots s√©par√©s par ¬´ ; ¬ª
            char *p = v;
            while (*p && g_ndecal < 32) {
                char *q = strchr(p, ';'); size_t l = q ? (size_t)(q - p) : strlen(p);
                if (l && l < 40) { memcpy(g_decal[g_ndecal], p, l); g_decal[g_ndecal][l] = 0; g_decal_len[g_ndecal] = l; g_ndecal++; }
                if (!q) break;
                p = q + 1;
            }
        }
    }
    fclose(f);
    if (g_log) fprintf(g_log, "r√©glages : FPS %s (x=%d, y=%d), %d onglet(s) d√©cal√©(s)\n", g_fps_deplacer ? "d√©plac√©" : "normal", g_fps_x, g_fps_y, g_ndecal);
}
// graphicst (53.17 Linux) : screenx +0x84, screeny +0x88, couleur texte +0x8c, fond +0x8d, clair +0x8e
#define GPS_X(g)  (*(int32_t *)((char *)(g) + 0x84))
#define GPS_Y(g)  (*(int32_t *)((char *)(g) + 0x88))
#define GPS_F(g)  (*(int8_t  *)((char *)(g) + 0x8c))
#define GPS_B(g)  (*(int8_t  *)((char *)(g) + 0x8d))
#define GPS_BR(g) (*(int8_t  *)((char *)(g) + 0x8e))
static int est_fps(const cxxstr *s) { return s && s->len >= 5 && memcmp(s->ptr, "FPS: ", 5) == 0; }
// v3.17 : sur l'Ècran titre (ligne ´ Copyright (C) 2002 ª dessinÈe ‡ l'image prÈcÈdente), FPS en haut ‡ droite.
#define GPS_DIMX(g) (*(int32_t *)((char *)(g) + GPS_DIMX_POS))
static volatile unsigned g_image = 0, g_titre_image = 0; static volatile int g_titre_vu = 0;
static int est_titre(const cxxstr *s) { return s && s->len >= 18 && memcmp(s->ptr, "Copyright (C) 2002", 18) == 0; }
static void placer_fps(void *g, size_t len) {
    if (!g_fps_deplacer) return;
    if (g_titre_vu && g_image - g_titre_image <= 3) {
        int x = GPS_DIMX(g) - (int)len; if (x < 0) x = 0;
        GPS_X(g) = x; GPS_Y(g) = 0;
    } else { GPS_X(g) = g_fps_x; GPS_Y(g) = g_fps_y; }
    GPS_F(g) = (int8_t)(g_fps_texte & 7); GPS_BR(g) = (int8_t)(g_fps_texte >= 8); GPS_B(g) = (int8_t)(g_fps_fond & 7);
}
static void decaler(void *g, const char *t, size_t n) {
    for (int k = 0; k < g_ndecal; k++) if (g_decal_len[k] == n && memcmp(g_decal[k], t, n) == 0) { if (GPS_X(g) > 0) GPS_X(g)--; return; }
}
// v3.18 : noms coupÇs par le jeu (´ armadillo leather tambourine h... ª) et colonnes trop Çtroites.
// Un texte qui finit par ´ ... ª donne la largeur de sa colonne (mÇmorisÇe par position x, 60 images) ;
// une traduction plus longue dessinÇe au màme x est coupÇe Ö cette largeur.
static struct { unsigned image; unsigned short larg; } g_col[512];
static int finit_points(const char *p, size_t n) { return n > 6 && p[n-1]=='.' && p[n-2]=='.' && p[n-3]=='.' && p[n-4]!='.'; }
static size_t largeur_colonne(int x, const cxxstr *s) {
    if (x < 0 || x >= 512) return 0;
    if (s->len >= 20 && finit_points(s->ptr, s->len)) { g_col[x].image = g_image; g_col[x].larg = (unsigned short)s->len; return s->len; }
    if (g_col[x].larg && g_image - g_col[x].image <= 60 && s->len <= g_col[x].larg) return g_col[x].larg;
    return 0;
}
/* Forme courte \xab objet (mati\x8are) \xbb : \xab poche de cornemuse en cuir de mammouth \xbb -> \xab poche de cornemuse (mammouth) \xbb */
static size_t compacter(const char *v, size_t vl, char *out, size_t cap) {
    static const char *seps[] = { " en cuir de ", " en cuir d'", " en bois de ", " en bois d'", " en ", NULL };
    for (int k = 0; seps[k]; k++) {
        size_t sl = strlen(seps[k]);
        for (size_t i = vl; i-- > 0; ) if (i + sl <= vl && memcmp(v + i, seps[k], sl) == 0) {
            size_t rl = vl - i - sl; if (!i || !rl || i + rl + 3 >= cap) return 0;
            memcpy(out, v, i); out[i] = ' '; out[i+1] = '('; memcpy(out + i + 2, v + i + sl, rl); out[i + 2 + rl] = ')';
            return i + 3 + rl;
        }
    }
    return 0;
}
static void poser_rogne(cxxstr *t, const char *v, size_t vl, size_t larg) {
    if (!larg || vl <= larg || larg < 8) { tmp_make(t, v, vl); return; }
    char c[512]; size_t cl = compacter(v, vl, c, sizeof c);
    if (cl && cl <= larg) { tmp_make(t, c, cl); return; }
    if (cl) { v = c; vl = cl; }
    char buf[512]; size_t k = larg - 3; if (k > sizeof buf - 4) k = sizeof buf - 4;
    while (k > 0 && v[k-1] == ' ') k--;
    memcpy(buf, v, k); memcpy(buf + k, "...", 3); tmp_make(t, buf, k + 3);
}
/* Compl\x82tion d'un nom d'objet coup\x82 : cl\x82s du dictionnaire tri\x82es (minuscules, sans chiffres, <= 40 car.) */
static const entry_t **g_tri = NULL; static size_t g_ntri = 0;
static int cmp_cle(const void *a, const void *b) {
    const entry_t *x = *(const entry_t *const *)a, *y = *(const entry_t *const *)b;
    size_t n = x->klen < y->klen ? x->klen : y->klen; int r = memcmp(x->key, y->key, n);
    return r ? r : (x->klen < y->klen ? -1 : x->klen > y->klen);
}
static void construire_tri(void) {             /* vocabulaire = objets des mod\x8ales \xab {m} objet \xbb pr\x82sents au dictionnaire */
    if (g_tri || !g_tab) return;
    g_tri = calloc((size_t)g_nmod + 1, sizeof *g_tri);
    for (int i = 0; i < g_nmod; i++) { const modele_t *m = &g_mod[i];
        if (m->nin != 2 || m->in[0].cap < 0 || m->in[1].cap >= 0 || m->in[1].len < 4 || m->in[1].lit[0] != ' ') continue;
        const char *k = m->in[1].lit + 1; size_t kl = m->in[1].len - 1; int ok = kl <= 40;
        for (size_t j = 0; ok && j < kl; j++) { char ch = k[j]; if (!((ch >= 'a' && ch <= 'z') || ch == ' ' || ch == '-')) ok = 0; }
        const entry_t *e = ok ? tab_get(k, kl) : NULL;
        if (e) g_tri[g_ntri++] = e; }
    qsort(g_tri, g_ntri, sizeof *g_tri, cmp_cle);
}
static const entry_t *completer(const char *p, size_t n) {   // plus courte cl\x82 qui commence par p
    size_t lo = 0, hi = g_ntri;
    while (lo < hi) { size_t mid = (lo + hi) / 2; const entry_t *e = g_tri[mid];
        size_t m = e->klen < n ? e->klen : n; int r = memcmp(e->key, p, m);
        if (r < 0 || (r == 0 && e->klen < n)) lo = mid + 1; else hi = mid; }
    const entry_t *best = NULL;
    for (size_t i = lo; i < g_ntri && i < lo + 64; i++) { const entry_t *e = g_tri[i];
        if (e->klen < n || memcmp(e->key, p, n)) break;
        if (!best || e->klen < best->klen) best = e; }
    return best;
}
static int matiere_courte(const char *m, size_t ml, char *out, size_t cap, size_t *ol) {
    static const char *suf[] = { " leather", " wood", " silk", " bone", " shell", NULL };
    const entry_t *e = NULL;
    for (int k = 0; suf[k] && !e; k++) { size_t sl = strlen(suf[k]);
        if (ml > sl && !memcmp(m + ml - sl, suf[k], sl)) e = tab_get(m, ml - sl); }
    if (!e) e = tab_get(m, ml);
    if (!e || e->vlen >= cap) return 0;
    memcpy(out, e->val, e->vlen); *ol = e->vlen; return 1;
}
static int completer_objet(const char *p, size_t n, size_t larg, cxxstr *t) {
    construire_tri(); if (!g_ntri) return 0;
    for (size_t k = 1; k < n; k++) {                       // mati\x8are = d\x82but, objet = suite (compl\x82t\x82e)
        if (p[k] != ' ') continue;
        const char *r = p + k + 1; size_t rl = n - k - 1; if (rl < 3) break;
        char mat[160]; size_t ml;
        if (!matiere_courte(p, k, mat, sizeof mat, &ml)) continue;
        const entry_t *o = completer(r, rl); if (!o) continue;
        char b[512]; if (o->vlen + ml + 4 > sizeof b) return 0;
        memcpy(b, o->val, o->vlen); b[o->vlen] = ' '; b[o->vlen+1] = '('; memcpy(b + o->vlen + 2, mat, ml); b[o->vlen + 2 + ml] = ')';
        size_t bl = o->vlen + 3 + ml;
        if (bl > larg) { memcpy(b + (larg >= 3 ? larg - 3 : 0), "...", 3); bl = larg; }
        tmp_make(t, b, bl); return 1;
    }
    return 0;
}
static int traduire_coupe(const cxxstr *s, cxxstr *t) {
    if (!finit_points(s->ptr, s->len) || s->len > 200) return 0;
    char p[208]; size_t n = s->len - 3; memcpy(p, s->ptr, n);
    while (n > 0 && p[n-1] == ' ') n--;
    if (completer_objet(p, n, s->len, t)) return 1;
    for (int essai = 0; essai < 4; essai++) {
        if (essai) while (n > 0 && p[n-1] != ' ') n--;
        while (n > 0 && p[n-1] == ' ') n--;
        if (n < 3) return 0;
        const entry_t *e = tab_get(p, n);
        if (e) { char b[512]; size_t l = e->vlen < 500 ? e->vlen : 500; memcpy(b, e->val, l); memcpy(b + l, "...", 3); poser_rogne(t, b, l + 3, s->len); return 1; }
        char *mv; size_t ml;
        if (modele_lookup(p, n, &mv, &ml)) { char b[512]; size_t l = ml < 500 ? ml : 500; memcpy(b, mv, l); memcpy(b + l, "...", 3); free(mv); poser_rogne(t, b, l + 3, s->len); return 1; }
    }
    return 0;
}
// PrÇpare le texte √† dessiner : *t re√ßoit une copie traduite (√† lib√©rer avec tmp_free) ; renvoie 1 si traduit
static size_t etiq_fleche(const char *t, size_t l, char *out, size_t cap);
// v3.19 : Çtiquettes du mod Item Tagger (´ Plum tree [edi] [cook] Sapling ª) : retirÇes pour traduire, remises traduites Ö la fin.
static const char *ETIQ[][2] = {{"brewable","brassable"},{"cookable","Ö cuire"},{"edible","comestible"},{"millable","Ö moudre"},{"magma-safe","magma"},{"brew","bras"},{"edi","mang"},{"color","teint"},{"cook","cuis"},{"msafe","magma"},{"flux","pour l'acier"},{"fuel","comb"},{"eco","Ç" "co"},{NULL,NULL}};
static int sans_etiquettes(const char *s, size_t n, char *o, size_t *on, char *suf, size_t *sn) {
    size_t k = 0, f = 0; int nb = 0;
    if (n > 500) return 0;
    for (size_t i = 0; i < n; ) {
        if (s[i] == '[' && i + 2 < n && (unsigned char)s[i+1] == 0x1A) {   /* PGM : [->mÇtal] */
            const char *fin = memchr(s + i, ']', n - i);
            if (fin) { size_t l = (size_t)(fin - (s + i)) + 1; char fb[96]; size_t fl = etiq_fleche(s + i, l, fb, sizeof fb);
                if (fl && f + fl + 2 < 128) { suf[f++] = ' '; memcpy(suf + f, fb, fl); f += fl; if (k && o[k-1] == ' ') k--; i += l; nb++; continue; } }
        }
        if (s[i] == '[') {
            int hit = -1;
            for (int z = 0; ETIQ[z][0]; z++) { size_t l = strlen(ETIQ[z][0]); if (i + l + 2 <= n && !memcmp(s + i + 1, ETIQ[z][0], l) && s[i+1+l] == ']') { hit = z; break; } }
            if (hit >= 0) {
                size_t l = strlen(ETIQ[hit][0]) + 2;
                suf[f++] = ' '; suf[f++] = '['; memcpy(suf + f, ETIQ[hit][1], strlen(ETIQ[hit][1])); f += strlen(ETIQ[hit][1]); suf[f++] = ']';
                if (k && o[k-1] == ' ') k--;                         /* espace avant l'Çtiquette */
                i += l; nb++; continue;
            }
        }
        o[k++] = s[i++];
    }
    if (!nb) return 0;
    while (k && o[k-1] == ' ') k--;
    size_t z = 0; for (size_t i = 0; i < k; i++) { if (o[i] == ' ' && z && o[z-1] == ' ') continue; if (o[i] == ',' && z && o[z-1] == ' ') z--; o[z++] = o[i]; }
    *on = z; *sn = f; return nb;
}
static int preparer(void *g, const cxxstr *s, cxxstr *t) {
    if (!s || !s->len) return 0;
    if (est_titre(s)) { g_titre_image = g_image; g_titre_vu = 1; }
    if (est_fps(s)) { placer_fps(g, s->len); return 0; }
    if (!g_fr) return 0;
    int foreground=GPS_F(g)&7;
    if ((foreground==3 || foreground==5 || foreground==6) && protected_name_word(s->ptr,s->len)) return 0;
    int x0 = GPS_X(g);
    size_t larg = largeur_colonne(x0, s);
    const entry_t *e = lookup_str(s);
    if (e) { g_n_addst++; poser_rogne(t, e->val, e->vlen, larg); decaler(g, e->val, e->vlen); return 1; }
    char *mv; size_t ml;
    if (modele_lookup(s->ptr, s->len, &mv, &ml)) { poser_rogne(t, mv, ml, larg); decaler(g, mv, ml); free(mv); return 1; }
    if (traduire_coupe(s, t)) return 1;
    {
        char o[512], suf[128]; size_t on = 0, sn = 0;
        if (sans_etiquettes(s->ptr, s->len, o, &on, suf, &sn) && on) {
            const entry_t *e2 = tab_get(o, on); char *v = NULL; size_t vl = 0;
            if (!e2 && o[0] >= 'A' && o[0] <= 'Z') { o[0] += 32; e2 = tab_get(o, on); if (!e2) o[0] -= 32; }
            if (e2) { v = malloc(e2->vlen + sn + 1); memcpy(v, e2->val, e2->vlen); vl = e2->vlen; if (v[0] >= 'a' && v[0] <= 'z' && s->ptr[0] >= 'A' && s->ptr[0] <= 'Z') v[0] -= 32; }
            else if (modele_lookup(o, on, &mv, &ml)) { v = realloc(mv, ml + sn + 1); vl = ml; }
            if (v) { memcpy(v + vl, suf, sn); vl += sn; poser_rogne(t, v, vl, larg); decaler(g, v, vl); free(v); g_n_addst++; return 1; }
        }
    }
    note_miss("ecran", s->ptr, s->len);
    decaler(g, s->ptr, s->len);
    return 0;
}
static void centrer_libelle(void *g,const cxxstr *source,const cxxstr *translated,int justification) {
    /* Native better_button centers the English string before calling addst. */
    if(justification==1) {
        GPS_X(g)+=(int)(source->len/2)-(int)(translated->len/2);
        return;
    }
    static const char *labels[]={"Dwarves","Items","Animals","Fortress Name","Fortress name","Group name","Group Name","Group symbol","Save profile","Save Profile","Embark!","Random","Randomize","Clear","Create world","Clear output","Clear search results","Accept","Save and return to title menu","Save and continue playing","Retire the fortress (for the time being)","Abandon the fortress to ruin","Quit without saving",NULL};
    for(int k=0;labels[k];k++) if(strlen(labels[k])==source->len && !memcmp(labels[k],source->ptr,source->len)) {
        GPS_X(g)+=(int)(source->len/2)-(int)(translated->len/2);
        return;
    }
}
/* Fixed-width tab captions can contain padding. Translate the semantic caption,
 * retaining the slot length and therefore native tab hitboxes. */
static int preparer_onglet(void *g,const cxxstr *source,cxxstr *translated,unsigned flags) {
    if(!g_fr || !source || !source->ptr || GPS_Y(g)>7 || GPS_Y(g)<0 || !(flags&0x18)) return 0;
    size_t a=0,z=source->len;
    while(a<z && source->ptr[a]==' ')a++;
    while(z>a && source->ptr[z-1]==' ')z--;
    static const char *captions[]={"Dwarves","Items","Animals","Crucial","Labor","Combat","Other",NULL};
    for(int i=0;captions[i];i++) if(z-a==strlen(captions[i]) && !memcmp(source->ptr+a,captions[i],z-a)) {
        const entry_t *e=tab_get(source->ptr+a,z-a);
        if(!e)return 0;
        size_t n=source->len>e->vlen?source->len:e->vlen;
        size_t left=(n-e->vlen)/2;
        char *out=malloc(n+1);memset(out,' ',n);memcpy(out+left,e->val,e->vlen);out[n]=0;
        tmp_make(translated,out,n);free(out);
        return 1;
    }
    return 0;
}
/* Keep consecutive metal labels apart when the caller positions them using the
 * English widths (Tin -> √©tain, Lead -> plomb). Only resolve actual overlaps. */
static int metal_caption(const cxxstr *s) {
    static const char *names[]={"Iron","Gold","Silver","Copper","Nickel","Zinc","Platinum","Tin","Lead","Impure mithril",NULL};
    for(int i=0;names[i];i++)if(s->len==strlen(names[i])&&!memcmp(s->ptr,names[i],s->len))return 1;
    return 0;
}
static struct {void *g;int y,source_x,source_end,render_end,valid;} metal_row;
static void ranger_minerais(void *g,const cxxstr *source,const cxxstr *translated,int original_x,int original_y) {
    if(!g_fr || !metal_caption(source)){metal_row.valid=0;return;}
    int gap=original_x-metal_row.source_end;
    if(metal_row.valid && metal_row.g==g && original_y==metal_row.y && original_x>metal_row.source_x && gap>=0 && gap<=3
            && GPS_X(g)<metal_row.render_end+1)GPS_X(g)=metal_row.render_end+1;
    metal_row.g=g;metal_row.y=original_y;metal_row.source_x=original_x;metal_row.source_end=original_x+(int)source->len;
    metal_row.render_end=GPS_X(g)+(int)translated->len;metal_row.valid=1;
}

/* Reflow the whole [binding: Rename world] group, never just its caption.
 * Bindings and colors are replayed exactly as the game drew them. */
typedef struct {void *g;int x,y,j,sp,kind;unsigned flags;size_t n;char text[33];unsigned char style[10];} prefix_part;
static prefix_part rename_prefix[5];
static int rename_parts=0;
static void original_draw(int kind,void *g,const cxxstr *text,int j,int sp,unsigned flags) {
    if(kind==0)g_addst_orig(g,text,j,sp);
    else if(kind==1)g_topaddst_orig(g,text,j,sp);
    else if(kind==2)g_addstflag_orig(g,text,j,sp,flags);
    else g_topaddstflag_orig(g,text,j,sp,flags);
}
static void noter_prefixe(void *g,const cxxstr *text,int j,int sp,unsigned flags,int kind) {
    int x=GPS_X(g),y=GPS_Y(g);
    if(!g_fr || !text || !text->ptr || y<0 || y>4 || !text->len || text->len>32){rename_parts=0;return;}
    if(text->len==12 && !memcmp(text->ptr,"Rename world",12))return;
    if(text->len==1 && text->ptr[0]=='[')rename_parts=0;
    else if(!rename_parts || rename_parts>=5 || rename_prefix[rename_parts-1].g!=g
            || rename_prefix[rename_parts-1].y!=y
            || rename_prefix[rename_parts-1].x+(int)rename_prefix[rename_parts-1].n!=x){rename_parts=0;return;}
    prefix_part *part=&rename_prefix[rename_parts++];
    part->g=g;part->x=x;part->y=y;part->j=j;part->sp=sp;part->flags=flags;part->kind=kind;part->n=text->len;
    memcpy(part->text,text->ptr,text->len);part->text[text->len]=0;
    memcpy(part->style,(char *)g+0x8c,10);
}
static int recadrer_renommer(void *g,const cxxstr *source,cxxstr *translated,int j,int sp,unsigned flags,int kind) {
    (void)sp;
    if(!g_fr || source->len!=12 || memcmp(source->ptr,"Rename world",12) || translated->len<=12)return 0;
    int x=GPS_X(g),y=GPS_Y(g),extra=(int)translated->len-12;
    if(y>4 || j!=0 || x<20)return 0;
    char prefix[161];size_t n=0;
    for(int i=0;i<rename_parts;i++){memcpy(prefix+n,rename_prefix[i].text,rename_prefix[i].n);n+=rename_prefix[i].n;}
    int valid=rename_parts>=2 && n>=3 && prefix[0]=='[' && prefix[n-2]==':' && prefix[n-1]==' '
        && rename_prefix[0].g==g && rename_prefix[0].y==y && rename_prefix[0].x>=extra
        && rename_prefix[rename_parts-1].x+(int)rename_prefix[rename_parts-1].n==x;
    if(!valid){
        /* Safe fallback if another UI/version builds a different shortcut group. */
        const char short_name[]="Renommer";tmp_free(translated);tmp_make(translated,short_name,sizeof(short_name)-1);
        rename_parts=0;return 0;
    }
    unsigned char style[10];memcpy(style,(char *)g+0x8c,10);
    int first=rename_prefix[0].x-extra;
    size_t width=(size_t)(x+12-first);
    if(width>160){rename_parts=0;return 0;}
    char spaces[161];memset(spaces,' ',width);spaces[width]=0;cxxstr blank;tmp_make(&blank,spaces,width);
    GPS_X(g)=first;GPS_Y(g)=y;GPS_F(g)=7;GPS_B(g)=0;GPS_BR(g)=1;*((unsigned char *)g+0x8f)=1;
    original_draw(kind,g,&blank,j,0,flags);tmp_free(&blank);
    for(int i=0;i<rename_parts;i++){
        prefix_part *part=&rename_prefix[i];cxxstr text;tmp_make(&text,part->text,part->n);
        GPS_X(g)=part->x-extra;GPS_Y(g)=part->y;memcpy((char *)g+0x8c,part->style,10);
        original_draw(part->kind,g,&text,part->j,part->sp,part->flags);tmp_free(&text);
    }
    memcpy((char *)g+0x8c,style,10);GPS_X(g)=x-extra;GPS_Y(g)=y;rename_parts=0;
    return 1;
}

static void draw_fr(int kind,void *g,const cxxstr *source,int j,int sp,unsigned flags) {
    noter_prefixe(g,source,j,sp,flags,kind);
    cxxstr text;int x=GPS_X(g),y=GPS_Y(g);
    int caption=kind>=2 && preparer_onglet(g,source,&text,flags);
    int translated=caption || preparer(g,source,&text);
    if(translated){
        if(j==0)ranger_minerais(g,source,&text,x,y);else metal_row.valid=0;
        if(!caption && !recadrer_renommer(g,source,&text,j,sp,flags,kind))centrer_libelle(g,source,&text,j);
        original_draw(kind,g,&text,j,sp,flags);tmp_free(&text);
    } else {metal_row.valid=0;original_draw(kind,g,source,j,sp,flags);}
}
static void addst_fr(void *g,const cxxstr *s,int j,int sp){draw_fr(0,g,s,j,sp,0);}
static void topaddst_fr(void *g,const cxxstr *s,int j,int sp){draw_fr(1,g,s,j,sp,0);}
static void addstflag_fr(void *g,const cxxstr *s,int j,int sp,unsigned fl){draw_fr(2,g,s,j,sp,fl);}
static void topaddstflag_fr(void *g,const cxxstr *s,int j,int sp,unsigned fl){draw_fr(3,g,s,j,sp,fl);}

// ---------------------------------------------------------------- v3.8 : separate_string (d√©coupe des infobulles en lignes, libg_src_lib)
// Le texte arrive entier avant d'√™tre coup√© : on le traduit en bloc, la d√©coupe se fait ensuite en fran√ßais.
typedef void (*sep_fn)(const cxxstr *, void *, int);
static sep_fn g_sep_orig = NULL;
static unsigned long g_n_sep = 0;
static void sep_fr(const cxxstr *in, void *vec, int w) {
    if (!g_fr || !in || in->len < 2) { g_sep_orig(in, vec, w); return; }
    size_t on = 0; char *o = texte_cache(in->ptr, in->len, &on, traduire_complet);
    if (!o) { note_miss("infobulle", in->ptr, in->len); g_sep_orig(in, vec, w); return; }
    g_n_sep++;
    cxxstr t; tmp_make(&t, o, on); free(o);
    g_sep_orig(&t, vec, w);
    tmp_free(&t);
}

// ---------------------------------------------------------------- v3.8 : addcoloredst (texte + une couleur par lettre : pens√©es, etc.)
// Couleur d'une lettre : texte = c & 7, fond = (c >> 3) & 7, clair = (c >> 6) & 1.
// On passe par des balises [C:t:f:c] pour garder les couleurs autour des mots traduits.
typedef void (*colst_fn)(void *, const char *, const char *);
static colst_fn g_colst_orig = NULL;
static unsigned long g_n_colst = 0;
static char *traduire_balise(const char *s, size_t n, size_t *outn) { return traduire_texte(s, n, outn); }
static void colst_fr(void *g, const char *str, const char *col) {
    size_t n = str ? strlen(str) : 0;
    if (!g_fr || n < 2 || n > 1000 || memchr(str, '[', n)) { g_colst_orig(g, str, col); return; }
    for (size_t z = 0; z < n; z++) if ((unsigned char)str[z] >= 0x80) { g_colst_orig(g, str, col); return; }   /* v3.19 : ligne deja francaise (fiches) */
    if (col && (((unsigned char)col[0]&7)==3 || ((unsigned char)col[0]&7)==5 || ((unsigned char)col[0]&7)==6) && protected_name_word(str,n)) { g_colst_orig(g,str,col); return; }
    char *m = NULL; size_t mn = 0, mc = 0; char tag[24];
    unsigned char prev = 0;
    for (size_t i = 0; i < n; i++) {
        unsigned char c = (unsigned char)col[i];
        if (i > 0 && str[i] == ' ') c = prev;             // v3.9 : la couleur change sur le mot, pas sur l'espace
        if (i == 0 || c != prev) {
            int l = snprintf(tag, sizeof tag, "[C:%d:%d:%d]", c & 7, (c >> 3) & 7, (c >> 6) & 1);
            buf_add(&m, &mn, &mc, tag, (size_t)l);
        }
        buf_add(&m, &mn, &mc, str + i, 1);
        prev = c;
    }
    size_t on = 0; char *o = texte_cache(m, mn, &on, traduire_balise);
    if (!o) { free(m); note_miss("couleur", str, n); g_colst_orig(g, str, col); return; }
    note_brut("couleur", m, mn, o, on);
    free(m);
    char *ns = malloc(on + 1), *nc = malloc(on + 1); size_t k = 0; unsigned char cur = (unsigned char)col[0];
    for (size_t i = 0; i < on; ) {
        size_t bl = balise_len(o + i, on - i);
        if (bl && o[i + 1] == 'C' && o[i + 2] == ':') {
            int f = 7, b = 0, br = 0; sscanf(o + i, "[C:%d:%d:%d]", &f, &b, &br);
            cur = (unsigned char)((f & 7) | ((b & 7) << 3) | ((br & 1) << 6)); i += bl; continue;
        }
        ns[k] = o[i]; nc[k] = (char)cur; k++; i++;
    }
    ns[k] = 0; nc[k] = 0; free(o);
    g_n_colst++;
    g_colst_orig(g, ns, nc);
    free(ns); free(nc);
}

// ---------------------------------------------------------------- v3.9 : infobulles des boutons
// Le jeu remplit ces bo√Ætes (curses_text_boxst = vector<string> de lignes d√©j√† coup√©es) AVANT le chargement
// du hook. Bo√Æte = vector<pstringst*> (pointeurs vers std::string). √Ä la 1re image, on les relit, on traduit chaque bo√Æte d'un seul paragraphe et on la recoupe en fran√ßais.
typedef struct { cxxstr **b, **e, **c; } vecstr;
static int g_boites_faites = 0; static unsigned long g_n_boites = 0;
typedef struct {vecstr *slot;vecstr english,french;} localized_box;
static localized_box g_boxes[BOITES_N];
static size_t g_box_count=0;
static int g_box_language=-1;
static int memoriser_boite(vecstr *slot,vecstr french) {
    if(g_box_count>=sizeof g_boxes/sizeof g_boxes[0])return 0;
    localized_box *box=&g_boxes[g_box_count++];
    box->slot=slot;box->english=*slot;box->french=french;
    *slot=g_fr?box->french:box->english;
    return 1;
}
static void appliquer_langue_boites(void) {
    if(g_box_language==g_fr)return;
    for(size_t i=0;i<g_box_count;i++)*g_boxes[i].slot=g_fr?g_boxes[i].french:g_boxes[i].english;
    g_box_language=g_fr;
}

/* Garde : la 1re boÓte doit commencer par le texte attendu, sinon adresses fausses -> on ne touche ‡ rien. */
static int boites_valides(uintptr_t adr) {
    vecstr v; cxxstr *l0; cxxstr l; char t[20];
    if (!lire_sur((void *)adr, &v, sizeof v) || !v.b || v.e <= v.b) return 0;
    if (!lire_sur(v.b, &l0, sizeof l0) || !l0 || !lire_sur(l0, &l, sizeof l)) return 0;
    if (l.len < 19 || !lire_sur(l.ptr, t, 19)) return 0;
    return memcmp(t, "Set digging orders.", 19) == 0;
}
static void retraduire_boites(void) {
    if (!g_supported_build || !g_para_orig) return;
    if (!boites_valides(BOITE(0))) { if (g_log) fprintf(g_log, "infobulles : adresses non reconnues, ignorÈes\n"); return; }
    FILE *audit=NULL;
    const char *audit_flag=getenv("PGM_AUDIT_TOOLTIPS");
    if(audit_flag && !strcmp(audit_flag,"1"))audit=open_log("./tradfr/infobulles-source.txt");
    for (size_t k = 0; k < BOITES_N; k++) {
        vecstr *v = (vecstr *)BOITE(k);
        if (!v->b || v->e < v->b || v->c < v->e) continue;
        size_t nl = (size_t)(v->e - v->b);
        if (!nl || nl > 20) continue;
        char *txt = NULL; size_t tn = 0, tc = 0; size_t maxl = 0; int ok = 1;
        for (size_t i = 0; i < nl && ok; i++) {
            cxxstr *l = v->b[i];
            if (!l || !l->ptr || l->len == 0 || l->len > 200) { ok = 0; break; }
            if (tn) buf_add(&txt, &tn, &tc, " ", 1);
            size_t ll = l->len; while (ll && l->ptr[ll - 1] == ' ') ll--;
            buf_add(&txt, &tn, &tc, l->ptr, ll);
            if (l->len > maxl) maxl = l->len;
        }
        if (!ok || !tn) { free(txt); continue; }
        if(audit)fprintf(audit,"%llx\t%.*s\n",(unsigned long long)BOITE(k),(int)tn,txt);
        size_t on = 0; char *o = traduire_complet(txt, tn, &on);
        free(txt);
        if (!o) continue;
        int w = (int)maxl;  /* Preserve the original tooltip line budget. */
        /* Build an independent C++ vector. Keep original lines untouched so F12
         * can restore English; never overwrite the original pointer array. */
        vecstr french={0};
        cxxstr t; tmp_make(&t, o, on); free(o);
        g_para_orig((void *)&french, &t, w);
        tmp_free(&t);
        if(memoriser_boite(v,french))g_n_boites++;
    }
    if(audit)fclose(audit);
    if (g_log) fprintf(g_log, "infobulles des boutons retraduites : %lu\n", g_n_boites);
}

// ---------------------------------------------------------------- v3.19 : fiches (pens√©es, personnalit√©, sant√©/description, talents)
// Le jeu garde chaque texte entier (vector<string*> raw) puis le coupe en lignes (color_text_boxst).
// On traduit le texte entier et on refait la coupe en fran√ßais dans la bo√Æte. Adresses : build pris en charge seulement.
typedef struct { char text[769], color[769]; } ctline;                 // color_text_linest : deux tableaux fixes (1538 octets, sonde DFHack)
typedef struct { ctline **b, **e, **c; int width; } ctbox;             // color_text_boxst (32 octets)
typedef struct { void **b, **e, **c; } vecp;
typedef struct { ctbox *box; ctline **arr; size_t n; uint64_t h; } fiche_memo;
static fiche_memo g_fm[64]; static size_t g_nfm = 0; static unsigned long g_n_fiches = 0;
static void ligne_liberer(ctline *l) {
    if (!l) return;
    _ZdlPvm(l, sizeof(ctline));
}
static void ligne_ajouter(ctline ***arr, size_t *n, size_t *cap, const char *t, const char *c, size_t len) {
    if (*n == *cap) { size_t nc = *cap ? *cap * 2 : 16; ctline **na = _Znwm(nc * sizeof *na); if (*n) memcpy(na, *arr, *n * sizeof *na); if (*arr) _ZdlPvm(*arr, *cap * sizeof *na); *arr = na; *cap = nc; }
    ctline *l = _Znwm(sizeof(ctline)); memset(l, 0, sizeof *l); if (len > 768) len = 768; memcpy(l->text, t, len); memcpy(l->color, c, len);
    (*arr)[(*n)++] = l;
}
static uint64_t memo_hash(ctbox *b) { return fnv1a((const char *)&b->b, sizeof(void *)) ^ (uint64_t)(b->e - b->b); }
static fiche_memo *memo_de(ctbox *b) { for (size_t i = 0; i < g_nfm; i++) if (g_fm[i].box == b) return &g_fm[i]; if (g_nfm >= 64) g_nfm = 0; { memset(&g_fm[g_nfm],0,sizeof g_fm[0]); g_fm[g_nfm].box = b; return &g_fm[g_nfm++]; } return NULL; }
// Coupe un texte balis√© ([C:f:b:c] [B] [P]) en lignes de largeur w, comme le jeu.
static void recouper(ctbox *box, const char *s, size_t n) {
    int w = box->width; if (w < 10 || w > 400) return;
    ctline **arr = NULL; size_t na = 0, ca = 0;
    char lt[512], lc[512]; size_t ll = 0; unsigned char cur = 7;
    char mt[512], mc[512]; size_t ml = 0;                      // mot en cours
#define POSER_MOT() do { if (ml) { if (ll && ll + 1 + ml > (size_t)w) { ligne_ajouter(&arr,&na,&ca,lt,lc,ll); ll = 0; } \
        if (ll) { lt[ll] = ' '; lc[ll] = lc[ll-1]; ll++; } memcpy(lt+ll,mt,ml); memcpy(lc+ll,mc,ml); ll += ml; ml = 0; } } while (0)
    for (size_t i = 0; i < n; ) {
        size_t bl = balise_len(s + i, n - i);
        if (bl) {
            if (s[i+1] == 'C' && s[i+2] == ':') { int f=7,b=0,br=0; sscanf(s+i,"[C:%d:%d:%d]",&f,&b,&br); cur=(unsigned char)((f&7)|((b&7)<<3)|((br&1)<<6)); }
            else if (s[i+1] == 'B' && bl == 3) { POSER_MOT(); ligne_ajouter(&arr,&na,&ca,lt,lc,ll); ll = 0; ligne_ajouter(&arr,&na,&ca,"","",0); }
            else if ((s[i+1] == 'P' || s[i+1] == 'R') && bl == 3) { POSER_MOT(); if (ll) { ligne_ajouter(&arr,&na,&ca,lt,lc,ll); ll = 0; } }
            i += bl; continue;
        }
        if (s[i] == ' ') { POSER_MOT(); i++; continue; }
        if (ml < sizeof mt - 1 && ml < (size_t)w) { mt[ml] = s[i]; mc[ml] = (char)cur; ml++; }
        i++;
    }
    POSER_MOT();
    if (ll) ligne_ajouter(&arr,&na,&ca,lt,lc,ll);
#undef POSER_MOT
    if (!na) { if (arr) _ZdlPvm(arr, ca * sizeof *arr); return; }
    for (ctline **p = box->b; p && p < box->e; p++) ligne_liberer(*p);
    if (box->b) _ZdlPvm(box->b, (size_t)(box->c - box->b) * sizeof *box->b);
    box->b = arr; box->e = arr + na; box->c = arr + ca;
    fiche_memo *m = memo_de(box); if (m) { m->arr = arr; m->n = na; m->h = memo_hash(box); }
    g_n_fiches++;
}
// PGM : traduction d'une fiche phrase par phrase quand le texte entier ne passe pas.
// Les phrases connues passent en francais, les autres restent en anglais et sont notees une par une.
static char *fiche_par_phrases(const char *s, size_t n, size_t *outn) {
    char *res = NULL; size_t rn = 0, rc = 0; int ok = 0; size_t i = 0;
    while (i < n) {
        size_t j = i, prof = 0;
        while (j < n) {
            if (s[j] == '[') prof++; else if (s[j] == ']' && prof) prof--;
            if (!prof && (s[j] == '.' || s[j] == '!' || s[j] == '?') && (j + 1 >= n || s[j+1] == ' ')) { j++; break; }
            j++;
        }
        size_t a = i; while (a < j && s[a] == ' ') a++;
        if (j > a) {
            size_t tn = 0; char *t = texte_cache(s + a, j - a, &tn, traduire_texte);
            if (rn) buf_add(&res, &rn, &rc, " ", 1);
            if (t) { buf_add(&res, &rn, &rc, t, tn); free(t); ok++; }
            else { buf_add(&res, &rn, &rc, s + a, j - a); note_miss("phrase", s + a, j - a); }
        }
        i = j;
    }
    if (!ok) { free(res); return NULL; }
    *outn = rn; return res;
}
static void traduire_fiches(void) {
    if (!g_fr || !g_supported_build || !*VS_OPEN) return;
    for (size_t k = 0; k < FICHES_N; k++) {
        vecp *raw = (vecp *)FICHE(k,0), *boxes = (vecp *)FICHE(k,1);
        if (!raw->b || raw->e < raw->b || !boxes->b || boxes->e < boxes->b) continue;
        size_t nr = (size_t)(raw->e - raw->b), nb = (size_t)(boxes->e - boxes->b);
        if (nr != nb || nr > 64) continue;
        for (size_t i = 0; i < nr; i++) {
            cxxstr rv, *r = chaine_jeu(raw->b[i], &rv) ? &rv : NULL; ctbox *box = (ctbox *)boxes->b[i];
            if (!r || !box || !r->ptr || r->len < 2 || r->len > 8000) continue;
            if (box->e <= box->b) continue;                        // bo√Æte pas encore remplie par le jeu
            fiche_memo *m = memo_de(box);
            if (m && m->arr == box->b && m->h == memo_hash(box)) continue;   // d√©j√† la n√¥tre
            char nb[8192]; size_t nn = 0;
            for (size_t z = 0; z < r->len && nn < sizeof nb; z++) { if (r->ptr[z] == ' ' && nn && nb[nn-1] == ' ') continue; nb[nn++] = r->ptr[z]; }
            size_t on = 0; g_coiffe = texte_coiffe(nb, nn); char *o = texte_cache(nb, nn, &on, traduire_texte); g_coiffe = -1;
            if (!o) o = fiche_par_phrases(nb, nn, &on);   /* PGM : phrase par phrase, les inconnues restent en anglais */
            if (!o) { note_miss("fiche", r->ptr, r->len); if (m) { m->arr = box->b; m->h = memo_hash(box); } continue; }
            note_brut("fiche", r->ptr, r->len, o, on);
            recouper(box, o, on); free(o);
        }
    }
}
// F12 : bascule fran√ßais / anglais (mode autonome). √âv√©nement SDL2 : type √† 0, keysym.sym √† 20.
static int evenement_touche(void *ev) {
    if (!ev || !g_supported_build || !g_autonome) return 0;
    uint32_t type = *(uint32_t *)ev;
    int32_t sym = *(int32_t *)((char *)ev + 20);
    uint8_t repeat = *((uint8_t *)ev + 13);
    uint16_t m = *(uint16_t *)((char *)ev + 24);
    uint16_t mod = (uint16_t)(((m & 0x00C0) ? 1 : 0) | ((m & 0x0300) ? 2 : 0) | ((m & 0x0003) ? 4 : 0));
    if (sym >= 'A' && sym <= 'Z') sym += 32;
    for (int i = 0; i < 2; i++) {
        if (!g_touches[i].sym || sym != g_touches[i].sym || mod != g_touches[i].mod) continue;
        if (type == 0x300) {                               // SDL_KEYDOWN
            if (!repeat) {
                changer_langue(!g_fr, "bascule langue");
            }
            return 1;                                      // touche consommÈe
        }
        if (type == 0x301) return 1;                       // SDL_KEYUP
    }
    return 0;
}

// v3.17 : demande de langue depuis DFHack (commande tradfr-langue) : fichier tradfr/langue_demande
// contenant "fr", "en" ou "bascule" ; lu toutes les 30 images puis supprimÈ.
static void lire_demande_langue(void) {
    static int n = 0; if (++n < 30) return; n = 0;
    FILE *f = fopen("./tradfr/langue_demande", "rb"); if (!f) return;
    char b[16] = { 0 }; size_t l = fread(b, 1, sizeof b - 1, f); fclose(f); remove("./tradfr/langue_demande");
    while (l && (b[l-1] == '\n' || b[l-1] == '\r' || b[l-1] == ' ')) b[--l] = 0;
    int fr = g_fr;
    if (!strcmp(b, "fr")) fr = 1; else if (!strcmp(b, "en")) fr = 0; else if (!strcmp(b, "bascule")) fr = !g_fr; else return;
    changer_langue(fr, "langue (commande DFHack)");
}
