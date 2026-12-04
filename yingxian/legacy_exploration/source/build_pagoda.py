"""Yingxian Pagoda: reference-informed, explicitly approximate digital reconstruction.
Run with Blender 4.5: blender -b --python-exit-code 1 --python build_pagoda.py
Optional script arguments after -- : --render / --render-only / --quick
No external Python packages; numpy ships with Blender.
"""
import bpy, math, json, sys, random, argparse
from pathlib import Path
from mathutils import Vector, Matrix
import numpy as np

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(Path(__file__).parent))
from roof_builder import build_roof
random.seed(1056)
P=math.pi; T=math.tan(P/8)
LEVELS=[4.4,19.8,30.6,40.4,49.6]
SIDES=[9.553,9.148,8.800,8.439,8.004]
APS=[s/(2*T) for s in SIDES]
INNER=[6.05,5.80,5.55,5.30,5.05]
TOPS=[14.2,23.1,33.8,43.5,52.9]
DARK=[17.9,28.8,38.6,47.8]
EAVES=[15.7,26.1,36.7,46.4,55.9]
R_EAVES=[15.6,14.6,13.8,13.0,12.3]
RISES=[3.6,3.8,3.4,3.0,5.8]
WALK=[15.4,12.6,12.15,11.7,11.2]
OUT=ROOT/'godot'/'assets'; TEX=OUT/'textures'
for d in [OUT,TEX,ROOT/'renders']: d.mkdir(parents=True,exist_ok=True)

class Geo:
    def __init__(self,name,mat,coll):
        self.name=name; self.mat=mat; self.coll=coll; self.v=[];self.f=[];self.uv=[];self.smooth=[]
    def poly(self,verts,faces,uv=None,smooth=False):
        n=len(self.v);self.v.extend(verts)
        for f in faces:
            self.f.append(tuple(n+i for i in f));self.smooth.append(smooth)
            self.uv.append([(verts[i][0]*.34,verts[i][2]*.34+verts[i][1]*.11) for i in f] if uv is None else [uv[i] for i in f])
    def box(self,c,s,angle=0):
        x,y,z=c; a,b,h=(q/2 for q in s); co,si=math.cos(angle),math.sin(angle)
        vv=[(x+u*co-v*si,y+u*si+v*co,z+w) for u,v,w in [(-a,-b,-h),(a,-b,-h),(a,b,-h),(-a,b,-h),(-a,-b,h),(a,-b,h),(a,b,h),(-a,b,h)]]
        ff=[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
        n=len(self.v);self.v.extend(vv)
        for f in ff:
            self.f.append(tuple(n+i for i in f));self.smooth.append(False)
            q=[Vector(vv[i]) for i in f]; w=(q[1]-q[0]).length; h2=(q[3]-q[0]).length
            self.uv.append([(0,0),(w/2,0),(w/2,h2/3),(0,h2/3)])
    def beam(self,a,b,w=.2,h=None):
        h=w if h is None else h;a,b=Vector(a),Vector(b); mid=(a+b)/2; z=(b-a).normalized()
        q=z.to_track_quat('Z','Y');vv=[]
        for u,v,t in [(-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),(-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)]:
            vv.append(tuple(mid+q@Vector((u*w/2,v*h/2,t*(b-a).length/2))))
        self.poly(vv,[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)])
    def cyl(self,c,r,h,n=16,r2=None):
        r2=r if r2 is None else r2;x,y,z=c
        vv=[(x+rr*math.cos(2*P*i/n),y+rr*math.sin(2*P*i/n),z+zz) for rr,zz in [(r,-h/2),(r2,h/2)] for i in range(n)]
        uv=[(i/n*2,j*h/3) for j in range(2) for i in range(n)]
        self.poly(vv,[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)],uv,True)
        self.poly(vv,[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))],uv)
    def finish(self):
        if not self.v:return None
        me=bpy.data.meshes.new(self.name);me.from_pydata(self.v,[],self.f);me.update()
        ob=bpy.data.objects.new(self.name,me);self.coll.objects.link(ob)
        me.materials.append(self.mat)
        uv=me.uv_layers.new(name='UVMap')
        for p,coords,s in zip(me.polygons,self.uv,self.smooth):
            p.use_smooth=s
            for idx,co in zip(p.loop_indices,coords):uv.data[idx].uv=co
        return ob

def collection(name,parent=None):
    c=bpy.data.collections.new(name);(parent or bpy.context.scene.collection).children.link(c);return c

