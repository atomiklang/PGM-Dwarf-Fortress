"""Textes des mods de Full Overhaul (abonnements locaux) absents du dictionnaire et des modèles.
À lancer après une mise à jour de mod. --liste : affiche chaque texte manquant."""
import re,glob,os,json,collections
H=os.path.expanduser('~'); S=H+'/.local/share/Steam/steamapps'; T=os.path.dirname(os.path.abspath(__file__))+'/donnees/'
import csv,io,sys
d=set(); 
for n in ('dictionnaire.csv','corrections_fr.csv'):
    for r in csv.reader(io.StringIO(open(T+n,encoding='cp850').read())):
        if r: d.add(r[0].strip().lower())
mod=[]
for l in open(T+'modeles.txt',encoding='cp850'):
    if ' => ' in l and not l.startswith('#'):
        a=l.split(' => ')[0].strip()
        if a: mod.append(re.sub(r'\\\{[^}]*\\\}','(.+)',re.escape(a)))
mods=[re.compile('^'+m+'$',re.I) for m in mod if not m.startswith('(.+)')]
G=json.load(open(S+'/common/Dwarf Fortress/dfhack-config/mod-manager.json')); L=G if isinstance(G,list) else G['presets']
full=[m['id'] for x in L if x['name']=='Full Overhaul' for m in x['modlist']]
D={}
for p in glob.glob(S+'/workshop/content/975370/*/info.txt'):
    D[re.search(r'\[ID:([^\]]*)',open(p,encoding='cp437').read())[1]]=os.path.dirname(p)
out={}
for i in full:
    if i not in D: continue
    N=collections.OrderedDict()
    for f in sorted(glob.glob(D[i]+'/objects/**/*.txt',recursive=True)):
        t=open(f,encoding='cp437').read()
        if '[OBJECT:LANGUAGE' in t: continue
        for tag,v in re.findall(r'\[(NAME|NAME_PLURAL|ADJECTIVE|NAME_SINGULAR|NAME_ADJ|STATE_NAME|STATE_ADJ|STATE_NAME_ADJ|SEED|GROWTH_NAME|CASTE_NAME|GENERAL_CHILD_NAME|GENERAL_BABY_NAME|CHILDNAME|BABYNAME|CATEGORY_NAME|CATEGORY_DESCRIPTION|DESCRIPTION|PREFIX|PREFSTRING|ARMORLEVEL|WAFERS|STONE_NAME|IS_GEM|ALL_NAME|ALL_NAME_ADJ|PROFESSION_NAME|HABIT|CE_SAY)[^\]:]*:([^\]]+)\]',t):
            ps=v.split(':')
            if tag.startswith('STATE'): ps=ps[1:]
            if tag=='PROFESSION_NAME': ps=ps[1:]
            if tag=='SEED': ps=ps[:2]
            for p in ([v] if tag in('DESCRIPTION','CATEGORY_DESCRIPTION') else ps):
                p=p.strip().split('\n')[0]
                if len(p)>2 and not re.fullmatch(r'[A-Z0-9_ ]+|STP|none|NA',p) and re.search('[a-z]',p) and '!ARG' not in p: N.setdefault(p,tag)
    a=[(k,g) for k,g in N.items() if k.lower() not in d and not any(m.match(k) for m in mods)]
    out[i]=a
    if a: print(i,len(N),'textes, manquants',len(a),[k for k,_ in (a if '--liste' in sys.argv else a[:5])])
print(sum(len(a) for a in out.values()),'texte(s) manquant(s)')
