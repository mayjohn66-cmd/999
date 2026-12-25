"""Bake the design branch's normalized GLBs. Run from project root with NumPy."""
import json
import pathlib
import struct
import subprocess
from math import sin, cos, tau
import numpy as np


def pack(name):
    rat=name=='rat'
    blob=subprocess.check_output(['git','show',f'684e2f1:docs/models/creatures/{name}.glb'])
    n=struct.unpack_from('<I',blob,12)[0]
    j=json.loads(blob[20:20+n])
    buf=bytearray(blob[28+n:])
    prim=j['meshes'][0]['primitives'][0]
    attr=prim['attributes']
    a=j['accessors'][attr['POSITION']]
    offset=j['bufferViews'][a['bufferView']].get('byteOffset',0)+a.get('byteOffset',0)
    p=np.frombuffer(buf,'<f4',a['count']*3,offset).reshape(-1,3).copy()
    x,y,z=p.T

    def add(data,kind,dtype='<f4'):
        data=np.asarray(data,dtype=dtype)
        view=len(j['bufferViews'])
        j['bufferViews'].append(dict(buffer=0,byteOffset=len(buf),byteLength=data.nbytes))
        buf.extend(data.tobytes())
        buf.extend(bytes(-len(buf)%4))
        ac=dict(bufferView=view,count=len(data),componentType={'<f4':5126,'<u2':5123}[dtype],type=kind)
        if kind=='SCALAR':
            ac.update(min=[float(data.min())],max=[float(data.max())])
        j['accessors'].append(ac)
        return len(j['accessors'])-1

    bones={}
    centers={}
    weights={}
    def bone(key,parent,point):
        pos=np.array(point,float)
        centers[key]=pos
        bones[key]=len(bones)
        weights[key]=np.zeros(len(p))
        if parent:
            j['nodes'][1+bones[parent]].setdefault('children',[]).append(len(j['nodes']))
            pos=pos-centers[parent]
        j['nodes'].append(dict(name=key,translation=pos.tolist()))

    def ramp(v,start,end):
        u=np.clip((v-start)/(end-start),0,1)
        return u*u*(3-2*u)

    bone('Root',None,[0,0,0])
    bone('Spine','Root',[0,.36,.1])
    bone('Head','Spine',[-.03,.48,-.22] if rat else [-.05,.44,-.265])
    # Separate the curled tail from the hind paws, particularly the rat's low tip.
    if rat:
        tail=np.maximum(ramp(z,.44,.60)*ramp(y,.30,.16),ramp(-x,.302,.363)*ramp(y,.19,.10))
        tail=np.maximum(tail,ramp(-x,.265,.32)*ramp(y,.068,.035)*ramp(z,.05,-.05))
        chain=[(0,.16,.49),(-.14,.12,.61),(-.37,.06,.44),(-.43,.04,.15)]
        blend=ramp(-x,.03,.31)+ramp(z,.56,.31)+ramp(z,.25,.01)
    else:
        tail=ramp(z,.32,.49)*ramp(y,.47,.63)
        chain=[(0,.53,.40),(-.04,.66,.51),(-.08,.81,.51),(-.1,.91,.43)]
        blend=ramp(y,.60,.99)*3
    for i,pt in enumerate(chain):
        bone('Tail'+str(i),'Spine' if not i else 'Tail'+str(i-1),pt)
        weights['Tail'+str(i)]=tail*np.maximum(0,1-abs(blend-i))

    head=ramp(z,-.08,-.34)*ramp(y,.25,.50)
    head=np.maximum(head,ramp(z,-.39,-.51))
    available=1-tail
    for s,suffix in [(-1,'L'),(1,'R')]:
        ear='Ear'+suffix
        bone(ear,'Head',[s*.24-.02,.76,-.32] if rat else [s*.14-.065,.653,-.38])
        weights[ear]=head*ramp(y,.724 if rat else .657,.845 if rat else .75)*(s*(x+.06)>0)
        for front in (True,False):
            key=('Front' if front else 'Rear')+suffix
            h=.34 if rat else .36
            side=(x-.17*z)*s
            pivot=(-.265 if front else .25) if rat else (-.23 if front else .34)
            bone(key,'Spine',[s*(.18 if rat else .122)+.17*pivot,h,pivot])
            bone(key+'Paw',key,[centers[key][0],.083,pivot])
            zone=ramp(-z,.01,.21) if front else ramp(z,.045,.22)
            leg=available*zone*ramp(y,.41,.09)*ramp(side,.013,.115)
            # Full paw influence below the ankle, feathering into the shoulder.
            leg=np.maximum(leg,available*ramp(y,.145,.075)*ramp(side,0,.045)*zone)
            weights[key+'Paw']=leg*ramp(y,.185,.065)
            weights[key]=leg-weights[key+'Paw']
            available=available-leg
    weights['Head']=np.maximum(0,available*head-weights['EarL']-weights['EarR'])
    weights['Spine']=available*(1-head)
    w=np.stack(list(weights.values()),axis=1)
    ids=np.argsort(-w,axis=1)[:,:4]
    w=np.take_along_axis(w,ids,axis=1)
    w/=w.sum(axis=1,keepdims=True)
    assert np.isfinite(w).all() and w.min()>=-1e-6
    attr['JOINTS_0']=add(ids,'VEC4','<u2')
    attr['WEIGHTS_0']=add(np.maximum(w,0),'VEC4')
    inv=np.tile(np.eye(4),(len(bones),1,1))
    inv[:,3,:3]=-np.stack(list(centers.values()))
    j['nodes'][0]['skin']=0
    j['scenes'][0]['nodes'].append(1)
    j['skins']=[dict(joints=list(range(1,len(bones)+1)),skeleton=1,inverseBindMatrices=add(inv,'MAT4'))]
    j['animations']=[]
    for clip,duration in [('Idle',3.2),('Run',.20 if rat else .32),('Eat',.93),('Groom',3.2),('Shake',1.6)]:
        anim=dict(name=clip,channels=[],samplers=[])
        times=np.linspace(0,duration,97 if clip=='Groom' else 65 if clip in ('Idle','Shake') else 33)
        timeline=add(times,'SCALAR')
        def track(key,path,values):
            node=1+bones[key]
            if path=='translation':
                values=np.array(values)+j['nodes'][node]['translation']
            output=add(values,'VEC3' if path=='translation' else 'VEC4')
            anim['channels'].append(dict(sampler=len(anim['samplers']),target=dict(node=node,path=path)))
            anim['samplers'].append(dict(input=timeline,output=output))
        def rot(key,axis,angles):
            axis=np.array(axis)/np.linalg.norm(axis)
            track(key,'rotation',[[*(axis*sin(a/2)),cos(a/2)] for a in angles])
        phase=times*tau/duration
        if clip in ('Groom', 'Shake'):
            groom = clip == 'Groom'
            # Smooth keys keep the contact pose readable between strokes.
            def keys(*points):
                values = np.zeros_like(times)
                for (a, v), (b, w) in zip(points, points[1:]):
                    values += (w-v)*ramp(times, a, b)
                return values + points[0][1]

            def turn(key, pitch, yaw, roll):
                # Local Y-X-Z rotation, stored as glTF XYZW.
                a, b, c = (np.asarray(v)*.5 for v in (pitch, yaw, roll))
                ca, cb, cc = np.cos(a), np.cos(b), np.cos(c)
                sa, sb, sc = np.sin(a), np.sin(b), np.sin(c)
                track(key, 'rotation', np.column_stack((
                    sa*cb*cc + ca*sb*sc, ca*sb*cc - sa*cb*sc,
                    ca*cb*sc - sa*sb*cc, ca*cb*cc + sa*sb*sc)))

            zero = times*0
            hold = ramp(times, .04, .55)*(1-ramp(times, 2.45, 3.10)) if groom else zero
            if rat:
                wipe = keys((0,0),(.62,0),(.79,1),(1.06,0),(1.24,1),(1.51,0),
                            (1.82,0),(2.02,1),(2.31,0),(3.2,0)) if groom else zero
                lick = hold*(.5-.5*np.cos(phase*6))
            else:
                wipe = keys((0,0),(1.08,0),(1.43,1),(1.98,0),(2.24,.87),(2.63,0)) if groom else zero
                lick = keys((0,0),(.45,0),(.63,1),(.79,0),(.98,1),(1.16,0)) if groom else zero

            # Short shake travels from muzzle to ears, then down the tail.
            def wave(delay):
                if groom:
                    return zero
                u = np.clip((times-delay)/1.06, 0, 1)
                return np.sin(tau*u*(4 if rat else 3))*np.sin(np.pi*u)**2

            shake = wave(.09)
            shift = (.0 if rat else .038)*hold
            bob = (.035 if rat else -.022)*hold + .009*wipe - .023*shake**2
            track('Spine','translation',np.column_stack((shift,bob,.04*hold)))
            rot('Spine',[0,1,0],zero)
            pitch = (-.41 if rat else -.37)*hold - .13*lick + .24*wipe - .12*shake**2
            yaw = (.07 if rat else .19)*wipe + .47*shake
            roll = (.045 if rat else .27)*wipe + .28*wave(.14)
            turn('Head',pitch,yaw,roll)
            track('Head','translation',np.column_stack((
                (-.02 if not rat else 0)*hold, -.047*hold, .026*hold)))
            if rat:
                track('Tail0','translation',np.column_stack((zero,-bob,-.04*hold)))
            for i in range(4):
                tail = (.046 if rat else .13)*np.sin(2*phase-i*.47)*np.sin(phase*.5)
                rot('Tail'+str(i),[0,1,0] if rat else [0,0,1],tail+.085*wave(.21+i*.05))
            for sign,suffix in [(-1,'L'),(1,'R')]:
                rot('Ear'+suffix,[0,0,1],sign*.17*wipe+.27*wave(.16))
                for front in (True,False):
                    key=('Front' if front else 'Rear')+suffix
                    sole=(.025 if front else .018) if rat else (.017 if front else .007)
                    # Plant the supporting paws as the chest shifts its weight.
                    xoff,yoff,zoff = -shift, -bob-sole, -.04*hold
                    if groom and front and (rat or sign<0):
                        lift = ramp(times,.12,.56)*(1-ramp(times,2.56,3.06))
                        angle = (1.26 if rat else 1.20)*lift + (.57 if rat else .95)*wipe + .065*lick
                        spread = (-.08*sign if rat else -.08)*wipe
                        turn(key, angle, zero, spread)
                        rot(key+'Paw',[1,0,0],-.24*lift-.38*wipe)
                        xoff = xoff + (-sign*.125-.022 if rat else .048)*lift - (.0 if rat else .228)*wipe
                        yoff = yoff + bob*lift + (.047 if rat else .013)*lift
                        zoff = zoff - (.13 if rat else .041)*lift + (.08 if rat else .02)*wipe
                    else:
                        rot(key,[1,0,0],zero)
                        rot(key+'Paw',[1,0,0],zero)
                    track(key,'translation',np.column_stack((xoff,yoff,zoff)))
            j['animations'].append(anim)
            continue
        run=clip=='Run'
        idle=clip=='Idle'
        # A long first bite and a smaller second one. End on a neutral pose.
        dip=(ramp(times,0,.31)*(1-ramp(times,.61,.92))*(1-.19*ramp(times,.33,.45)*(1-ramp(times,.45,.57)))) if clip=='Eat' else times*0
        bob=.012*(1-np.cos(2*phase)) if run else .008*np.sin(phase) if idle else -.036*dip
        track('Spine','translation',[[0,b,0] for b in bob])
        if rat:
            track('Tail0','translation',[[0,-v,0] for v in bob])
        rot('Head',[1,0,0],-.78*dip+(.048 if idle else .026)*np.sin(phase*2))
        track('Head','translation',[[0,(-.088 if rat else -.161)*v,-.052*v] for v in dip])
        if idle:
            rot('Spine',[0,1,0],.045*np.sin(phase))
        for i in range(4):
            rot('Tail'+str(i),[0,1,0] if rat else [0,0,1],(.055 if rat else .17)*np.sin(phase-i*.62))
        for s,suffix in [(-1,'L'),(1,'R')]:
            rot('Ear'+suffix,[0,0,1],s*.19*np.maximum(0,np.cos(phase-s*1.3))**18)
            for front in (True,False):
                key=('Front' if front else 'Rear')+suffix
                stride=phase+(0 if (s>0)==front else tau/2)
                angle=(.32 if rat else .46)*np.sin(stride) if run else times*0
                lift=np.maximum(0,np.cos(stride))**2*(.054 if rat else .082) if run else times*0
                rot(key,[1,0,0],angle)
                rot(key+'Paw',[1,0,0],-angle)
                sole=(.025 if front else .018) if rat else (.017 if front else .007)
                offset=lift-bob-sole-(centers[key][1]-.083)*(1-np.cos(angle))
                track(key,'translation',[[0,v,0] for v in offset])
        j['animations'].append(anim)
    j['buffers'][0]['byteLength']=len(buf)
    data=json.dumps(j,separators=(',',':')).encode()
    data+=b' '*(-len(data)%4)
    out=struct.pack('<4s4I',b'glTF',2,28+len(data)+len(buf),len(data),0x4e4f534a)+data+struct.pack('<II',len(buf),0x004e4942)+buf
    pathlib.Path('assets/models/'+name+'_rig.glb').write_bytes(out)

if __name__=='__main__':
    for species in ['cat','rat']:
        pack(species)