def material(name,color,rough=.78,metal=0,tex=None):
    m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True;m.use_backface_culling=True
    bs=m.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=(*color,1);bs.inputs['Roughness'].default_value=rough;bs.inputs['Metallic'].default_value=metal
    if tex:
        nt=m.node_tree;im=nt.nodes.new('ShaderNodeTexImage');im.image=bpy.data.images.load(str(tex),check_existing=True);nt.links.new(im.outputs['Color'],bs.inputs['Base Color'])
    return m

def make_texture(name,base,kind):
    w,h=512,1024; rng=np.random.default_rng(1056+len(name));x=np.arange(w)[None,:]/w;y=np.arange(h)[:,None]/h
    if kind=='wood':
        warp=x+.012*np.sin(y*P*8)+.005*np.sin(y*P*31+x*13)
        v=.84+.09*np.sin(warp*P*135)+.055*np.sin(warp*P*330)+.025*np.sin(warp*P*731)
        v+=rng.normal(0,.025,(h,w));v-=.10*(np.sin(warp*P*63)>.98)
    else:
        v=.86+.05*np.sin(x*80+y*130)+.035*np.sin(x*230-y*80)+rng.normal(0,.025,(h,w))
    rgba=np.ones((h,w,4),dtype=np.float32);rgba[:,:,:3]=np.clip(v[:,:,None]*np.array(base)[None,None,:],0,1)
    img=bpy.data.images.new(name,width=w,height=h);img.pixels.foreach_set(rgba.ravel());img.filepath_raw=str(TEX/(name+'.png'));img.file_format='PNG';img.save();return TEX/(name+'.png')

def octverts(a,z):
    return [(a/math.cos(P/8)*math.cos(P/8+k*P/4),a/math.cos(P/8)*math.sin(P/8+k*P/4),z) for k in range(8)]

def slab(name,a,z,thick,mat,col,hole=False,inner=0):
    g=Geo(name,mat,col);bot=octverts(a,z-thick);top=octverts(a,z)
    if inner>0:
        vv=bot+top+octverts(inner,z-thick)+octverts(inner,z)
        ff=[]
        for i in range(8):
            j=(i+1)%8;ff.extend([(i,j,8+j,8+i),(8+i,8+j,24+j,24+i),(16+j,16+i,24+i,24+j),(j,i,16+i,16+j)])
    else:
        vv=bot+top;ff=[tuple(range(7,-1,-1)),tuple(range(8,16))]+[(i,(i+1)%8,(i+1)%8+8,i+8) for i in range(8)]
    g.poly(vv,ff);ob=g.finish()
    if hole:
        bpy.ops.mesh.primitive_cube_add(size=1,location=(-8.05,.1,z));cut=bpy.context.object;cut.name='temporary_stair_opening';cut.dimensions=(4.5,10.0,thick+3);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
        mod=ob.modifiers.new('Stairwell digital reconstruction','BOOLEAN');mod.operation='DIFFERENCE';mod.solver='EXACT';mod.object=cut
        bpy.context.view_layer.objects.active=ob;bpy.ops.object.modifier_apply(modifier=mod.name);bpy.data.objects.remove(cut,do_unlink=True)
    return ob

def collider_copy(ob,col):
    du=bpy.data.objects.new(ob.name+'-colonly',ob.data.copy());col.objects.link(du);du.hide_render=True;du.display_type='WIRE';return du

def ring(g,a,z,w=.3,h=.4):
    vv=octverts(a,z)
    for i in range(8):g.beam(vv[i],vv[(i+1)%8],w,h)

def column_points(a,three=True):
    vv=octverts(a,0);out=[]
    for i in range(8):
        q=Vector(vv[i]);r=Vector(vv[(i+1)%8]);theta=(i+1)*P/4
        for f in ([0,1/3,2/3] if three else [0]):out.append((tuple(q.lerp(r,f)),theta))
    return out

def gong(g,center,width,depth,h,angle):
    # Bow-shaped bracket arm with tapered tips and a deep central bearing.
    profile=[(-width/2,h*.35),(-width*.43,h*.52),(-width*.32,h*.15),(-width*.12,-h*.14),(width*.12,-h*.14),(width*.32,h*.15),(width*.43,h*.52),(width/2,h*.35),(width*.43,-h*.1),(width*.23,-h*.48),(-width*.23,-h*.48),(-width*.43,-h*.1)]
    co,si=math.cos(angle),math.sin(angle);x,y,z=center;n=len(profile)
    vv=[(x+u*co-v*si,y+u*si+v*co,z+w) for v in [-depth/2,depth/2] for u,w in profile]
    ff=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    g.poly(vv,ff)

