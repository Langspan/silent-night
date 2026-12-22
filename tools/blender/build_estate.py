"""Pike estate. Run blender -b -P tools/blender/build_estate.py from the repo."""
import json
import random
import sys
from pathlib import Path
from math import sin, cos, pi, tau, hypot, atan2, degrees

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import sn_kit as kit
from sn_props import sprig, mug

ROOT = HERE.parents[1]
PLAN = json.loads((ROOT / "data/plan.json").read_text())
rng = random.Random(1993)


def star(p, x, y, z, r, mat="parchment"):
    """Folded eight-point star with valleys along alternate radii."""
    def point(i):
        a = i*pi/8
        reach = r * (0.34 if i%2 else 0.72 if i%4 else 1)
        return x+cos(a)*reach, y+sin(a)*reach, z
    for i in range(0,16,2):
        for side in [-1,1]:
            q = [(x,y,z+side*r*0.23),point(i-1),point(i),point(i+1)]
            p.quad(mat,q if side==1 else q[::-1])
        p.cyl("brass",(x,y,z+r*0.235),point(i),r*0.012,seg=5)


def bough(p, a, b, sag, bulbs=True, scale=1):
    n = max(8,int(hypot(b[0]-a[0],b[2]-a[2])*24))
    last = a
    for i in range(1,n+1):
        t = i/n
        x,y,z = [aa+(bb-aa)*t for aa,bb in zip(a,b)]
        y -= sag*sin(t*pi)
        p.cyl("bark",last,(x,y,z),0.015*scale,seg=5)
        last = x,y,z
        for k in range(4):
            d = i*0.82+k*pi/2
            sprig(p,last,(-0.09*scale, cos(d)*0.12*scale, sin(d)*0.115*scale))
        if i%6==2 and bulbs:
            p.ball("tree_bulb",(x,y-0.06*scale,z+0.065*scale),0.012*scale,8)
        if i%11==1:
            p.ball("ornament_red" if i%2 else "ornament_gold",(x,y-0.085*scale,z),0.038*scale,10)


def lantern(p,x,y,z):
    for h,r in [(0,0.16),(0.07,0.13),(0.45,0.17)]:
        p.cyl("gun_black",(x,y+h,z),(x,y+h+0.045,z),r,seg=8)
    p.cyl("parchment",(x,y+0.11,z),(x,y+0.45,z),0.105,0.143,8)
    p.cyl("gun_black",(x,y+0.49,z),(x,y+0.65,z),0.2,0.026,8)
    p.cyl("snow",(x,y+0.52,z),(x,y+0.67,z),0.18,0.025,8)
    p.ball("brass",(x,y+0.7,z),0.04,10)
    for i in range(8):
        u,v = sin(i*pi/4),cos(i*pi/4)
        p.cyl("gun_black",(x+u*0.11,y+0.08,z+v*0.11),(x+u*0.15,y+0.46,z+v*0.15),0.012,seg=6)


def roof(p,w,h,d,rise,glass=False):
    angle = degrees(atan2(rise,w/2))
    for side in [-1,1]:
        tilt = [("Z",-side*angle)]
        run = hypot(w/2,rise)
        for dy,mat in [(0,"winter_glass" if glass else "shingle"),(0.095,"snow")]:
            width = run+0.32 if not (glass and dy) else 0.60
            p.box(mat,(side*w/4,h+rise/2+dy,0),(width,0.115,d+0.46),0.04,tilt,3)
        for end in [-1,1]:
            p.box("trim",(side*w/4,h+rise/2-0.08,end*(d/2+0.22)),(run+0.35,0.18,0.07),0.012,tilt)
        for i in range(11):
            z = (i/10-0.5)*d
            if glass:
                p.box("gun_black",(side*w/4,h+rise/2+0.045,z),(run+0.3,0.06,0.06),0.005,tilt)
            else:
                p.box("walnut",(side*(w/2-0.04),h-0.16,z),(0.4,0.21,0.125),0.014,tilt)
    for i in range(24):
        x = (i-11.5)*w/24
        cap = rise*(1-abs(2*x/w))
        for side in [-1,1]:
            p.box("siding",(x,h+cap/2-0.04,side*d/2),(w/24,cap+0.07,0.075))


