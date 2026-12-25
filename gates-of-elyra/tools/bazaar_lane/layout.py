"""Where everything in the Bazaar's lane stands (no Blender needed: the world generator reads it too). Units, x east and y north; a
unit is 25 px across the screen. The camera looks down 36 degrees, so a unit of ground is about 15 px down it and one of height 20."""
import math
S=25.; EL=math.radians(36); SY=S*math.sin(EL); SZ=S*math.cos(EL)
def px(x,y,z=0.): return (x*S, -y*SY-z*SZ)
W=4.25; N=8; CX=[(i-(N-1)/2)*W for i in range(N)]          # the shops, west to east
FY=2.75                                                    # their fronts
GOODS=.95                                                  # how far out their goods stand: nobody walks north of this
SOUTH=-6.9                                                 # the low wall along the south side
VIEW=(-465.,-180.,930.,300.)                               # all there is to see, px: x, y, w, h
SHOPS=['pottery','spices','lamps','rugs','tools','tailor','baker','music']
AWAY=3                                                     # whose keeper has stepped out
# what stands in the lane: name, x, y, and the half size it blocks (units)
THINGS=[('fountain',-6.2,-2.9,1.42,1.30),('tree_w',-15.6,-1.6,.45,.4),('tree_e',9.4,-5.7,.45,.4),('tree_m',2.6,-5.8,.45,.4),('barrow',13.4,-5.5,.85,.45),
 ('carpet_pots',5.7,-5.2,1.7,.75),('carpet_cushions',-.6,-5.4,1.4,.6),('tea',-11.9,-5.1,1.5,.9)]
POSTS=[(-14.7,-6.1),(-8.9,-6.1),(-3.1,-6.1),(3.75,-6.1),(8.1,-6.1),(11.6,-6.1),(-2.2,-2.0),(6.2,-1.9)]       # lamps on posts
PORTAL=(15.2,-2.9); SPAWN=(8.4,-2.9)
