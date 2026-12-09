#!/usr/bin/env python3
"""Build detailed, geometry-first modern buildings for QIROL SHAHAR.

These are real 3D meshes, not four-sided facade images:
- walls are split around window openings
- windows sit inside deep reveals
- balcony slabs, glass rails, mullions, fins, columns and roof plant are geometry
- tileable procedural PBR maps provide surface finish only
"""
from pathlib import Path
from collections import defaultdict
import json
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
import trimesh

OUT = Path("assets/models/modern-city")
OUT.mkdir(parents=True, exist_ok=True)
SIZE = 512

def texture_set(kind: str, seed: int):
    rng = np.random.default_rng(seed)
    presets = {
        "limestone": ([202,190,166], .84, 0.0),
        "white_stone": ([218,216,207], .78, 0.0),
        "concrete": ([135,145,151], .92, 0.0),
        "terracotta": ([155,78,49], .78, 0.0),
        "wood": ([105,67,42], .72, 0.0),
        "dark_stone": ([48,58,67], .72, 0.0),
        "metal": ([123,139,151], .34, .72),
        "glass": ([30,65,85], .16, .28),
    }
    base, roughness, metal = presets.get(kind, ([170,170,165], .82, 0.0))
    base = np.array(base, dtype=np.float32)
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    broad = (np.sin(xx/57.0+seed) + np.cos(yy/81.0+seed*.7))*2.2
    medium = rng.normal(0, 2.8, (SIZE,SIZE))
    fine = rng.normal(0, 3.3, (SIZE,SIZE))
    field = broad + medium + fine
    if kind == "wood":
        field += np.sin(xx/5.3 + np.sin(yy/29.0))*5.5
    if kind == "terracotta":
        field += np.sin(xx/17.0)*3.0
    if kind == "glass":
        field += np.sin(xx/35.0)*5.5 + (xx/SIZE)*2.0
    rgb = np.clip(base[None,None,:] + field[:,:,None], 0, 255).astype(np.uint8)
    image = Image.fromarray(rgb, "RGB")
    draw = ImageDraw.Draw(image, "RGBA")
    if kind in ("limestone","white_stone","concrete","dark_stone"):
        for y in range(0,SIZE,128):
            draw.line((0,y,SIZE,y), fill=(25,28,29,22), width=2)
            draw.line((0,y+2,SIZE,y+2), fill=(255,255,255,18), width=1)
        for x in range(0,SIZE,128):
            draw.line((x,0,x,SIZE), fill=(30,30,28,17), width=1)
    elif kind in ("terracotta","wood","metal"):
        for x in range(0,SIZE,64):
            draw.line((x,0,x,SIZE), fill=(18,18,18,24), width=2)
            draw.line((x+3,0,x+3,SIZE), fill=(255,255,255,18), width=1)
    elif kind == "glass":
        for x in range(36,SIZE,128):
            draw.line((x,0,x+28,SIZE), fill=(190,220,235,28), width=7)
            draw.line((x+30,0,x+58,SIZE), fill=(5,18,30,28), width=2)
    height = np.asarray(image.convert("L").filter(ImageFilter.GaussianBlur(1.1)),dtype=np.float32)
    dx = np.gradient(height,axis=1)*1.7
    dy = np.gradient(height,axis=0)*1.7
    normal = np.zeros((SIZE,SIZE,3),dtype=np.uint8)
    normal[:,:,0] = np.clip(128-dx,0,255).astype(np.uint8)
    normal[:,:,1] = np.clip(128-dy,0,255).astype(np.uint8)
    normal[:,:,2] = 252
    mr = np.zeros((SIZE,SIZE,3),dtype=np.uint8)
    mr[:,:,0]=255; mr[:,:,1]=int(roughness*255); mr[:,:,2]=int(metal*255)
    return image, Image.fromarray(normal,"RGB"), Image.fromarray(mr,"RGB"), roughness, metal

