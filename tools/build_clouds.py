#!/usr/bin/env python3
"""하늘에 흐르는 뭉게구름 한 장 (assets/ui/sky_clouds.png, 512x512, 사방으로 이어진다).

  R  구름의 두께. 고르게 펴 두어서 "두께 > 1-c"인 곳이 하늘의 정확히 c만큼이다
  G  햇빛을 받은 정도. 세 톤으로 나눈 색종이 같은 그늘

    python3 tools/build_clouds.py
"""
import pathlib
import numpy as np
from PIL import Image
from scipy import ndimage

SIZE = 512
OUT = pathlib.Path(__file__).resolve().parent.parent/'assets/ui/sky_clouds.png'
rng = np.random.default_rng(47)
yy,xx = np.mgrid[0:SIZE,0:SIZE]/SIZE


def away(cx,cy,flat=1.):
    dx,dy = np.abs(xx-cx),np.abs(yy-cy)
    dx,dy = np.minimum(dx,1-dx),np.minimum(dy,1-dy)
    return np.hypot(dx,dy*flat)


# 뭉게구름: 큰 덩어리 둘레에 작은 공을 붙인다. 덩어리마다 생겨나는 때가 달라, 흐려질수록 한 무리씩 늘고 커진다
high = np.full((SIZE,SIZE),-9.)
CLUSTERS = 17
for i in range(CLUSTERS):
    cx,cy,big = rng.random(),rng.random(),rng.uniform(.058,.112)
    born = 1.-i/CLUSTERS
    turn = rng.uniform(-.4,.4)
    balls = [(0,0,big)]
    for k in range(rng.integers(5,9)):
        far = rng.uniform(.55,1.65)*big*rng.choice([-1,1])
        balls.append((far*np.cos(turn)+rng.normal(0,.10*big),far*np.sin(turn)*.6+rng.normal(0,.30*big),big*rng.uniform(.46,.82)))
    for bx,by,r in balls:
        d = away((cx+bx)%1,(cy+by)%1,1.25)
        high = np.maximum(high,born+np.where(d<r,.16*np.clip((r-d)/(.6*r),0,1),-9.*(d-r)))
# 구름 사이를 메우는 옅은 구름장
base = sum(w*ndimage.zoom(rng.random((n,n)),SIZE/n,order=3,mode='grid-wrap',grid_mode=True) for n,w in [(6,.55),(12,.28),(24,.12),(48,.05)])
base = (base-base.min())/(base.max()-base.min())
field = high+.10*base
order = field.ravel().argsort(kind='stable')
even = np.empty(SIZE*SIZE)
even[order] = np.linspace(0,1,SIZE*SIZE)
even = even.reshape(SIZE,SIZE)
# 그늘은 뭉게뭉게한 높이에서 얻는다
gap = np.clip(high,-1.2,None)
field = ndimage.gaussian_filter(gap,2.,mode='wrap')*.55+.40*base

soft = ndimage.gaussian_filter(field,9,mode='wrap')
dx = np.roll(soft,-1,1)-np.roll(soft,1,1)
dy = np.roll(soft,-1,0)-np.roll(soft,1,0)
sun = np.array([-.47,.88])
side = -(dx*sun[0]+dy*sun[1])*SIZE*.5
side = np.clip(.60+side*.16,0,1)
steps = [(.30,.05),(.58,.05)]
tone = sum(np.clip((side-(at-w))/(2*w),0,1) for at,w in steps)/len(steps)
tone = ndimage.gaussian_filter(.8*tone+.2*side,1.1,mode='wrap')

out = np.zeros((SIZE,SIZE,3))
out[...,0],out[...,1] = even,tone
Image.fromarray((out*255+.5).astype('uint8')).save(OUT,optimize=True)
print(OUT.name,OUT.stat().st_size//1024,'KB')
