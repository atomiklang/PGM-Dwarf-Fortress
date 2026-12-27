/* Phrases de la fiche Caractere (traits, valeurs, tics) : le jeu les compose par morceaux, on les recompose en francais.
 * Cles du dictionnaire "car:..." : she/he, her/his/him et herself/himself y sont ecrits @ ; en francais, {masculin|feminin}.
 * Tout ou rien : si un seul morceau est inconnu, on rend la main au reste du moteur. */
typedef struct { char *b; size_t n, c; int fem; } car_t;
static void car_add(car_t *o, const char *s, size_t n) {             // {il|elle}, puis les formes en (e)
    char *t = NULL; size_t tn = 0, tc = 0;
    for (size_t i = 0; i < n; i++) {
        const char *f = s[i] == '{' ? memchr(s + i, '}', n - i) : NULL, *m = f ? memchr(s + i, '|', (size_t)(f - s) - i) : NULL;
        if (!m) { buf_add(&t, &tn, &tc, s + i, 1); continue; }
        if (o->fem) buf_add(&t, &tn, &tc, m + 1, (size_t)(f - m - 1)); else buf_add(&t, &tn, &tc, s + i + 1, (size_t)(m - s) - i - 1);
        i = (size_t)(f - s);
    }
    if (t) genre_resoudre(t, tn, o->fem ? 1 : 2, &o->b, &o->n, &o->c);
    free(t);
}
static void car_str(car_t *o, const char *s) { car_add(o, s, strlen(s)); }
/* she/he... -> @, mots entiers seulement ; le resultat n'est jamais plus long que l'original */
static size_t car_normer(const char *s, size_t n, char *d) {
    static const char *pr[] = {"herself","himself","she","her","his","him","he",NULL};
    size_t k = 0;
    for (size_t i = 0; i < n;) {
        int f = 0; if (s[i] == ' ' && k && d[k-1] == ' ') { i++; continue; }      // le jeu double parfois l'espace
        if (i == 0 || !lettre((unsigned char)s[i-1])) for (int p = 0; pr[p] && !f; p++) {
            size_t l = strlen(pr[p]);
            if (i + l <= n && (s[i] | 32) == pr[p][0] && !memcmp(s + i + 1, pr[p] + 1, l - 1) && (i + l == n || !lettre((unsigned char)s[i+l]))) { d[k++] = '@'; i += l; f = 1; }
        }
        if (!f) d[k++] = s[i++];
    }
    return k;
}
static const entry_t *car_mot(const char *s, size_t n) {
    char k[600]; if (!n || n + 8 > sizeof k) return NULL;
    memcpy(k, "car:", 4); memcpy(k + 4, s, n);
    const entry_t *e = tab_get(k, n + 4); if (e || memchr(s, '@', n)) return e;
    if ((e = tab_get(s, n))) return e;
    k[3] = ' '; return tab_get(k + 3, n + 1);                         // le jeu ecrit " values harmony", avec une espace devant
}
/* liaisons entre deux morceaux, chacun traduit a part ; les formes en 's d'abord */
static const struct { const char *en, *fr; } CAR_LIENS[] = {
    {", though @ ", ", m\x88me {s'il|si elle} "}, {", even though @ ", ", m\x88me {s'il|si elle} "}, {", although @ ", ", m\x88me {s'il|si elle} "},
    {", but @ ", ", mais {il|elle} "}, {", and @ ", ", et {il|elle} "}, {" and @ ", " et {il|elle} "},
    {", since @ ", ", puisqu'{il|elle} "}, {", as @ ", ", car {il|elle} "}, {" since @ ", " puisqu'{il|elle} "}, {" as @ ", " car {il|elle} "}, {" because @ ", " parce qu'{il|elle} "},
    {" whenever @'s ", " chaque fois qu'{il|elle} est "}, {" for when @'s ", " quand {il|elle} est "}, {" when @'s ", " quand {il|elle} est "}, {" after @'s ", " apr\x8as qu'{il|elle} "},
    {" whenever @ ", " chaque fois qu'{il|elle} "}, {" for when @ ", " quand {il|elle} "}, {" when @ ", " quand {il|elle} "}, {" after @ ", " apr\x8as qu'{il|elle} "}, {NULL, NULL}};