MATERIALS = {}
def material(kind, color=None, roughness=None, metal=None, alpha=1.0, emissive=None):
    key=(kind,tuple(color) if color is not None else None,roughness,metal,alpha,tuple(emissive) if emissive is not None else None)
    if key in MATERIALS: return MATERIALS[key]
    if color is None:
        base,normal,mr,r0,m0=texture_set(kind,800+len(MATERIALS)*17)
        pbr=trimesh.visual.material.PBRMaterial(
            name=kind,baseColorFactor=[255,255,255,255],
            baseColorTexture=base,normalTexture=normal,
            metallicRoughnessTexture=mr,metallicFactor=m0,
            roughnessFactor=r0,doubleSided=True)
    else:
        rgba=list(color)+[int(alpha*255)]
        pbr=trimesh.visual.material.PBRMaterial(
            name=kind,baseColorFactor=rgba,
            metallicFactor=0.0 if metal is None else metal,
            roughnessFactor=.8 if roughness is None else roughness,
            alphaMode="BLEND" if alpha<.999 else "OPAQUE",
            doubleSided=True,emissiveFactor=list(emissive) if emissive else None)
    MATERIALS[key]=pbr
    return pbr

class Builder:
    def __init__(self,name):
        self.name=name
        self.boxes=defaultdict(list)
        self.planes=defaultdict(lambda:{"v":[],"f":[],"uv":[]})

    def box(self,center,size,mat):
        if min(size)<=0: return
        mesh=trimesh.creation.box(extents=size)
        mesh.apply_translation(center)
        self.boxes[mat].append(mesh)

    def panel(self,side,u0,u1,y0,y1,mat,offset=.015,repeat=3.0):
        if u1<=u0 or y1<=y0: return
        if side=="front":
            z=-self.depth/2-offset
            verts=[(u0,y0,z),(u1,y0,z),(u1,y1,z),(u0,y1,z)]
        elif side=="back":
            z=self.depth/2+offset
            verts=[(u1,y0,z),(u0,y0,z),(u0,y1,z),(u1,y1,z)]
        elif side=="left":
            x=-self.width/2-offset
            verts=[(x,y0,u1),(x,y0,u0),(x,y1,u0),(x,y1,u1)]
        else:
            x=self.width/2+offset
            verts=[(x,y0,u0),(x,y0,u1),(x,y1,u1),(x,y1,u0)]
        uv=[(0,0),((u1-u0)/repeat,0),((u1-u0)/repeat,(y1-y0)/repeat),(0,(y1-y0)/repeat)]
        group=self.planes[mat]; start=len(group["v"])
        group["v"].extend(verts); group["uv"].extend(uv)
        group["f"].extend([(start,start+1,start+2),(start,start+2,start+3)])

    def facade_box(self,side,u,y,w,h,depth,mat,offset):
        if side in ("front","back"):
            z=(-self.depth/2 if side=="front" else self.depth/2)
            z += (-1 if side=="front" else 1)*(offset+depth/2)
            self.box((u,y,z),(w,h,depth),mat)
        else:
            x=(-self.width/2 if side=="left" else self.width/2)
            x += (-1 if side=="left" else 1)*(offset+depth/2)
            self.box((x,y,u),(depth,h,w),mat)

    def window(self,side,u,y,w,h,frame_mat,glass_mat,balcony=False,planters=False):
        # Glass is recessed behind the outer facade plane; perimeter frame is modelled separately.
        self.facade_box(side,u,y,w*.91,h*.90,.12,glass_mat,-.24)
        f=.13 if w>2.7 else .10
        self.facade_box(side,u-w/2-f/2,y,f,h+.26,.20,frame_mat,.12)
        self.facade_box(side,u+w/2+f/2,y,f,h+.26,.20,frame_mat,.12)
        self.facade_box(side,u,y-h/2-f/2,w+.26,f,.20,frame_mat,.12)
        self.facade_box(side,u,y+h/2+f/2,w+.26,f,.20,frame_mat,.12)
        if w>2.0:
            self.facade_box(side,u,y,w*.035,h*.88,.10,frame_mat,-.12)
        self.facade_box(side,u,y,w*.92,.055,.10,frame_mat,-.11)
        if balcony:
            if side=="front":
                self.box((u,y-h/2-.13,-self.depth/2-.82),(w*1.16,.24,1.55),"concrete_edge")
                rail_y=y-h/2+.55
                self.facade_box("front",u,rail_y,w*1.08,.92,.075,"glass_rail",1.57)
                self.facade_box("front",u,rail_y+.48,w*1.12,.065,.12,frame_mat,1.63)
                for edge in (-.5,.5):
                    self.facade_box("front",u+edge*w*1.08,rail_y,.075,.98,.12,frame_mat,1.60)
                if planters:
                    for edge in (-.36,.36):
                        self.facade_box("front",u+w*edge,rail_y-.30,.48,.32,.50,"planter",1.78)
                        self.facade_box("front",u+w*edge,rail_y+.03,.30,.42,.30,"plant",1.82)
            elif side=="back":
                self.box((u,y-h/2-.13,self.depth/2+.82),(w*1.16,.24,1.55),"concrete_edge")
                rail_y=y-h/2+.55
                self.facade_box("back",u,rail_y,w*1.08,.92,.075,"glass_rail",1.57)
                self.facade_box("back",u,rail_y+.48,w*1.12,.065,.12,frame_mat,1.63)
            else:
                sx=-1 if side=="left" else 1
                self.box((sx*(self.width/2+.82),y-h/2-.13,u),(1.55,.24,w*1.16),"concrete_edge")
                self.facade_box(side,u,y-h/2+.55,w*1.08,.92,.075,"glass_rail",1.57)
                self.facade_box(side,u,y-h/2+1.03,w*1.12,.065,.12,frame_mat,1.63)

    def facade(self,side,floor_count,floor_h,style):
        horizontal=self.width if side in ("front","back") else self.depth
        bays=3 if side in ("front","back") else 2
        margin=1.0; usable=horizontal-margin*2; bay=usable/bays
        stone=style["wall"]; glass=style["glass"]; frame=style["frame"]
        ground_h=4.15
        # Ground floor glazing and shop/lobby bays.
        for i in range(bays):
            u0=-horizontal/2+margin+i*bay; u=u0+bay/2; ww=bay*.77
            self.panel(side,u0,u0+bay,.35,ground_h,stone,offset=.02)
            self.window(side,u,2.35,ww,2.95,frame,glass,False)
        for fl in range(1,floor_count):
            ybase=ground_h+(fl-1)*floor_h
            ylo=ybase+.55; yhi=ybase+floor_h-.35
            center_y=(ylo+yhi)/2; window_h=yhi-ylo
            self.panel(side,-horizontal/2+margin,horizontal/2-margin,ybase+.10,ybase+.52,stone,offset=.025)
            self.panel(side,-horizontal/2+margin,horizontal/2-margin,ybase+floor_h-.38,ybase+floor_h-.10,stone,offset=.025)
            for i in range(bays):
                u0=-horizontal/2+margin+i*bay; u=u0+bay/2
                ww=bay*(.70 if style.get("glass_tower") else .62)
                self.panel(side,u0,u-ww/2,ylo,yhi,stone,offset=.025)
                self.panel(side,u+ww/2,u0+bay,ylo,yhi,stone,offset=.025)
                balcony=bool(style["balconies"] and side in ("front","back") and fl>=2 and ((fl+i)%2==0))
                self.window(side,u,center_y,ww,window_h,frame,glass,balcony,planters=(fl%3==0))
                if style.get("vertical_fins"):
                    fin_u=u0+bay-.20
                    self.facade_box(side,fin_u,center_y,.15,window_h+.75,.42,"metal_fin",.28)
                if style.get("horizontal_louvers") and fl%2==0:
                    for k in range(3):
                        self.facade_box(side,u,yhi+.11+k*.13,ww+.22,.045,.55,"metal_fin",.36)

    def build(self,spec):
        self.width=spec["width"]; self.depth=spec["depth"]; floors=spec["floors"]
        fh=spec.get("floor_h",3.35); self.height=4.15+max(0,floors-1)*fh
        style=spec["style"]
        self.box((0,self.height/2,0),(self.width-1.2,self.height-.4,self.depth-1.2),"interior_core")
        self.box((0,.22,0),(self.width+.45,.44,self.depth+.45),"concrete_edge")
        for fl in range(1,floors):
            y=4.05+(fl-1)*fh
            self.box((0,y,0),(self.width+.35,.22,self.depth+.35),"concrete_edge")
        for sx in (-1,1):
            for sz in (-1,1):
                self.box((sx*(self.width/2-.34),self.height/2,sz*(self.depth/2-.34)),(.68,self.height,.68),"stone_column")
        for side in ("front","back","left","right"):
            self.facade(side,floors,fh,style)
        # Real entrance canopy, posts, roof crown, parapet and rooftop mechanical plant.
        for side in ("front","back"):
            z=-self.depth/2-1.05 if side=="front" else self.depth/2+1.05
            self.box((0,4.18,z),(self.width*.56,.22,2.25),"concrete_edge")
            for x in (-self.width*.25,self.width*.25):
                self.box((x,2.0,z),(.34,3.85,.34),"stone_column")
        self.box((0,self.height+.16,0),(self.width+.8,.32,self.depth+.8),"roof_concrete")
        self.box((0,self.height+1.0,0),(self.width*.32,1.55,self.depth*.30),"roof_penthouse")
        for x in (-self.width*.32,0,self.width*.32):
            for z in (-self.depth*.28,self.depth*.28):
                self.box((x,self.height+.65,z),(2.0,.72,1.5),"hvac")
        for x in (-self.width/2,self.width/2):
            self.box((x,self.height+.66,0),(.26,.98,self.depth+.5),"metal_fin")
        for z in (-self.depth/2,self.depth/2):
            self.box((0,self.height+.66,z),(self.width+.5,.98,.26),"metal_fin")
        if style.get("vertical_fins"):
            for i in range(6):
                x=-self.width*.42+i*self.width*.168
                self.box((x,self.height*.58,-self.depth/2-.30),(.16,self.height*.78,.45),"metal_fin")
        if style.get("crown"):
            self.box((0,self.height+1.7,0),(self.width*.55,.34,self.depth*.55),"metal_fin")
        for fl in range(floors):
            y=1.0 if fl==0 else 4.45+(fl-1)*fh
            self.box((0,y,-self.depth/2+.65),(self.width*.58,.12,.38),"interior_light")
        for x in (-self.width*.34,self.width*.34):
            self.box((x,.55,-self.depth/2-1.8),(2.4,.85,1.1),"planter")
            for j in range(3):
                self.box((x+(j-1)*.32,1.22,-self.depth/2-1.8),(.42,.9,.42),"plant")
        return self.finish()

    def finish(self):
        scene=trimesh.Scene()
        mats={
          "concrete_edge":material("concrete_edge",[168,166,158],.86),
          "roof_concrete":material("roof_concrete",[120,127,131],.9),
          "stone_column":material("stone_column",[203,191,169],.78),
          "metal_fin":material("metal_fin",[93,112,126],.34,.72),
          "glass_rail":material("glass_rail",[102,163,187],.16,.12,.48),
          "frame":material("frame",[55,67,76],.3,.75),
          "bronze":material("bronze",[132,103,69],.32,.7),
          "interior_core":material("interior_core",[44,50,54],.95),
          "roof_penthouse":material("roof_penthouse",[190,187,178],.9),
          "hvac":material("hvac",[112,121,126],.72),
          "interior_light":material("interior_light",[255,197,125],.65,0,1,[.5,.22,.06]),
          "planter":material("planter",[88,75,61],.9),
          "plant":material("plant",[52,111,66],.92),
          "metal":material("metal",[134,145,153],.3,.78),
        }
        for key,meshes in self.boxes.items():
            if not meshes: continue
            merged=trimesh.util.concatenate(meshes)
            merged.visual=trimesh.visual.texture.TextureVisuals(material=mats.get(key,material(key)))
            scene.add_geometry(merged,geom_name=key,node_name=key)
        for key,group in self.planes.items():
            if not group["v"]: continue
            mesh=trimesh.Trimesh(vertices=np.asarray(group["v"],dtype=float),
                faces=np.asarray(group["f"],dtype=np.int64),process=False)
            mesh.visual=trimesh.visual.texture.TextureVisuals(
                uv=np.asarray(group["uv"],dtype=float),material=mats.get(key,material(key)))
            scene.add_geometry(mesh,geom_name=key+"_textured_panels",node_name=key+"_textured_panels")
        scene.metadata["name"]=self.name
        scene.metadata["generator"]="QIROL SHAHAR geometry-first architecture v2"
        return scene

