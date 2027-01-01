# what lanes_fit.gd measured -> models/samarkand/lanes.json: how far the lanes move over where kerbs, strips or walls stand in them.
#   python3 lanes_fit.py RAW.json [RAW2.json …] OUT.json
import json,sys
SLOPE=.16            # a car moves over by this much of the way it goes
LEAST=2.75           # closer than this two lanes do not lie side by side: then there is one lane less
SKIP={2591}          # moving over there brings the lane to a lamp post: a low kerb at a crossing is the lesser thing
out=[]; gone=0; tight=[]
for p in sys.argv[1:-1]:
    for q in json.load(open(p)):
        if q['e'] in SKIP: continue
        o=q['o']; k=q['k']; L=q['l']; kept=list(o)
        def span(ls):                                            # where the inner and the outer lane may be at each place
            a=[]
            for s,lo,hi in k:
                u=o[0]+lo; v=o[-1]+hi                            # the clear ground less half a car, as far as it was looked at
                a.append((s,max(0.,u-ls[0]),min(0.,v-ls[-1])))
            return a
        # single bad places between good ones at crossings (a median of the other street) are no reason to swerve
        bad=[i for i,(s,lo,hi) in enumerate(k) if lo>.15 or hi<-.15]
        run=[i for i in bad if (i-1 in bad or i+1 in bad)]
        k=[[s,lo,hi] if i in run else [s,0.,0.] for i,(s,lo,hi) in enumerate(k)]
        if not run: continue
        while len(kept)>1:
            w=min((kept[-1]+hi)-(kept[0]+lo) for s,lo,hi in span(kept)); n=sum(1 for s,lo,hi in span(kept) if (kept[-1]+hi)-(kept[0]+lo)<LEAST*(len(kept)-1))
            if n<2: break
            lo=max(x[1] for x in span(kept)); hi=-min(x[2] for x in span(kept)); kept=kept[1:] if lo>=hi else kept[:-1]; gone+=1
        a=span(kept); lo=[max(0.,max(y[1]-SLOPE*abs(y[0]-x[0]) for y in a)) for x in a]; hi=[min(0.,min(y[2]+SLOPE*abs(y[0]-x[0]) for y in a)) for x in a]
        if max(lo)<.12 and min(hi)>-.12 and len(kept)==len(o): continue
        mid=[(kept[0]+u+kept[-1]+v)/2 for u,v in zip(lo,hi)]
        for i in range(len(lo)):                                 # never one past the other
            if kept[0]+lo[i]>kept[-1]+hi[i]: lo[i]=mid[i]-kept[0]; hi[i]=mid[i]-kept[-1]
        out.append(dict(e=q['e'],x=q['x'],z=q['z'],l=L,o=[round(v,2) for v in kept],f=[round(v,2) for u in zip(lo,hi) for v in u]))
        tight.append((round(max(max(lo),-min(hi)),2),q['e'],len(o),len(kept),round(L)))
json.dump(out,open(sys.argv[-1],'w'),separators=(',',':'))
print('streets',len(out),'lanes given up',gone); print(sorted(tight,reverse=True)[:40])