static int car_morceau(const char *s, size_t n, car_t *o, int prof) {
    const entry_t *e = car_mot(s, n); if (e) { car_add(o, e->val, e->vlen); return 1; }
    if (prof > 4) return 0;
    for (size_t i = 1; i + 6 < n; i++) {                              // "is unfocused" + "after being unable to pray", "slouches" + "when there's a lull in conversation"
        if (s[i] != ' ' || (memcmp(s + i, " after ", 7) && memcmp(s + i, " when", 5))) continue;
        const entry_t *d = car_mot(s + i + 1, n - i - 1); size_t av = o->n; if (!d) continue;
        if (car_morceau(s, i, o, prof + 1)) { car_str(o, " "); car_add(o, d->val, d->vlen); return 1; }
        o->n = av;
    }
    for (int k = 0; CAR_LIENS[k].en; k++) {
        size_t l = strlen(CAR_LIENS[k].en), av = o->n;
        for (const char *p = s, *f; (f = memmem(p, n - (size_t)(p - s), CAR_LIENS[k].en, l)); p = f + 1) {
            size_t a = (size_t)(f - s); if (!a) continue;
            if (car_morceau(s, a, o, prof + 1)) { car_str(o, CAR_LIENS[k].fr); if (car_morceau(f + l, n - a - l, o, prof + 1)) return 1; }
            o->n = av;
        }
    }
    return 0;
}
/* A, B, C and D : morceau connu le plus long d'abord, car un morceau peut contenir une virgule ou "and" */
static int car_liste(const char *s, size_t n, car_t *o, int prof) {
    size_t av = o->n;
    if (prof > 60) return 0;
    if (car_morceau(s, n, o, 0)) return 1;
    o->n = av;
    for (size_t i = n; i-- > 1;) {
        size_t l; const char *fr;
        if (i + 6 < n && !memcmp(s + i, ", and ", 6)) { l = 6; fr = " et "; }
        else if (i + 2 < n && !memcmp(s + i, ", ", 2)) { l = 2; fr = ", "; }
        else if (i + 5 < n && !memcmp(s + i, " and ", 5)) { l = 5; fr = " et "; }
        else continue;
        if (!car_mot(s, i)) continue;
        car_morceau(s, i, o, 0); car_str(o, fr);
        if (car_liste(s + i + l, n - i - l, o, prof + 1)) return 1;
        o->n = av;
    }
    return 0;
}
/* Preferences : une liste de choses, traduites une a une ; un nom inconnu reste tel quel */
static void car_chose(car_t *o, const char *s, size_t n) {
    static const char *const av[][2] = {{"the sight of ", "la vue de "}, {"the sound of ", "le son de "}, {"the color ", "la couleur "}, {"the words of ", "les paroles de "}, {NULL, NULL}};
    for (int k = 0; av[k][0]; k++) { size_t l = strlen(av[k][0]); if (n > l && !memcmp(s, av[k][0], l)) { buf_add(&o->b, &o->n, &o->c, av[k][1], strlen(av[k][1])); s += l; n -= l; break; } }
    const char *f = memmem(s, n, " for their ", 11);
    if (f) {                                                          // "ducks for their quacks"
        size_t a = (size_t)(f - s) + 11; char k[200];
        car_chose(o, s, a - 11); s += a; n -= a;
        if (n + 6 < sizeof k) { memcpy(k, "their ", 6); memcpy(k + 6, s, n); const entry_t *e = car_mot(k, n + 6); if (e) { buf_add(&o->b, &o->n, &o->c, " pour ", 6); buf_add(&o->b, &o->n, &o->c, e->val, e->vlen); return; } }
const entry_t *e = car_mot(s, n); int pl = n > 1 && s[n-1] == 's' && s[n-2] != 's';   // pluriel si l'anglais ET le premier mot francais le sont
        if (e && pl) { size_t w = 0; while (w < e->vlen && e->val[w] != ' ') w++; pl = w && strchr("sxz", e->val[w-1]) != NULL; }
        buf_add(&o->b, &o->n, &o->c, pl ? " pour leurs " : " pour leur ", pl ? 12 : 11);
    }
    size_t vl = 0; char *v = NULL; const entry_t *e = car_mot(s, n);
    if (e) { buf_add(&o->b, &o->n, &o->c, e->val, e->vlen); return; }
    if (n > 7 && n < 120 && !memcmp(s + n - 7, " fabric", 7)) {       // "pig tail fabric" : meme chose que "pig tail cloth"
        char k[128]; memcpy(k, s, n - 6); memcpy(k + n - 6, "cloth", 5); size_t m = n - 1;
        if ((e = car_mot(k, m))) { buf_add(&o->b, &o->n, &o->c, e->val, e->vlen); return; }
        if (!modele_lookup(k, m, &v, &vl)) v = traduire_court(k, m, &vl);
    }
    if (!v && !modele_lookup(s, n, &v, &vl)) v = traduire_court(s, n, &vl);
    if (v) buf_add(&o->b, &o->n, &o->c, v, vl); else buf_add(&o->b, &o->n, &o->c, s, n);
    free(v);
}
static void car_choses(car_t *o, const char *s, size_t n) {
    size_t d = 0;
    for (size_t i = 0; i < n; i++) {
        size_t l = i + 2 < n && !memcmp(s + i, ", ", 2) ? 2 : i + 5 < n && !memcmp(s + i, " and ", 5) ? 5 : 0; if (!l) continue;
        car_chose(o, s + d, i - d); buf_add(&o->b, &o->n, &o->c, l == 2 ? ", " : " et ", l == 2 ? 2 : 4); i += l - 1; d = i + 1;
    }
    car_chose(o, s + d, n - d);
}
static int preference_phrase(const char *s, size_t n, char **out, size_t *outn) {
    static const struct { const char *en, *fr; int fem; } D[] = {
        {"When possible, she prefers to consume ", "Quand c'est possible, elle aime consommer : ", 1}, {"When possible, he prefers to consume ", "Quand c'est possible, il aime consommer : ", 0},
        {"She absolutely detests ", "Elle d\x82teste absolument : ", 1}, {"He absolutely detests ", "Il d\x82teste absolument : ", 0}, {"She likes ", "Elle aime : ", 1}, {"He likes ", "Il aime : ", 0}, {NULL, NULL, 0}};
    if (n < 14 || n > 6000 || s[n-1] != '.' || !memcmp(s, "She likes to ", 13) || !memcmp(s, "He likes to ", 12)) return 0;
    car_t o = {0};
    for (int k = 0; D[k].en; k++) { size_t l = strlen(D[k].en); if (n > l + 1 && !memcmp(s, D[k].en, l)) { o.fem = D[k].fem; buf_add(&o.b, &o.n, &o.c, D[k].fr, strlen(D[k].fr)); car_choses(&o, s + l, n - l - 1); buf_add(&o.b, &o.n, &o.c, ".", 1); *out = o.b; *outn = o.n; return 1; } }
    const char *f = memmem(s, n < 90 ? n : 90, " likes ", 7);           // "Enina Iveiwo likes ..." : que des mots a majuscule devant
    if (!f || f == s) return 0;
    for (const char *q = s; q < f; q++) if ((q == s || q[-1] == ' ') && ((*q >= 'a' && *q <= 'z') || !lettre((unsigned char)*q))) return 0;
    if (memchr(s, ':', (size_t)(f - s)) || memchr(s, '.', (size_t)(f - s))) return 0;
    buf_add(&o.b, &o.n, &o.c, s, (size_t)(f - s)); buf_add(&o.b, &o.n, &o.c, " aime : ", 8); car_choses(&o, f + 7, n - 1 - (size_t)(f + 7 - s)); buf_add(&o.b, &o.n, &o.c, ".", 1);
    *out = o.b; *outn = o.n; return 1;
}
/* "@ hands ..." : la main est le sujet ; sinon "@ ..." = il/elle */
static int car_suite(const char *s, size_t n, car_t *o) {
    size_t av = o->n;
    if (n > 9 && (!memcmp(s, "@ voice ", 8) || !memcmp(s, "@ hands ", 8) || !memcmp(s, "@ body ", 7))) return car_morceau(s, n, o, 0);
    if (n > 26 && !memcmp(s, "it's easy to tell because ", 26) && !car_mot(s, n)) { car_str(o, "cela se voit, car "); return car_suite(s + 26, n - 26, o); }
    if (n < 3 || memcmp(s, "@ ", 2)) return car_morceau(s, n, o, 0);
    car_str(o, "{il|elle} "); if (car_liste(s + 2, n - 2, o, 0)) return 1;
    o->n = av; return 0;
}
static int caractere_phrase0(const char *s, size_t n, char **out, size_t *outn) {
    static const char *const DEB[] = {"She ", "He ", "Her ", "His ", "When ", "Whenever ", "Overall, ", "Like others in ", NULL};
    static const char *const FEM[] = {" she ", " her ", " she'", " herself", NULL};
    if (n < 8 || n > 6000 || s[n-1] != '.') return 0;
    int k = 0; while (DEB[k] && (n < strlen(DEB[k]) || memcmp(s, DEB[k], strlen(DEB[k])))) k++;
    if (!DEB[k]) return 0;
    int fem = k == 0 || k == 2; if (k > 3) for (int f = 0; FEM[f]; f++) if (memmem(s, n, FEM[f], strlen(FEM[f]))) fem = 1;
    char *t = malloc(n + 1); size_t l = car_normer(s, n - 1, t); car_t o = {0}; o.fem = fem; int ok = 0;
    if (l > 28 && !memcmp(t, "Like others in @ culture, @ ", 28)) { car_str(&o, "Comme le veut sa culture, "); ok = car_suite(t + 26, l - 26, &o); }
    else if (l > 11 && !memcmp(t, "Overall, @ ", 11)) { car_str(&o, "Dans l'ensemble, "); ok = car_suite(t + 9, l - 9, &o); }
    else if (l > 13 && !memcmp(t, "@ personally ", 13)) { car_str(&o, "\xb7 titre personnel, {il|elle} "); ok = car_liste(t + 13, l - 13, &o, 0); }
    else if (t[0] == 'W') {                                           // When she's bored, she ... / When there's a lull ..., her hands ...
        const char *v = memmem(t, l, ", ", 2); size_t d = 0, z = v ? (size_t)(v - t) : 0; const entry_t *e;
        t[0] = 'w';
        if (v && (e = car_mot(t, z))) { car_add(&o, e->val, e->vlen); d = 1; }
        else if (v && z > 9 && !memcmp(t, "when @'s ", 9)) { car_str(&o, "quand {il|elle} est "); d = car_morceau(t + 9, z - 9, &o, 0); }
        else if (v && z > 7 && !memcmp(t, "when @ ", 7)) { car_str(&o, "quand {il|elle} "); d = car_morceau(t + 7, z - 7, &o, 0); }
        else if (v && z > 13 && !memcmp(t, "whenever @'s ", 13)) { car_str(&o, "chaque fois qu'{il|elle} est "); d = car_morceau(t + 13, z - 13, &o, 0); }
        else if (v && z > 11 && !memcmp(t, "whenever @ ", 11)) { car_str(&o, "chaque fois qu'{il|elle} "); d = car_morceau(t + 11, z - 11, &o, 0); }
        if (d) { car_str(&o, ", "); ok = car_suite(t + z + 2, l - z - 2, &o); }
    } else ok = car_suite(t, l, &o);
    free(t);
    if (!ok || !o.n) { free(o.b); return 0; }
    if (o.b[0] >= 'a' && o.b[0] <= 'z') o.b[0] -= 32;
    car_str(&o, "."); *out = o.b; *outn = o.n; return 1;
}
static int caractere_phrase(const char *s, size_t n, char **out, size_t *outn) { return caractere_phrase0(s, n, out, outn) || preference_phrase(s, n, out, outn); }