def pavilion(feature):
    x,y,z = feature["at"]
    w,h,d = feature["size"]
    h = y+h/2
    glass = feature["kind"]=="glass"
    p = kit.Part("Conservatory" if glass else "CarriageHouse",x,0,z)
    roof(p,w,h,d,1.36,glass)
    p.box("brick",(0,0.24,0),(w,0.82,d),0.025)
    p.box("winter_glass" if glass else "siding",(0,(h+0.6)/2,0),(w-0.04,h-0.6,d-0.04))
    for side in [-1,1]:
        for i in range(11):
            zz = d*(i/10-0.5)
            p.box("gun_black" if glass else "trim",(side*w/2,h/2,zz),(0.1,h,0.07 if glass else 0.12),0.008)
        for yy in [0.67,1.47,2.37,h-0.08]:
            p.box("gun_black" if glass else "walnut",(side*w/2,yy,0),(0.09,0.09,d),0.008)
        for i in range(10):
            zz = d*((i+0.5)/10-0.5)
            if glass:
                if i in (2,3,4,8):
                    p.box("amber_pane",(side*w/2,1.91,zz),(0.018,0.8,0.62))
                for yy in [1.65,2.14,2.83]:
                    p.box("gun_black",(side*(w/2+0.02),yy,zz),(0.04,0.023,0.65))
                p.box("gun_black",(side*(w/2+0.02),1.84,zz),(0.04,2.32,0.022))
                continue
            p.box("door_red",(side*w/2,1.39,zz),(0.1,2.77,0.63),0.008)
            p.box("amber_pane",(side*(w/2+0.06),2.15,zz),(0.02,0.46,0.49))
            p.box("walnut",(side*(w/2+0.085),2.15,zz),(0.045,0.50,0.033))
            p.box("walnut",(side*(w/2+0.085),2.15,zz),(0.045,0.027,0.52))
            for yy in [0.19,1.77,2.5]:
                p.box("walnut",(side*(w/2+0.065),yy,zz),(0.04,0.13,0.66))
        if not glass:
            for i in range(4):
                p.box("walnut",(side*(w/2+0.07),0.96,(i-1.5)*1.61),(0.07,0.12,2.16),0.007,[("X",44 if i%2 else -44)])
        for i in range(7):
            p.box("trim",((i-3)*w/6,h/2,side*d/2),(0.09,h,0.09),0.007)
        p.cyl("walnut",(0,h+0.54,side*d/2),(0,h+0.54,side*(d/2+0.09)),0.43,seg=32)
        p.cyl("amber_pane",(0,h+0.54,side*(d/2+0.095)),(0,h+0.54,side*(d/2+0.1)),0.33,seg=32)
    # Snow gathers under the eaves in the lee of each building.
    for i in range(16):
        zz = d*(i/15-0.5)
        p.ball("snow",((-1 if glass else 1)*w/2,-0.04,zz),rng.uniform(0.34,0.48),12,(1,0.42,1.46))
    p.build()