def dougong(g,trim,xy,base,theta,scale=1,courses=4):
    x,y=xy;normal=Vector((math.cos(theta),math.sin(theta),0));tan=theta+P/2
    for j in range(courses):
        z=base+j*.36*scale;c=Vector((x,y,z))+normal*j*.21*scale
        gong(g,tuple(c),(1.2+j*.42)*scale,.30*scale,.40*scale,tan)
        gong(g,tuple(c),(1.0+j*.36)*scale,.26*scale,.34*scale,theta)
        for k in [-1,1]:
            off=Vector((math.cos(tan),math.sin(tan),0))*k*(.35+j*.14)*scale
            trim.box(tuple(c+off+Vector((0,0,.23*scale))),(.30*scale,.30*scale,.21*scale),theta)
    # sloping ang arms tie the bracket cluster back into the frame
    a=Vector((x,y,base+.1));b=a+normal*1.6*scale+Vector((0,0,.95*scale));g.beam(a,b,.19*scale,.30*scale)

def rail(g,post,a,z,omit_south=False):
    vv=octverts(a,z)
    for i in range(8):
        p=Vector(vv[i]);q=Vector(vv[(i+1)%8]);length=(q-p).length;steps=max(3,int(length/1.1));theta=math.atan2((q-p).y,(q-p).x)
        for j in range(steps+1):
            loc=p.lerp(q,j/steps);post.box((loc.x,loc.y,z+.55),(.15,.15,1.1),theta)
            post.box((loc.x,loc.y,z+1.12),(.23,.23,.10),theta)
        for h in [.20,.92,1.07]:g.beam(p+Vector((0,0,h)),q+Vector((0,0,h)),.11,.13)
        for j in range(steps):
            aa=p.lerp(q,(j+.18)/steps);bb=p.lerp(q,(j+.82)/steps)
            g.beam(aa+Vector((0,0,.3)),bb+Vector((0,0,.82)),.075)
            g.beam(aa+Vector((0,0,.82)),bb+Vector((0,0,.3)),.075)

def ellipsoid(name,c,s,mat,col,segments=24,rings=12):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments,ring_count=rings,location=c);o=bpy.context.object;o.name=name;o.scale=s
    for cc in list(o.users_collection):cc.objects.unlink(o)
    col.objects.link(o);o.data.materials.append(mat)
    for p in o.data.polygons:p.use_smooth=True
    return o

def buddha(z,scale,col,mats,name):
    # Sculptural massing; explicitly documented as interpretation, not scanned statuary.
    s=scale
    g=Geo(name+'_lotus_plinth',mats['stone'],col);g.cyl((0,0,z+.25*s),2.05*s,.50*s,32);g.cyl((0,0,z+.66*s),1.8*s,.36*s,32);g.finish()
    for i in range(16):
        a=i*2*P/16;ellipsoid(name+'_lotus_petal',(1.7*s*math.cos(a),1.7*s*math.sin(a),z+.7*s),(.37*s,.25*s,.30*s),mats['gold'],col,12,8)
    ellipsoid(name+'_crossed_knees',(0,-.30*s,z+1.20*s),(1.62*s,.84*s,.58*s),mats['robe'],col)
    ellipsoid(name+'_robe_body',(0,.10*s,z+2.30*s),(1.0*s,.64*s,1.55*s),mats['robe'],col)
    ellipsoid(name+'_neck',(0,-.02*s,z+3.62*s),(.32*s,.31*s,.35*s),mats['gold'],col)
    ellipsoid(name+'_face',(0,-.04*s,z+4.20*s),(.57*s,.51*s,.73*s),mats['gold'],col)
    ellipsoid(name+'_hair',(0,.04*s,z+4.64*s),(.57*s,.49*s,.41*s),mats['hair'],col)
    ellipsoid(name+'_ushnisha',(0,.04*s,z+5.00*s),(.26*s,.24*s,.22*s),mats['hair'],col)
    for sign in [-1,1]:
        ellipsoid(name+'_ear',(sign*.55*s,-.01*s,z+4.11*s),(.13*s,.18*s,.35*s),mats['gold'],col)
        arm=ellipsoid(name+'_sleeve',(sign*.86*s,-.08*s,z+2.43*s),(.38*s,.45*s,.98*s),mats['robe'],col);arm.rotation_euler.y=sign*.25
        ellipsoid(name+'_hand',(sign*.42*s,-.62*s,z+1.75*s),(.38*s,.22*s,.16*s),mats['gold'],col)
    ellipsoid(name+'_nose',(0,-.53*s,z+4.16*s),(.10*s,.14*s,.16*s),mats['gold'],col,12,8)
    face=Geo(name+'_facial_details',mats['hair'],col)
    for sign in [-1,1]:face.beam((sign*.12*s,-.515*s,z+4.35*s),(sign*.35*s,-.49*s,z+4.34*s),.035*s,.028*s)
    face.beam((-.16*s,-.52*s,z+3.99*s),(.16*s,-.52*s,z+3.99*s),.028*s,.022*s);face.finish()