SPECS={
 "modern_apartment_building.glb":dict(width=21.5,depth=18.0,floors=15,style=dict(wall="limestone",glass="glass",frame="bronze",balconies=True)),
 "apartment_tower_block.glb":dict(width=18.5,depth=16.5,floors=22,style=dict(wall="glass",glass="glass",frame="metal",balconies=False,vertical_fins=True,horizontal_louvers=True,glass_tower=True,crown=True)),
 "modern_villa_apartment.glb":dict(width=20.0,depth=17.0,floors=11,style=dict(wall="terracotta",glass="glass",frame="bronze",balconies=True,vertical_fins=True,horizontal_louvers=True)),
 "modern_office_building.glb":dict(width=19.5,depth=17.5,floors=18,style=dict(wall="glass",glass="glass",frame="metal",balconies=False,vertical_fins=True,horizontal_louvers=True,glass_tower=True,crown=True)),
 "modern_commercial_building.glb":dict(width=22.0,depth=18.5,floors=9,style=dict(wall="white_stone",glass="glass",frame="bronze",balconies=False,vertical_fins=True)),
 "modern_shopping_mall.glb":dict(width=23.5,depth=21.0,floors=4,floor_h=4.6,style=dict(wall="white_stone",glass="glass",frame="metal",balconies=False,vertical_fins=True)),
 "modern_university_building.glb":dict(width=23.0,depth=20.0,floors=8,style=dict(wall="limestone",glass="glass",frame="bronze",balconies=False,horizontal_louvers=True)),
 "modern_police_station.glb":dict(width=21.0,depth=17.5,floors=6,style=dict(wall="white_stone",glass="glass",frame="metal",balconies=False,horizontal_louvers=True)),
 "modern_multiplex_cinema.glb":dict(width=23.0,depth=18.5,floors=4,floor_h=4.2,style=dict(wall="dark_stone",glass="glass",frame="metal",balconies=False,vertical_fins=True)),
 "large_city_hospital.glb":dict(width=23.5,depth=20.5,floors=10,style=dict(wall="white_stone",glass="glass",frame="metal",balconies=False,horizontal_louvers=True)),
 "modern_gas_station.glb":dict(width=24.5,depth=21.5,floors=2,floor_h=3.0,style=dict(wall="white_stone",glass="glass",frame="metal",balconies=False)),
}

