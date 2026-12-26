import xml.etree.ElementTree as ET,json,collections
S='/tmp/claude-0/s/512271166213/scratchpad/'
X=lambda lo:(lo-66.9660)*85800; Z=lambda la:(39.6530-la)*111030
nodes={}; ways={}; out={}
for f in('w','e'):
    for el in ET.parse(S+f'sam/osm/{f}.osm').getroot():
        t={q.get('k'):q.get('v') for q in el.findall('tag')}
        if el.tag=='node': nodes[el.get('id')]=(X(float(el.get('lon'))),Z(float(el.get('lat')))); 
        if el.tag=='way': ways[el.get('id')]=[q.get('ref') for q in el.findall('nd')]
        if t: out[(el.tag,el.get('id'))]=(t,[(m.get('type'),m.get('ref')) for m in el.findall('member')])
def cen(k):
    if k[0]=='node': return nodes[k[1]]
    r=ways.get(k[1],[]) if k[0]=='way' else sum([ways.get(b,[]) for a,b in out[k][1] if a=='way'],[])
    p=[nodes[q] for q in r if q in nodes]
    return (sum(a for a,_ in p)/len(p),sum(b for _,b in p)/len(p)) if p else None
R=[]; K=('amenity','shop','tourism','office','healthcare','leisure','craft','historic','government')
NO={'bench','waste_basket','parking','parking_entrance','parking_space','waste_disposal','drinking_water','vending_machine','bicycle_parking','fountain','toilets','picnic_site','artwork','information','pitch','playground','garden','swimming_pool','recycling','shelter','tomb','grave_yard'}
for k,(t,_) in out.items():
    v=[(q,t[q]) for q in K if q in t]
    if not v and not('name' in t and 'building' in t): continue
    if v and v[0][1] in NO and 'name' not in t: continue
    c=cen(k)
    if not c or not(-1230<c[0]<1370 and -1010<c[1]<1230): continue
    R.append(dict(t=k[0][0]+k[1],k=(v[0][0]+'='+v[0][1]) if v else 'building='+t['building'],n=t.get('name',''),en=t.get('name:en',t.get('name:ru','')),b=t.get('building',''),lv=t.get('building:levels',''),x=round(c[0]),z=round(c[1]),a=' '.join(filter(None,(t.get('addr:street'),t.get('addr:housenumber')))),wd=t.get('wikidata',''),web=t.get('website','')))
json.dump(R,open(S+'hs/osm_poi.json','w'),ensure_ascii=False)
print(len(R),collections.Counter(q['k'].split('=')[0] for q in R)); print(collections.Counter(q['k'] for q in R).most_common(60))
for q in R:
    if q['k'].split('=')[1] in('school','college','university','townhall','kindergarten','hospital','clinic','theatre','cinema','museum','government','library','police','courthouse','post_office','bank','music_school','stadium','sports_centre','mall','supermarket','marketplace') : print(q['k'].split('=')[1],'|',q['n'],'|',q['en'],'|',q['x'],q['z'],q['t'],q['b'],q['lv'],q['a'])