def stairs(z0,z1,col,mats,idx):
    x1,x2=-9.0,-7.0;y0,y1=-4.2,4.2;width=1.45;mid=(z0+z1)/2
    g=Geo(f'stairs_{idx}_timber',mats['wood'],col);r=Geo(f'stairs_{idx}_handrail',mats['trim'],col);cg=Geo(f'stairs_{idx}_ramp-colonly',mats['wood'],col)
    for x,ya,yb,za,zb in [(x1,y0,y1,z0,mid),(x2,y1,y0,mid,z1)]:
        n=math.ceil((zb-za)/.23);dy=(yb-ya)/n;dz=(zb-za)/n
        for j in range(n):g.box((x,ya+dy*(j+.5),za+dz*(j+1)-.065),(width,abs(dy)+.03,.13))
        for dx in [-width/2,width/2]:
            g.beam((x+dx,ya,za-.1),(x+dx,yb,zb-.1),.18,.27)
            r.beam((x+dx,ya,za+1),(x+dx,yb,zb+1),.09,.1)
            for k in range(7):
                t=k/6;r.box((x+dx,ya+(yb-ya)*t,za+(zb-za)*t+.48),(.09,.09,1.02))
        vv=[(x-width/2,ya,za-.04),(x+width/2,ya,za-.04),(x+width/2,yb,zb+.18),(x-width/2,yb,zb+.18)]
        cg.poly(vv,[(0,1,2,3)] if yb>ya else [(3,2,1,0)])
    g.box((-8.0,5.0,mid-.12),(3.5,1.65,.24));cg.poly([(-9.75,4.175,mid),(-6.25,4.175,mid),(-6.25,5.825,mid),(-9.75,5.825,mid)],[(0,1,2,3)])
    g.box((-8.0,-4.75,z1-.12),(3.5,1.3,.24));cg.poly([(-9.75,-5.4,z1),(-6.25,-5.4,z1),(-6.25,-4.1,z1),(-9.75,-4.1,z1)],[(0,1,2,3)])
    for x in [-9.78,-6.22]:r.beam((x,4.2,mid+1),(x,5.80,mid+1),.10)
    r.beam((-9.78,5.80,mid+1),(-6.22,5.80,mid+1),.10)
    g.finish();collider_copy(r.finish(),bpy.data.collections['90_Collision_proxies']);o=cg.finish();o.hide_render=True

def text_object(body,name,location,size,mat,col):
    cu=bpy.data.curves.new(name,'FONT');cu.body=body;cu.align_x='CENTER';cu.align_y='CENTER';cu.size=size;cu.extrude=.008;cu.space_character=1.18
    fontpaths=['/System/Library/Fonts/STHeiti Medium.ttc','/System/Library/Fonts/PingFang.ttc','/System/Library/Fonts/Supplemental/Songti.ttc']
    for fp in fontpaths:
        if Path(fp).exists():
            try:cu.font=bpy.data.fonts.load(fp);break
            except:pass
    ob=bpy.data.objects.new(name,cu);col.objects.link(ob);ob.location=location;ob.rotation_euler=(P/2,0,0);cu.materials.append(mat)
    bpy.context.view_layer.objects.active=ob;ob.select_set(True);bpy.ops.object.convert(target='MESH');ob.select_set(False)