def gate(feature):
    x,y,z = feature["at"]
    w,h,d = feature["size"]
    p = kit.Part("Gate",x,0,z)
    p.box("brick",(0,y,0),(w,h,d),0.017)
    top = y+h/2
    p.box("stone",(0,top,0),(w+0.13,0.14,d+0.13),0.023)
    p.box("snow",(0,top+0.092,0),(w+0.11,0.11,d+0.09),0.042,seg=3)
    if feature["kind"]=="post":
        lantern(p,0,top+0.12,0)
        for yy in [0.15,1.96]:
            p.box("stone",(0,yy,0),(w+0.08,0.22,d+0.08),0.022)
        p.box("walnut",(0,1.5,-0.34),(0.46,0.53,0.045),0.02)
        star(p,0,1.5,-0.37,0.18,"brass")
    else:
        for i in range(17):
            xx = (i-8)*0.19
            p.cyl("gun_black",(xx,top,0),(xx,2.07,0),0.016,seg=8)
            p.cyl("brass",(xx,2.07,0),(xx,2.2,0),0.04,0.002,6)
        p.box("gun_black",(0,1.93,0),(w,0.046,0.05))
        for i in range(8):
            p.ball("snow",((i-3.5)*0.39,-0.06,-0.18),0.52,12,(1,rng.uniform(0.31,0.7),0.99))
        bough(p,(-1.5,1.87,-0.08),(1.5,1.87,-0.08),0.37,False)
    p.build()


def facade():
    # Keep the two facades spatially separate so indoor shadow maps can cull them.
    for z in [-0.16,10.16]:
        p = kit.Part("NorthTrim" if z < 0 else "PikeHouse")
        for x in [-0.1,14.1]:
            p.box("trim",(x,2.83,-0.11 if z < 0 else 10.11),(0.24,5.7,0.24),0.013)
        for y,depth in [(0.23,0.21),(2.92,0.19),(3.02,0.08),(5.5,0.22)]:
            p.box("trim",(7,y,z),(14.37,depth,0.11),0.009)
        if z < 0:
            p.build()
    for i in range(5):
        bough(p,(-0.1+i*2.84,5.7,10.57),(-0.1+(i+1)*2.84,5.7,10.57),0.28)
    for x in [6.05,8.55]:
        for y,w,h in [(0.34,0.31,0.68),(0.72,0.38,0.12),(0.84,0.24,0.15),(2.31,0.26,0.14)]:
            p.box("trim" if y>0.4 else "brick",(x,y,11.6),(w,h,w),0.018)
        p.box("walnut",(x,2.11,11.6),(0.1,0.72,0.115),0.012,[("Z", -43 if x<7 else 43)])
    bough(p,(5.85,2.5,11.92),(8.74,2.5,11.92),0.21)
    p.cyl("brass",(7.3,2.55,11.26),(7.3,2.35,11.26),0.018)
    p.ball("parchment",(7.3,2.27,11.26),0.115,16,(1,1.3,1))
    for x in [3.2,11.3]:
        for s in [-1,1]:
            for y in [1.45,4.45]:
                xx=x+1.09*s
                p.box("door_red",(xx,y,10.18),(0.46,1.52,0.075),0.013)
                for k in range(13):
                    p.box("walnut",(xx,y+(k-6)*0.099,10.23),(0.36,0.074,0.04),0.006,[("X",28)])
                p.box("snow",(xx,y+0.78,10.2),(0.49,0.066,0.115),0.025)
    p.build()
    for x,w,h in [(2.25,2.45,1.04),(7.3,3.48,1.68),(12.0,2.45,1.04)]:
        p = kit.Part("Dormer",x,6.28,8.83)
        roof(p,w,0.82,2.45,h)
        p.box("siding",(0,0.12,0),(w,1.44,2.45))
        for xx in [-w/2,w/2]:
            p.box("trim",(xx,0.15,1.25),(0.13,1.4,0.12),0.015)
        p.cyl("walnut",(0,0.60,1.19),(0,0.60,1.34),0.64,seg=48)
        p.cyl("amber_pane",(0,0.60,1.34),(0,0.60,1.35),0.53,seg=48)
        for i in range(8):
            a=i*pi/4
            p.cyl("walnut",(0,0.60,1.37),(0.54*cos(a),0.60+0.54*sin(a),1.37),0.021,seg=8)
        if w>3:
            star(p,0,0.6,1.4,0.48)
        p.build()
    p = kit.Part("Observatory",7.3,7.6,5.0)
    p.lathe("walnut",(0,0,0),[(1.28,0),(1.28,1.25),(1.38,1.3),(1.38,1.42)],32)
    for i in range(16):
        a=i*tau/16
        p.box("amber_pane",(1.28*sin(a),0.92,1.28*cos(a)),(0.39,0.55,0.03),0.008,[("Y",degrees(a))])
    p.lathe("gun_steel",(0,1.42,0),[(1.4*cos(i*pi/24),1.4*sin(i*pi/24)) for i in range(13)],48)
    for i in range(12):
        a=i*tau/12
        def rib(t):
            return 1.41*cos(t)*sin(a),1.42+1.41*sin(t),1.41*cos(t)*cos(a)
        for k in range(8):
            p.cyl("brass",rib(k*pi/16),rib((k+1)*pi/16),0.021,seg=6)
    p.cyl("brass",(0,2.72,0),(0,3.36,0),0.03,seg=10)
    star(p,0,3.44,0,0.24,"brass")
    p.build()


