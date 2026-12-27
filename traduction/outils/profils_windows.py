#!/usr/bin/env python3
"""Fabrique windows/profils.h : empreinte, adresses et premiers octets des fonctions, pour chaque exécutable Windows pris en charge.
Usage : profils_windows.py <dossier Banc Windows>. Adresses relevées avec pe_fonctions.py (voir Dossiers/Chantiers PGM.md, Windows)."""
import hashlib,os,sys
from pe_fonctions import PE
NOMS=['addst','top_addst','addst_flag','addcoloredst','add_paragraph','textes balisés','découpe des infobulles']
V=[('Steam','df-steam',0x18c9550,[0xaf6470,0xaf6550,0xaf6380,0xaf62a0,0x903730,0xd6d040,0x549ea0]),
   ('Classique / itch','df',0x18c2520,[0xaf3270,0xaf3350,0xaf3180,0xaf30a0,0x900d70,0xd69e40,0x547690])]
o='/* Fichier produit par outils/profils_windows.py. Ordre des fonctions : '+', '.join(NOMS)+'. */\n'
o+='#define N_CROCHETS %d\n'%len(NOMS)
o+='typedef struct {const char *nom;unsigned char sha256[32];uint32_t date,jeu;uint32_t rva[N_CROCHETS];unsigned char octets[N_CROCHETS][16];} profil_t;\nstatic const profil_t PROFILS[]={\n'
h=lambda b:'{'+','.join('0x%02x'%x for x in b)+'}'
corps=[]
for nom,d,jeu,adr in V:
    c=os.path.join(sys.argv[1],d,'Dwarf Fortress.exe'); p=PE(c)
    for n,a in zip(NOMS,adr):
        f=p.fonction(a); assert f and f[0]==a,(nom,n,hex(a))
        corps.append((n,p.code(a,16)))
    o+=' {"%s",%s,0x%08x,0x%x,{%s},\n  {%s}},\n'%(nom,h(hashlib.sha256(p.b).digest()),p.ts,jeu,','.join(hex(a) for a in adr),',\n   '.join(h(p.code(a,16)) for a in adr))
m=len(NOMS)
for i in range(m):   # les deux versions doivent commencer pareil (hors adresses relatives)
    print(NOMS[i],corps[i][1].hex(),corps[i+m][1].hex())
open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../windows/profils.h'),'w').write(o+'};\n')
