# the map extracts of the road to the station joined to the city's own map: n1..n5.osm -> out/map_w.json (in the city's metres)
import json,xml.etree.ElementTree as ET
S='/tmp/claude-0/s/512271166213/scratchpad/'
d=json.load(open(S+'sam/out/map.json')); n0,w0=len(d['nodes']),len(d['ways']); new=set()
for f in('n1','n2','n3','n4','n5'):
    for ev,el in ET.iterparse(S+'sam/osm2/'+f+'.osm'):
        if el.tag not in('node','way','relation'): continue
        tg={c.get('k'):c.get('v') for c in el.findall('tag')}; i=el.get('id')
        if el.tag=='node':
            d['nodes'][i]=[(float(el.get('lon'))-66.966)*85707.86,(39.6530-float(el.get('lat')))*110990]
            if tg: d['ntags'][i]=tg
        elif el.tag=='way': d['ways'][i]=[[int(c.get('ref')) for c in el.findall('nd')],tg]
        else: d['rels'][i]=[[[c.get('type'),int(c.get('ref')),c.get('role')] for c in el.findall('member')],tg]
json.dump(d,open(S+'sam3/out/map_w.json','w')); print('nodes',n0,len(d['nodes']),'ways',w0,len(d['ways']))