def drapes(o):
    if o['axis']!='x' or o['id']=='kitchen_window':
        return
    p=kit.Part("Drapes",o['center'],o['level']*3,9.76 if o['at'] else 0.24,180 if o['at'] else 0)
    half=o['width']/2
    p.cyl("brass",(-half-0.5,2.34,0),(half+0.5,2.34,0),0.018)
    for side in [-1,1]:
        p.ball("brass",(side*(half+0.50),2.34,0),0.042,12)
        def cloth(u,v):
            gather=sin(v*pi)**3
            width=0.42-gather*0.31
            x=side*(half+0.035+u*width+0.22*gather)
            y=2.32-v*2.20+0.018*sin(21*u)*v
            z=0.06+(0.055-gather*0.032)*cos(26*u+0.5*sin(v*6))
            return x,y,z
        for i in range(30):
            for j in range(14):
                coords=[cloth((i+a)/30,(j+b)/14) for a,b in [(0,0),(1,0),(1,1),(0,1)]]
                p.quad("ribbon_gold" if i==1 else "fabric_red",coords[::-1] if side>0 else coords)
        p.box("brass",(side*(half+0.315),1.22,0.06),(0.158,0.053,0.117),0.019)
        for i in range(6):
            x,y,z=cloth(i/6,0)
            p.cyl("brass",(x,y,z),(x,2.36,0),0.009,seg=8)
    p.build()


def staircase():
    p=kit.Part("StairGarland")
    bough(p,(7.11,1.02,6.92),(7.11,3.93,2.72),0.10,True,0.82)
    for i in range(15):
        z=7-i*4.4/15-0.268
        y=0.2*(i+1)
        p.cyl("brass",(6.21,y+0.02,z),(6.94,y+0.02,z),0.013,seg=8)
        for x in [6.26,6.91]:
            p.ball("brass",(x,y+0.02,z),0.024,8)
    p.build()
    p=kit.Part("Gallery",6.091,0,0,90)
    # Flush brass mounts leave both the landing and return sightlines open.
    for i in range(3):
        star(p,-6.35+i*0.9,5.18,0.02,0.105,"brass")
    for i in range(6):
        x,y=-6.51+i*0.70,1.65+i*0.48
        p.box("walnut",(x,y,0),(0.50,0.61,0.035),0.009)
        p.box("brass",(x,y,0.019),(0.45,0.56,0.012),0.003)
        p.box("paper",(x,y,0.026),(0.41,0.52,0.01))
        p.box("canvas_green",(x,y,0.034),(0.35,0.44,0.01))
        # Small, engraved phases of the moon in gilt.
        p.cyl("ribbon_gold",(x,y,0.04),(x,y,0.045),0.125,seg=32)
        if i!=3:
            p.cyl("canvas_green",(x+(0.05+min(i,6-i)*0.044)*(1 if i<3 else -1),y,0.046),(x+(0.05+min(i,6-i)*0.044)*(1 if i<3 else -1),y,0.048),0.115,seg=32)
    p.build()


