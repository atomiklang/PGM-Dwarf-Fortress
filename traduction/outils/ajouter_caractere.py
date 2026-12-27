#!/usr/bin/env python3
"""Ajoute ou remplace les phrases de caractère dans donnees/dictionnaire.csv (clés « car:… »).
Usage : ajouter_caractere.py fichier.txt…   Lignes « anglais => français », she/her/herself écrits @, accords {masculin|féminin}."""
import sys,re,pathlib
D=pathlib.Path(__file__).resolve().parent.parent/'donnees/dictionnaire.csv'
q=lambda s:'"'+s.replace('"','""')+'"'
new={}
for f in sys.argv[1:]:
    for n,l in enumerate(open(f,encoding='utf8'),1):
        l=l.rstrip('\n')
        if not l or l[0]=='#': continue
        a,b=l.split(' => '); b=b.replace('œ','oe').replace('Œ','Oe').replace('’',"'")
        if re.search(r'\b(she|he|her|his|him|herself|himself)\b',a): sys.exit(f'{f}:{n} pronom non remplacé : {a}')
        b.encode('cp850'); new['car:'+a]=b
t=D.read_bytes(); nl=b'\r\n' if b'\r\n' in t[:5000] else b'\n'; L=t.split(nl)
fin=L.pop() if L[-1]==b'' else None
L=[l for l in L if not(l.startswith(b'"car:') and l[1:].split(b'","')[0].decode('cp850').replace('""','"') in new)]
L+=[f'{q(k)},{q(v)}'.encode('cp850') for k,v in new.items()]
D.write_bytes(nl.join(L)+(nl if fin is not None else b'')); print(len(new),'phrases')