def build():
    bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
    for c in list(bpy.data.collections):
        if c.name!='Collection':bpy.data.collections.remove(c)
    base=collection('00_Courtyard_and_plinth');physics=collection('90_Collision_proxies');mat={}
    palettes={'wood':(.40,.29,.20),'trim':(.46,.34,.23),'red':(.40,.22,.16),'tile':(.31,.33,.32),'tile_alt':(.38,.39,.36),'stone':(.47,.44,.38),'wall':(.51,.29,.19),'floor':(.40,.31,.22)}
    for key,c in palettes.items():mat[key]=material(key,c,tex=make_texture(key,c,'wood' if key in ['wood','trim','red','floor'] else 'stone'))
    mat['gold']=material('aged_ochre_gold',(.48,.30,.11),.68,.15);mat['robe']=material('statue_ochre',(.37,.18,.07),.86);mat['hair']=material('statue_dark',(.045,.047,.042),.91)
    mat['ground']=material('courtyard_sandstone',(.40,.37,.31),.94);mat['gravel']=material('soft_grey_gravel',(.28,.29,.26),.96);mat['iron']=material('oxidized_tasha',(.12,.105,.083),.62,.4)
    ground=Geo('courtyard_ground',mat['ground'],base);ground.box((0,0,-.17),(100,100,.3));collider_copy(ground.finish(),physics)
    pavers=Geo('courtyard_paving',mat['stone'],base)
    for y in range(-23,24):
        for x in range(-23,24):
            if abs(x)<11 and abs(y)<11:continue
            # continuous paving, avoiding artificial missing-tile patches
            pavers.box((x*1.7+(y%2)*.85,y*1.7,-.005),(1.68,1.68,.07))
    pavers.finish()
    lower=Geo('base_lower_square',mat['stone'],base);lower.box((0,0,1.10),(37,37,2.2));collider_copy(lower.finish(),physics)
    for a,z,t in [(18.7,2.35,.20),(17.8,4.2,1.85),(18.0,4.4,.20)]:collider_copy(slab('base_octagonal',a,z,t,mat['stone'],base),physics)
    stairs_base=Geo('base_south_steps',mat['stone'],base);ramp=Geo('base_access_ramp-colonly',mat['stone'],physics)
    for k in range(24):
        y=-27.46+k*.39;h=(k+1)*4.4/24;stairs_base.box((0,y,h/2),(7.6,.41,h))
    stairs_base.finish();ramp.poly([(-3.8,-27.65,0),(3.8,-27.65,0),(3.8,-18.0,4.4),(-3.8,-18.0,4.4)],[(0,1,2,3),(3,2,1,0)]);ramp.finish().hide_render=True
    joints=Geo('base_masonry_joints',mat['gravel'],base)
    for z in [.48,1.05,1.63]:
        for x in [-18.51,18.51]:joints.box((x,0,z),(.025,37,.025))
        for y in [-18.51,18.51]:joints.box((0,y,z),(37,.025,.025))
    joints.finish()
    # Lower surrounding ambulatory and its separate first eave.
    foot=collection('01_Ming1_and_double_eave');g=Geo('col_ming1_ambulatory',mat['red'],foot);br=Geo('brackets_lower_eave',mat['wood'],foot);tr=Geo('bracket_blocks_lower',mat['trim'],foot)
    for pt,theta in column_points(15.13):
        x,y,_=pt;g.cyl((x,y,7.0),.34,5.2,16,.29);dougong(br,tr,(x,y),9.45,theta,.80,3)
    collider_copy(g.finish(),physics);br.finish();tr.finish();build_roof('lower_double_eave',17.6,10.9,10.65,3.5,mat,foot)
    for i,z in enumerate(LEVELS):
        co=foot if i==0 else collection(f'{i*2+1:02d}_Ming{i+1}')
        a=APS[i];inn=INNER[i];top=TOPS[i];floorap=WALK[i]
        floor=slab(f'floor_ming{i+1}',floorap,z,.32,mat['floor'],co,hole=i>0);collider_copy(floor,physics)
        cols=Geo(f'col_ming{i+1}',mat['red'],co);stone=Geo(f'column_bases_ming{i+1}',mat['stone'],co)
        frame=Geo(f'frame_ming{i+1}',mat['wood'],co);trim=Geo(f'frame_trim_ming{i+1}',mat['trim'],co)
        bracket=Geo(f'dougong_ming{i+1}',mat['wood'],co);bucket=Geo(f'dougong_blocks_ming{i+1}',mat['trim'],co)
        for points,r in [(column_points(a),.42 if i==0 else .30),(column_points(inn,False),.48 if i==0 else .34)]:
            for (x,y,_),theta in points:
                cols.cyl((x,y,(z+top)/2),r,top-z,20,r*.91);stone.cyl((x,y,z+.12),r*1.27,.24,16)
                if abs(max(abs(x),abs(y))-a)<1:
                    dougong(bracket,bucket,(x,y),top-.25,theta,1.13 if i==0 else 1.23,4 if i==0 else 6)
        collider_copy(cols.finish(),physics);stone.finish()
        for r in [inn,a]:
            for h in [top-.48,top-.08]:ring(frame,r,h,.34 if i else .44,.46)
            ring(trim,r,z+.20,.25,.26)
        # Radial ties above the head, with all stairs kept in a dedicated shaft.
        for j in range(8):
            th=P/8+j*P/4;v=Vector((math.cos(th),math.sin(th),0))
            if v.x < -.8: continue  # documented stairwell interpretation; keep head clearance
            frame.beam(v*(inn/math.cos(P/8))+Vector((0,0,top+.4)),v*(a/math.cos(P/8))+Vector((0,0,top+.4)),.34,.50)
        # Intermediate bracket sets: one central bay cluster per facade.
        for j in range(8):
            th=j*P/4;dougong(bracket,bucket,(a*math.cos(th),a*math.sin(th)),top-.10,th,.94,4 if i==0 else 5)
        # Simplified horizontal carrier tiers behind the bracket clusters.
        for face in range(8):
            th=face*P/4;cx=(a-.32)*math.cos(th);cy=(a-.32)*math.sin(th)
            if face==4: continue  # interpreted west stairwell clearance
            zz=top+.60
            while zz<EAVES[i]+.30:
                frame.box((cx,cy,zz),(2*(a-.32)*T,.24,.24),th+P/2);zz+=.40
        frame.finish();trim.finish();bracket.finish();bucket.finish()
        if i==0:
            wall=Geo('wall_ming1_ochre',mat['wall'],co)
            for j in range(8):
                th=j*P/4;n=Vector((math.cos(th),math.sin(th),0));tan=Vector((-math.sin(th),math.cos(th),0));length=2*(a-.25)*T
                if j in [2,6]:
                    for s in [-1,1]:
                        c=n*(a-.25)+tan*s*(length/4+1.0);wall.box((c.x,c.y,z+4.0),(length/2-2,.38,8),th+P/2)
                    c=n*(a-.25);wall.box((c.x,c.y,z+8.7),(length,.38,1.4),th+P/2)
                else:
                    c=n*(a-.25);wall.box((c.x,c.y,z+4.8),(length,.38,9.6),th+P/2)
            collider_copy(wall.finish(),physics)
            buddha(z+.05,1.55,co,mat,'statue_ming1')
        else:
            rr=Geo(f'rail_ming{i+1}',mat['wood'],co);pp=Geo(f'rail_posts_ming{i+1}',mat['trim'],co);rail(rr,pp,floorap-.20,z);collider_copy(rr.finish(),physics);collider_copy(pp.finish(),physics)
            # Small inner altar massing; deliberately simpler than the primary image.
            buddha(z+.05,.48 if i<4 else .50,co,mat,f'statue_ming{i+1}')
        build_roof(f'ming{i+1}_roof',R_EAVES[i],(APS[i+1]-.7 if i<4 else .8),EAVES[i],RISES[i],mat,co)
        # Plaque placement and text are modern-photo-inspired, not a complete inventory.
        labels={2:'釋迦塔',3:'天下奇觀',4:'峻極神工'}
        if i in labels:
            pg=Geo(f'plaque_board_ming{i+1}',mat['wood'],co);pg.box((0,-a-.35,top-1.25),(5.0,.22,1.42));pg.finish()
            border=Geo(f'plaque_border_ming{i+1}',mat['gold'],co)
            for xx in [-2.48,2.48]:border.box((xx,-a-.49,top-1.25),(.075,.06,1.42))
            for zz in [top-1.94,top-.56]:border.box((0,-a-.49,zz),(5.0,.06,.075))
            border.finish();text_object(labels[i],f'plaque_text_ming{i+1}',(0,-a-.50,top-1.25),.86 if i==2 else .72,mat['gold'],co)
        if i<4:stairs(z,LEVELS[i+1],co,mat,i+1)
    for i,z in enumerate(DARK):
        co=collection(f'{i*2+2:02d}_An{i+1}_structural_layer');a=APS[i+1]-.05;inn=INNER[i+1];h=LEVELS[i+1]-z
        ob=slab(f'floor_an{i+1}',a+.5,z,.21,mat['floor'],co,hole=True,inner=inn-.2);collider_copy(ob,physics)
        f=Geo(f'frame_an{i+1}_braced',mat['wood'],co)
        for radius in [a,inn]:
            vv=octverts(radius,z)
            for j in range(8):
                p=Vector(vv[j]);q=Vector(vv[(j+1)%8]);f.cyl(tuple(p+Vector((0,0,h/2))),.24,h,12)
                # shaft stays open, allowing stairs through the west bay
                if (p.x+q.x)/2 < -5.8 and abs((p.y+q.y)/2)<5.1:continue
                f.beam(p+Vector((0,0,.2)),q+Vector((0,0,h-.25)),.24,.25)
                f.beam(q+Vector((0,0,.2)),p+Vector((0,0,h-.25)),.24,.25)
            ring(f,radius,z+.14,.3,.28);ring(f,radius,z+h-.15,.3,.35)
        collider_copy(f.finish(),physics)
    # Tall iron finial, stacked discs, lotus and restrained chain stays.
    co=collection('11_Tasha_finial');g=Geo('tasha_iron',mat['iron'],co);gz=61.65
    g.cyl((0,0,gz+.30),.85,.60,32,.56);g.cyl((0,0,64.05),.14,4.2,20,.09)
    for j in range(9):
        r=.79-j*.055;g.cyl((0,0,62.4+j*.33),r,.12,40,r*.96)
    g.cyl((0,0,65.55),.33,.42,24,.15);g.finish()
    ellipsoid('tasha_upper_vase',(0,0,66.13),(.32,.32,.53),mat['iron'],co)
    ellipsoid('tasha_pearl',(0,0,66.81),(.26,.26,.30),mat['gold'],co)
    g=Geo('tasha_tip',mat['iron'],co);g.cyl((0,0,67.18),.13,.26,16,0);g.finish()
    # A few atmospheric courtyard objects; no generic temple compound replication.
    g=Geo('courtyard_low_boundary',mat['stone'],base)
    for sign in [-1,1]:g.box((sign*43,8,.7),(1,70,1.4))
    g.box((0,43,.7),(86,1,1.4));collider_copy(g.finish(),physics)
    for x in [-23,23]:
        gg=Geo('courtyard_stone_lantern',mat['stone'],base);gg.cyl((x,-23,.25),.8,.5,8);gg.cyl((x,-23,1.1),.27,1.3,8);gg.box((x,-23,1.9),(1.0,1.0,.7));gg.cyl((x,-23,2.45),.88,.4,4,.1);gg.finish()
    # Custom properties provide confidence without cluttering the visual scene.
    for obj in bpy.data.objects:
        obj['reconstruction']='reference-informed approximation'
        if obj.name.endswith('-colonly'): obj.display_type='WIRE'
        if obj.name.startswith(('stairs','statue','courtyard')):obj['evidence_status']='interpretive / simplified'
    bpy.context.scene['nominal_total_height_m']=67.31
    bpy.context.scene['source_plan']='2021 Architecture History Journal, Bei-ce single-facade column-head widths'
    bpy.context.scene['notice']='Not a measured conservation model. Stair connections and statuary are interpreted.'
    return mat