def hearth():
    p=kit.Part("Parlour",5.90,0,7,-90)
    # Brass orrery above the sofa. The arch to its right remains open.
    for radius in [0.24,0.39,0.56,0.6]:
        for i in range(48):
            def at(a):
                return radius*cos(a),1.68+radius*sin(a),0.028
            p.cyl("brass",at(i*tau/48),at((i+1)*tau/48),0.008,seg=5)
    for i in range(12):
        a=i*pi/6
        p.ball("ornament_gold",(0.56*cos(a),1.68+0.56*sin(a),0.036),0.023,10)
    star(p,0,1.68,0.042,0.29,"brass")
    bough(p,(0.79,2.41,0.04),(2.41,2.41,0.04),0.08)
    for x in [0.74,2.46]:
        p.box("walnut",(x,1.15,0),(0.16,2.30,0.10),0.012)
        for y in [0.20,2.12,2.22]:
            p.box("trim",(x,y,0.01),(0.22,0.09,0.13),0.012)
    p.box("walnut",(1.60,2.30,0),(2.00,0.16,0.11),0.014)
    p.build()
    p=kit.Part("ChristmasEve")
    mug(p,2.46,0.44,6.62)
    p.cyl("ceramic",(2.37,0.444,7.36),(2.37,0.456,7.36),0.125,seg=32)
    for i in range(3):
        x,z=2.37+0.054*cos(i*2.1),7.36+0.056*sin(i*2.1)
        p.cyl("oak",(x,0.456,z),(x,0.469,z),0.043,seg=12)
        for j in range(4):
            p.ball("walnut",(x+0.022*cos(j*1.6),0.47,z+0.022*sin(j*1.6)),0.004,6)
    for i in range(4):
        p.box("paper",(2.60,0.445+i*0.003,7.45),(0.19,0.002,0.13),0,[("Y",i*11)])
    p.cushion("wool_red",(3.79,0.66,7.65),(0.21,0.45,0.43),0.26,[("Z",16),("X",7)],0.003)
    p.cushion("linen",(3.78,0.66,6.33),(0.22,0.46,0.42),0.28,[("Z",18),("X",-15)],0.004)
    p.build()
    p=kit.Part("OpenParcel",2.25,0.012,8.94,-19)
    p.box("wrap_green",(0,0.03,0),(0.77,0.06,0.26),0.008)
    p.box("linen",(0,0.06,0),(0.74,0.014,0.23),0.005)
    for side in [-1,1]:
        p.box("wrap_green",(0,0.069,side*0.126),(0.77,0.138,0.007),0.002)
        p.box("wrap_green",(side*0.38,0.069,0),(0.007,0.138,0.26),0.002)
    for a,b,r,m in [(-0.32,-0.24,0.031,"gun_black"),(-0.24,-0.07,0.04,"brass"),(-0.07,0.26,0.058,"gun_black"),(0.26,0.32,0.065,"brass")]:
        p.cyl(m,(a,0.13,0),(b,0.13,0),r,seg=24)
    for x in [-0.06,0.14,0.25]:
        p.cyl("brass",(x,0.13,0),(x+0.016,0.13,0),0.061,seg=24)
    p.build()
    p=kit.Part("WinterCeiling")
    for x in [1.2,2.8,4.4]:
        bough(p,(x,2.54,4.36),(x,2.54,6.96),0.14,True,0.68)
        bough(p,(x,2.54,6.96),(x,2.54,9.71),0.14,True,0.68)
    for x,y,z,size in [(2.83,2.12,8.62,0.15),(4.47,2.05,5.73,0.14),(1.23,2.0,9.08,0.19)]:
        p.cyl("brass",(x,2.53,z),(x,y,z),0.004,seg=5)
        star(p,x,y,z,size)
    p.build()


kit.reset()
facade()
for feature in PLAN["estate"]:
    if feature["kind"] in ("coach","glass"):
        pavilion(feature)
    else:
        gate(feature)
for o in PLAN["openings"]:
    if o["kind"]=="window":
        drapes(o)
staircase()
hearth()
kit.export(ROOT / "assets/models/estate.glb")

