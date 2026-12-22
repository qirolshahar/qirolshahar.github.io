# The crash range's table of cars: python3 -I tools/fleet/roster.py DIR (converted GLB + JSON of convert.py) lab/dynamics.gd lab/cage.gd
# Sizes come from the models; mass, drag and the kind of engine are estimates for the real car (with its tuning).
import sys,re,json,os; HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE); import plates,numpy as np
A=lambda i,label,file,kg,cd,engine,paint:(i,label,file,kg,cd,engine,paint)
T=[
A(0,"Gentra Tuning","chevrolet_gentra",1265,.33,"dd","08080a"),A(1,"Cobalt","chevrolet_cobalt_2014",1160,.34,"dd","ffffff"),A(2,"Nexia 2 Tuning","daewoo_nexia_2",1080,.35,"dd","e8e8ea"),
A(3,"Malibu 2","chevrolet_malibu_2022",1480,.29,"tsp","6c6c6c"),A(4,"Tahoe Z71","chevrolet_tahoe_2007",2540,.39,"ct-v8","060607"),A(5,"G-Class","mercedes_g_class_2008",2560,.54,"b-v8","717171"),
A(7,"Corolla","toyota_corolla_2014",1290,.28,"dd","e7e7e7"),A(8,"Tucson L","hyundai_tucson_2015",1590,.33,"tsu","606c66"),A(9,"Duster","dacia_duster_2010",1290,.42,"dd","1a1b1d"),
A(10,"Mini Cooper S Classic","mini_countryman_2017",690,.48,"su-low","0b3a1e"),A(11,"BMW M3 E30","bmw_x4_2014",1200,.33,"su-mid","b81a1a"),A(12,"Audi RS Q e-tron Dakar","audi_q7_2015",2100,.50,"ev","2a2b2d"),
A(13,"Audi TT Roadster","audi_tt_2014_roadster",1400,.31,"tsp","d00808"),A(14,"Mercedes-AMG GT","mercedes_sl65amg_2008_black",1615,.36,"b-v8","0b3a5f"),A(15,"Volvo V60 Polestar","volvo_v60_polestar_2013",1790,.30,"b-i6r","1392dd"),
A(16,"Toyota AE86 Trueno","honda_prelude_1983",970,.35,"su-low","cacaca"),A(17,"GT-R Liberty Walk","nissan_skyline_gtr_1989",1740,.30,"b-i6r","2a1230"),A(18,"Tesla Model 3","tesla_model3_2017",1780,.23,"ev","c0000a"),
A(19,"IONIQ 5","hyundai_ioniq_5_2022",2020,.29,"ev","b6b6b8"),A(20,"Hyundai N Vision 74","volvo_ex30_2024",2400,.33,"ev","a9abae"),A(21,"Hummer EV","gmc_hummer_2021",4100,.50,"ev","424242"),
A(22,"Sprinter","mercedes_sprinter_2006",2250,.37,"ds8","eeeeee"),A(23,"Step-Van Lowrider","fiat_ducato_2014",2300,.60,"gv8","7c3a36"),A(24,"Iveco Daily 1990","iveco_daily_1982",2200,.45,"ds8","e4e4e4"),
A(25,"Iveco Daily 2014","iveco_daily_2019",2300,.36,"ds8","e9e9e9"),A(26,"KamAZ Dekotora","mazda_titan_1992",10500,.75,"ds8","8d1410"),A(27,"Volkswagen T3","mitsubishi_delica_1986",1550,.44,"su-low","765811"),
A(28,"Shacman X6000","shacman_x6000_2019",8400,.55,"ds8","cccccc"),A(29,"Fiat 500 Outlaw","generic_compact_2007",590,.40,"su-low","5e7f4a"),A(30,"Golf R32","generic_hatchback_2007",1480,.32,"b-i6r","144bec"),
A(31,"Toyota Supra","generic_hatchback_2011",1510,.32,"b-i6r","c40015"),A(32,"Volga GAZ-3102","generic_sedan_1990",1470,.42,"dd","08080a"),A(33,"VAZ-2101 Rat Look","generic_sedan_1991",955,.46,"su-low","c08a2c"),
A(34,"BMW E34 Stance","generic_sedan_1994",1525,.31,"b-i6r","0a0a0b"),A(35,"Honda Civic Type R","generic_sedan_1995",1080,.33,"su-mid","ececec"),A(36,"BMW E38 Cyberbody","generic_sedan_1998",1900,.36,"b-v8","26282a"),
A(37,"Datsun 280Z Widebody","generic_sedan_1999",1200,.42,"b-i6r","e69d1d"),A(38,"BMW M3 E46","generic_sedan_2003",1495,.32,"b-i6r","919496"),A(39,"UAZ Hunter","generic_suv_1965",1850,.55,"dd","d9871c"),
A(40,"Damas","generic_van_1992",760,.42,"su-low","f4f4f4"),A(41,"Roadjack Wagon","generic_wagon_1980",1550,.44,"gv8","fdb617")]
if __name__=='__main__':
    D,dyn,cage=sys.argv[1:4]; s=open(dyn).read(); c=open(cage).read(); a=s.index('const CARS := ['); b=s.index('const RADII'); old=re.findall(r'\[.*?Color\("[0-9a-f]+"\)\]',s[a:b])
    nums=lambda t,k:re.search(r'const '+k+r' := \[([^\]]*)\]',t); R=nums(s,'RADII').group(1).split(','); E=nums(s,'ENGINES').group(1).split(','); W=nums(c,'WIDTH').group(1).split(',')
    R=[x.strip() for x in R]; E=[x.strip() for x in E]; W=[x.strip() for x in W]; assert len(old)==len(R)==len(E)==len(W)==42,(len(old),len(R),len(E),len(W))
    for i,label,f,kg,cd,eng,paint in T:
        j=json.load(open(os.path.join(D,f+'.json'))); v=plates.tris(os.path.join(D,f+'.glb')).reshape(-1,3); y=v[:,1]; w=2*np.percentile(abs(v[(y>.2*j['H'])&(y<.5*j['H'])][:,2]),99.8)
        old[i]='["%s","%s",%.1f,%.3f,%.3f,%.3f,%.3f,Color("%s")]'%(label,f,kg,j['wb'],j['L'],j['H'],cd*.83*w*j['H'],paint); R[i]='%.4g'%j['r']; E[i]='"%s"'%eng; W[i]='%.2f'%w
    s=s[:a]+'const CARS := [\n\t'+',\n\t'.join(old)+']\n'+s[b:]; s=s.replace(nums(s,'RADII').group(1),', '.join(R)).replace(nums(s,'ENGINES').group(1),', '.join(E)); c=c.replace(nums(c,'WIDTH').group(1),', '.join(W))
    open(dyn,'w').write(s); open(cage,'w').write(c)