def cameras_lights():
    scene=bpy.context.scene;scene.unit_settings.system='METRIC';scene.unit_settings.scale_length=1
    scene.render.engine='CYCLES';scene.cycles.samples=32;scene.cycles.use_denoising=True
    scene.render.resolution_x=1600;scene.render.resolution_y=1600;scene.render.resolution_percentage=100
    scene.world.use_nodes=True;world=scene.world.node_tree;world.nodes.get('Background').inputs[0].default_value=(.55,.66,.78,1);world.nodes.get('Background').inputs[1].default_value=.80
    scene.view_settings.view_transform='AgX'
    lc=collection('99_Lights_and_cameras')
    sun=bpy.data.lights.new('Sun_evening','SUN');sun.energy=3.0;sun.angle=.10;o=bpy.data.objects.new('Sun_evening',sun);lc.objects.link(o);o.rotation_euler=(math.radians(32),math.radians(-24),math.radians(-35))
    area=bpy.data.lights.new('Sky_fill','AREA');area.energy=36000;area.shape='DISK';area.size=45;o=bpy.data.objects.new('Sky_fill',area);lc.objects.link(o);o.location=(-25,-35,40);o.rotation_euler=(Vector((0,0,24))-o.location).to_track_quat('-Z','Y').to_euler()
    # Soft inspection fills approximate bounced light and keep interior evidence legible.
    for i,z in enumerate(LEVELS):
        light=bpy.data.lights.new(f'Interior_bounce_{i+1}','AREA');light.energy=700 if i else 1500;light.shape='DISK';light.size=7;light.color=(1.0,.86,.68)
        lo=bpy.data.objects.new(light.name,light);lc.objects.link(lo);lo.location=(0,-2,z+(2.8 if i else 8.0))
    light=bpy.data.lights.new('Dark_layer_inspection','AREA');light.energy=450;light.size=4;lo=bpy.data.objects.new(light.name,light);lc.objects.link(lo);lo.location=(3,-7,30.25)
    views=[('01_hero',(83,-113,70),(0,0,31),55),('02_front',(0,-130,40),(0,0,32),55),('03_roofs',(65,-75,108),(0,0,34),55),('04_entrance',(6,-34,12),(0,0,16),28),('05_ming2',(0,-8.7,21.6),(0,0,21.8),22),('06_dark_structure',(5.5,-7.2,29.9),(-6,-7.2,29.6),20)]
    for name,pos,target,lens in views:
        ca=bpy.data.cameras.new(name);ca.lens=lens;ca.clip_end=500;ob=bpy.data.objects.new(name,ca);lc.objects.link(ob);ob.location=pos;ob.rotation_euler=(Vector(target)-ob.location).to_track_quat('-Z','Y').to_euler()
    scene.camera=bpy.data.objects['01_hero'];return views

