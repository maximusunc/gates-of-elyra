// Lays brush strokes: each is a bent path with a width, loaded with two colours that streak along it, thicker at its sides, breaking up as it runs dry.
// cc -O3 -march=native -ffast-math -shared -fPIC stroke.c -o stroke.so -lm
#include <math.h>
#include <stdlib.h>
static inline float h1(int a,int b){unsigned n=(unsigned)a*374761393u+(unsigned)b*668265263u; n=(n^(n>>13))*1274126177u; n^=n>>16; return (n&0xffffff)/16777216.f;}
static inline float n1(float x,int s){int i=(int)floorf(x); float f=x-i; f=f*f*(3-2*f); return h1(i,s)*(1-f)+h1(i+1,s)*f;}
static inline float n2(float x,float y,int s){int i=(int)floorf(x),j=(int)floorf(y); float f=x-i,g=y-j; f=f*f*(3-2*f); g=g*g*(3-2*g); int t=s*31+j*7919; return (h1(i,t)*(1-f)+h1(i+1,t)*f)*(1-g)+(h1(i,t+7919)*(1-f)+h1(i+1,t+7919)*f)*g;}
static inline float st(float a,float b,float x){x=(x-a)/(b-a); x=x<0?0:x>1?1:x; return x*x*(3-2*x);}
static int*TOP=0,FROM=0; void note_top(int*t,int from){TOP=t;FROM=from;}      // for pack.py: which stroke ends up on top, everywhere
// par, a stroke: radius, opacity, thickness, dryness, bristle width (px), overspill (px), taper, seed
void lay(int W,int H,float*rgb,float*ht,const int*id,int N,int K,const float*P,const int*gid,const float*A,const float*B,const float*par){
  for(int q=0;q<N;q++){ const float*p=P+q*K*2,*a=A+q*3,*b=B+q*3,*r=par+q*8; float R=r[0],op=r[1],th=r[2],dry=r[3],bw=r[4],sp=r[5],tp=r[6]; int sd=(int)r[7],g=gid[q];
    float x0=1e9,x1=-1e9,y0=1e9,y1=-1e9,L[64]; L[0]=0; for(int k=0;k<K;k++){float x=p[k*2],y=p[k*2+1]; x0=fminf(x0,x);x1=fmaxf(x1,x);y0=fminf(y0,y);y1=fmaxf(y1,y); if(k)L[k]=L[k-1]+hypotf(x-p[k*2-2],y-p[k*2-1]);}
    float T=L[K-1]+1e-3f; int X0=(int)fmaxf(0,x0-R-1),X1=(int)fminf(W-1,x1+R+1),Y0=(int)fmaxf(0,y0-R-1),Y1=(int)fminf(H-1,y1+R+1);
    for(int y=Y0;y<=Y1;y++)for(int x=X0;x<=X1;x++){
      float bd=1e9,bt=0,bs=0; for(int k=0;k<K-1;k++){float ax=p[k*2],ay=p[k*2+1],dx=p[k*2+2]-ax,dy=p[k*2+3]-ay,l2=dx*dx+dy*dy+1e-6f,t=((x-ax)*dx+(y-ay)*dy)/l2; t=t<0?0:t>1?1:t; float ex=x-ax-t*dx,ey=y-ay-t*dy,d=ex*ex+ey*ey; if(d<bd){bd=d;bt=L[k]+t*sqrtf(l2);bs=(dx*ey-dy*ex)>0?1:-1;}}
      float d=sqrtf(bd); if(d>R)continue; float u=bt/T,v=bs*d/R;
      float w=1-tp*(st(.45f,1.f,u)*.65f+(1-st(0,.12f,u))*.35f); float vv=v/w; if(fabsf(vv)>1)continue;
      float z=v*R/bw,br=.50f*n2(z*.8f,bt/(bw*22),sd)+.32f*n2(z*1.9f,bt/(bw*14),sd+5)+.18f*n2(z*4.1f,bt/(bw*9),sd+6), hs=n1(z*1.1f,sd+31),he=n1(z*.9f,sd+37),hf=n1(z*2.7f,sd+41), us=.02f+.13f*hs+.05f*hf, ue=1-.05f-.26f*he*he-.10f*hf;   // each bristle lands and lifts in its own time          // the bristles
      if(sp>0){ float fr=.30f/(sp+.6f); int ox=(int)((n2(x*fr,y*fr,sd)-.5f)*2.6f*sp),oy=(int)((n2(x*fr,y*fr,sd+9)-.5f)*2.6f*sp); int X=x+ox,Y=y+oy; if(X<0)X=0;if(Y<0)Y=0;if(X>=W)X=W-1;if(Y>=H)Y=H-1; if(id[Y*W+X]!=g)continue; } else if(id[y*W+x]!=g)continue;
      if(u<us||u>ue)continue; float e=st(us,us+.03f,u)*st(ue,ue-.07f,u)*(1-st(.72f,1.f,fabsf(vv)+(br-.5f)*.55f)), run=st(1.f,.35f,u)*.0f+st(.35f,1.f,u), al=e*op*st(dry*run*.95f-.12f,dry*run*.95f+.10f,br+.02f); if(al<.01f)continue; if(TOP&&al>.5f)TOP[y*W+x]=FROM+q;
      float m=st(.34f,.66f,.62f*n2(z*.7f,bt/(bw*30),sd+21)+.38f*br), l=1+(br-.5f)*.16f; long o=(long)(y*W+x);
      for(int c=0;c<3;c++){float f=(a[c]*(1-m)+b[c]*m)*l; rgb[o*3+c]+=(f-rgb[o*3+c])*al;}
      float rg=st(.45f,.80f,fabsf(vv))*(1-st(.80f,1.f,fabsf(vv)))*n1(bt/(R*1.3f),sd+(v>0?51:57)); float hh=th*(.25f+1.05f*br+.62f*rg+.45f*st(ue-.16f,ue-.05f,u)*(1-dry)*hs); ht[o]+=(hh+ht[o]*.35f-ht[o])*al;
    } } }
