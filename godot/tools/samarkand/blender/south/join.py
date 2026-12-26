# the map extracts south of the city joined to the city's own: a,b,c.osm -> map.json; the places -> osm_poi.json
import json,sys,collections,xml.etree.ElementTree as ET
S='/tmp/claude-0/s/512271166213/scratchpad/'
d=json.load(open(S+'sam/out/map.json')); n0,w0=len(d['nodes']),len(d['ways']); own=[]
for f in('a','b','c'):
    for ev,el in ET.iterparse(S+'bul/osm/'+f+'.osm'):
        if el.tag not in('node','way','relation'): continue
        tg={c.get('k'):c.get('v') for c in el.findall('tag')}; i=el.get('id')
        if el.tag=='node':
            d['nodes'][i]=[(float(el.get('lon'))-66.966)*85707.86,(39.6530-float(el.get('lat')))*110990]
            if tg: d['ntags'][i]=tg; own.append(('n',i,tg))
        elif el.tag=='way': d['ways'][i]=[[int(c.get('ref')) for c in el.findall('nd')],tg]; own.append(('w',i,tg))
        else: d['rels'][i]=[[[c.get('type'),int(c.get('ref')),c.get('role')] for c in el.findall('member')],tg]
json.dump(d,open(S+'sam2/out/map.json','w')); print('nodes',n0,len(d['nodes']),'ways',w0,len(d['ways']))
K=('amenity','shop','tourism','office','healthcare','leisure','craft','historic','government'); R={}
NO={'bench','waste_basket','parking','parking_entrance','parking_space','waste_disposal','drinking_water','vending_machine','bicycle_parking','fountain','toilets','picnic_site','artwork','information','pitch','playground','garden','swimming_pool','recycling','shelter','tomb','grave_yard'}
for k,i,t in own:
    v=[(q,t[q]) for q in K if q in t]
    if not v and not('name' in t and 'building' in t): continue
    if v and v[0][1] in NO and 'name' not in t: continue
    p=[d['nodes'][i]] if k=='n' else [d['nodes'][str(q)] for q in d['ways'][i][0] if str(q) in d['nodes']]
    if not p: continue
    x,z=sum(a for a,_ in p)/len(p),sum(b for _,b in p)/len(p)
    if not(-1230<x<1370 and 1100<z<1830): continue
    R[k+i]=dict(t=k+i,k=(v[0][0]+'='+v[0][1]) if v else 'building='+t['building'],n=t.get('name',''),en=t.get('name:en',t.get('name:ru','')),b=t.get('building',''),lv=t.get('building:levels',''),x=round(x),z=round(z),a=' '.join(filter(None,(t.get('addr:street'),t.get('addr:housenumber')))),wd='',web='')
R=list(R.values()); I_={q['t'] for q in R}; R+=[q for q in json.load(open(S+'hs/osm_poi.json')) if q['z']>1100 and q['t'] not in I_]; json.dump(R,open(S+'sam2/hs/osm_poi.json','w'),ensure_ascii=False); print(len(R),collections.Counter(q['k'] for q in R).most_common(40))
for q in R:
    if q['n']: print(q['k'],'|',q['n'],'|',q['en'],'|',q['x'],q['z'],q['b'],q['lv'])