def manifest():
    obsv=[]
    for i,z in enumerate(DARK):obsv.append({'id':f'an{i+1}','name':f'暗{i+1} · 结构观察','position':[0,z+1.1,7.2],'look_at':[0,z+1.0,0]})
    obsv[1].update(position=[-7.8,29.8,-2.6],look_at=[-5.3,29.6,-3.85])
    data={'title':'应县木塔 · 听声借光','units':'meters','coordinates':'Godot Y-up; converted from Blender Z-up','nominal_height':67.31,'floors':[{'id':f'ming{i+1}','name':f'明{i+1}','elevation':z,'radius':WALK[i],'spawn':[0,z+.06,8.2 if i<4 else 8.0],'yaw':0} for i,z in enumerate(LEVELS)],'observations':obsv,'entrance':{'position':[0,.12,36],'look_at':[0,22,0]},'game_anchors':[{'id':'mirror_1','kind':'mirror','position':[-8.0,21.1,5.1],'base_y':19.8,'label':'第一镜架 · 引入斜光'},{'id':'mirror_2','kind':'mirror','position':[-7.8,26.15,-5.45],'base_y':25.2,'label':'第二镜架 · 楼梯平台转光'},{'id':'sound_target','kind':'sounder','position':[-5.30,29.6,-3.4],'label':'目标木响器 · 两快一慢'},{'id':'sound_decoy','kind':'sounder','position':[-5.30,29.6,-4.3],'label':'候选木响器 · 均匀三拍'},{'id':'listen','kind':'listen','position':[-8,21.45,4.6],'label':'听音位置'},{'id':'listen_2','kind':'listen','position':[-6.2,21.45,5.6],'label':'第二听音位置'},{'id':'observe','kind':'observe','position':[-7.8,29.8,-2.6],'label':'暗层光声核对点'}],'evidence_note':'公开资料比例复原。楼梯、精简造像与游戏道具为推演；并非现状测绘。'}
    (OUT/'model_manifest.json').write_text(json.dumps(data,ensure_ascii=False,indent=2))
    params={'nominal_height_m':67.31,'clear_floor_z':LEVELS,'dark_floor_z':DARK,'outer_column_head_face_widths_m':SIDES,'outer_column_apothems_m':APS,'inner_apothems_approx_m':INNER,'eaves_z_approx':EAVES,'eaves_apothems_approx':R_EAVES,'note':'Face widths are sourced; vertical placement, roof curvature and stairs are visual approximations.'}
    (ROOT/'source'/'model_parameters.json').write_text(json.dumps(params,ensure_ascii=False,indent=2))