def main():
    report=[]
    for filename,spec in SPECS.items():
        builder=Builder(filename)
        scene=builder.build(spec)
        path=OUT/filename
        path.write_bytes(scene.export(file_type="glb"))
        check=trimesh.load(path,force="scene")
        geom_count=len(check.geometry)
        face_count=sum(len(g.faces) for g in check.geometry.values() if hasattr(g,"faces"))
        bounds=check.bounds
        dims=(bounds[1]-bounds[0]).round(2).tolist()
        if geom_count<8 or face_count<1500:
            raise RuntimeError(f"{filename}: expected detailed 3D geometry, got {geom_count} mesh groups / {face_count} faces")
        item={"file":filename,"bytes":path.stat().st_size,"mesh_groups":geom_count,"faces":face_count,"dimensions":dims}
        report.append(item)
        print("BUILT",json.dumps(item))
    (OUT/"GEOMETRY-REPORT.json").write_text(json.dumps(report,indent=2))
    (OUT/"GEOMETRY-README.md").write_text(
      "# QIROL SHAHAR geometry-first architecture v2\n\n"
      "These 11 building GLBs are generated from actual 3D mesh geometry, not facade pictures wrapped on boxes.\n"
      "Each model has separately modelled window openings and deep reveals, glass panes, frames, floor slabs, columns,\n"
      "and where appropriate projecting balcony slabs, glass rails, vertical fins, canopies and roof equipment.\n"
      "Tileable procedural PBR maps are used only for material surface finish.\n\n"
      "Generated by tools/build_geometry_models.py using trimesh and Pillow. Coordinates use Y-up.\n")
    print("SUCCESS: all 11 geometry-first building models exported and reloaded.")

if __name__=="__main__":
    main()
