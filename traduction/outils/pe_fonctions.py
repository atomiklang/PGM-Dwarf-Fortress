#!/usr/bin/env python3
"""Outils pour situer une fonction du jeu Windows (PE x64) : début de fonction (.pdata), textes, références."""
import struct,re
class PE:
    def __init__(s,chemin):
        s.b=b=open(chemin,'rb').read(); o=struct.unpack_from('<I',b,60)[0]; s.ts=struct.unpack_from('<I',b,o+8)[0]
        n=struct.unpack_from('<H',b,o+6)[0]; os_=struct.unpack_from('<H',b,o+20)[0]; s.sec={}
        for i in range(n):
            q=o+24+os_+40*i; vs,va,rs,ro=struct.unpack_from('<IIII',b,q+8); s.sec[b[q:q+8].rstrip(b'\0').decode()]=(va,rs,ro)
        va,rs,ro=s.sec['.pdata']; s.f=[]
        for i in range(ro,ro+rs,12):
            d,f,u=struct.unpack_from('<III',b,i)
            if d: s.f.append((d,f))
        s.f.sort()
    def off(s,rva):
        for va,rs,ro in s.sec.values():
            if va<=rva<va+rs: return rva-va+ro
    def rva(s,off):
        for va,rs,ro in s.sec.values():
            if ro<=off<ro+rs: return off-ro+va
    def code(s,rva,n): o=s.off(rva); return s.b[o:o+n]
    def fonction(s,rva):
        import bisect; i=bisect.bisect_right(s.f,(rva,1<<40))-1; return s.f[i] if i>=0 and s.f[i][0]<=rva<s.f[i][1] else None
    def texte(s,t):
        return [s.rva(m.start()+1) for m in re.finditer(b'\0'+re.escape(t)+b'\0',s.b)]
    def refs(s,cible):
        """instructions à adressage relatif (lea, mov, call, jmp) qui visent cible"""
        if not hasattr(s,'idx'):
            import collections; s.idx=collections.defaultdict(list); va,rs,ro=s.sec['.text']
            for m in re.finditer(rb'[\x48\x4c][\x8d\x8b][\x05\x0d\x15\x1d\x25\x2d\x35\x3d]|[\xe8\xe9]',s.b[ro:ro+rs]):
                k=m.end()+ro
                if k+4<=ro+rs: s.idx[k-ro+va+4+struct.unpack_from('<i',s.b,k)[0]].append(m.start()+va)
        return s.idx.get(cible,[])