def export_model():
    bpy.ops.object.select_all(action='DESELECT')
    for ob in bpy.context.scene.objects:
        if ob.type=='MESH':ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT/'pagoda.glb'),export_format='GLB',use_selection=True,export_apply=True,export_yup=True,export_extras=True,export_cameras=False,export_lights=False,export_materials='EXPORT')
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.scene.camera=bpy.data.objects['01_hero']
    # Keep texture paths portable alongside the .blend source.
    bpy.data.orphans_purge(do_recursive=True)
    for image in list(bpy.data.images):
        if image.users==0: bpy.data.images.remove(image)
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'yingxian_pagoda.blend'),compress=True)
    stats={'mesh_objects':sum(o.type=='MESH' for o in bpy.data.objects),'vertices':sum(len(o.data.vertices) for o in bpy.data.objects if o.type=='MESH'),'triangles':sum(sum(len(p.vertices)-2 for p in o.data.polygons) for o in bpy.data.objects if o.type=='MESH'),'height_m':67.31}
    (ROOT/'docs'/'model_stats.json').write_text(json.dumps(stats,indent=2));print('MODEL_STATS',stats,flush=True)

def renders(quick=False):
    scene=bpy.context.scene
    if quick:scene.render.resolution_percentage=50;scene.cycles.samples=12
    for name in ['01_hero','02_front','03_roofs','04_entrance','05_ming2','06_dark_structure']:
        scene.camera=bpy.data.objects[name];scene.render.filepath=str(ROOT/'renders'/(name+'.png'));bpy.ops.render.render(write_still=True)

if __name__=='__main__':
    args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
    if '--render-only' in args:
        bpy.ops.wm.open_mainfile(filepath=str(ROOT/'yingxian_pagoda.blend'));renders('--quick' in args)
    else:
        build();cameras_lights();manifest();export_model()
        if '--render' in args:renders('--quick' in args)
