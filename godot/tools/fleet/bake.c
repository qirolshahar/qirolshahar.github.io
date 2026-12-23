/* How much of the sky every corner of a car sees: rays against its own triangles. Used by pack.mjs, which writes the result into the
   vertex colours, so that a cabin is as dim as a cabin is and the depth of a grille or a lamp shows, at no cost while playing.
   gcc -Ofast -march=native -fopenmp bake.c -o bake -lm ; bake SCENE POINTS OUT RAYS
   SCENE: int32 n, float x0 x1 z0 z1 (the ground the car stands over), then n x (9 floats, float let-through)
   POINTS: int32 n, then n x (position, normal, float two-sided) ; OUT: n floats, 1 = as in the open */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
typedef struct{float a[3],u[3],v[3],t;}Tri;
typedef struct{float lo[3],hi[3];int l,n;}Node;                 /* n>0: a leaf of n triangles from l ; else children l and l+1 */
static Tri*T,*S;static float*C;static int*O;static Node*N;static int nn;
static void bounds(int a,int b,float*lo,float*hi){for(int k=0;k<3;k++){lo[k]=1e9;hi[k]=-1e9;}for(int i=a;i<b;i++){Tri*t=T+O[i];for(int k=0;k<3;k++){float p=t->a[k],q=p+t->u[k],r=p+t->v[k];lo[k]=fminf(lo[k],fminf(p,fminf(q,r)));hi[k]=fmaxf(hi[k],fmaxf(p,fmaxf(q,r)));}}}
static float half(const float*lo,const float*hi){float x=hi[0]-lo[0],y=hi[1]-lo[1],z=hi[2]-lo[2];return x<0?0:x*y+y*z+z*x;}
static void grow(int i,int a,int b){
  Node*d=N+i;bounds(a,b,d->lo,d->hi);int n=b-a;if(n<=4){d->l=a;d->n=n;return;}
  float clo[3]={1e9,1e9,1e9},chi[3]={-1e9,-1e9,-1e9};for(int j=a;j<b;j++)for(int k=0;k<3;k++){float c=C[O[j]*3+k];clo[k]=fminf(clo[k],c);chi[k]=fmaxf(chi[k],c);}
  float best=1e30;int ax=-1,cut=0;enum{B=16};
  for(int k=0;k<3;k++){float w=chi[k]-clo[k];if(w<1e-7)continue;int cnt[B]={0};float lo[B][3],hi[B][3];for(int q=0;q<B;q++)for(int e=0;e<3;e++){lo[q][e]=1e9;hi[q][e]=-1e9;}
    for(int j=a;j<b;j++){int q=(int)((C[O[j]*3+k]-clo[k])/w*B);if(q>=B)q=B-1;cnt[q]++;Tri*t=T+O[j];for(int e=0;e<3;e++){float p=t->a[e],r=p+t->u[e],s=p+t->v[e];lo[q][e]=fminf(lo[q][e],fminf(p,fminf(r,s)));hi[q][e]=fmaxf(hi[q][e],fmaxf(p,fmaxf(r,s)));}}
    float ra[B];int rc[B];float l[3]={1e9,1e9,1e9},h[3]={-1e9,-1e9,-1e9};int c=0;for(int q=B-1;q>0;q--){for(int e=0;e<3;e++){l[e]=fminf(l[e],lo[q][e]);h[e]=fmaxf(h[e],hi[q][e]);}c+=cnt[q];ra[q]=half(l,h);rc[q]=c;}
    for(int e=0;e<3;e++){l[e]=1e9;h[e]=-1e9;}c=0;for(int q=0;q<B-1;q++){for(int e=0;e<3;e++){l[e]=fminf(l[e],lo[q][e]);h[e]=fmaxf(h[e],hi[q][e]);}c+=cnt[q];if(!c||!rc[q+1])continue;float s=half(l,h)*c+ra[q+1]*rc[q+1];if(s<best){best=s;ax=k;cut=q;}}}
  int m=a;if(ax>=0){float w=chi[ax]-clo[ax];for(int j=a;j<b;j++){int q=(int)((C[O[j]*3+ax]-clo[ax])/w*B);if(q>=B)q=B-1;if(q<=cut){int o=O[j];O[j]=O[m];O[m++]=o;}}}
  if(m==a||m==b)m=(a+b)/2;
  int l=nn;nn+=2;d->l=l;d->n=0;grow(l,a,m);grow(l+1,m,b);
}
static float through(const float*o,const float*d){               /* what is left of the light that comes in along this ray */
  float iv[3]={1/d[0],1/d[1],1/d[2]},oi[3]={o[0]*iv[0],o[1]*iv[1],o[2]*iv[2]},left=1;int st[128],s=0,i=0;
  for(;;){Node*n=N+i;
    if(n->n){for(int j=n->l;j<n->l+n->n;j++){Tri*q=S+j;float*u=q->u,*v=q->v,p[3]={d[1]*v[2]-d[2]*v[1],d[2]*v[0]-d[0]*v[2],d[0]*v[1]-d[1]*v[0]},det=u[0]*p[0]+u[1]*p[1]+u[2]*p[2];if(fabsf(det)<1e-14f)continue;float e=1/det,w[3]={o[0]-q->a[0],o[1]-q->a[1],o[2]-q->a[2]},a=(w[0]*p[0]+w[1]*p[1]+w[2]*p[2])*e;if(a<0||a>1)continue;
        float c[3]={w[1]*u[2]-w[2]*u[1],w[2]*u[0]-w[0]*u[2],w[0]*u[1]-w[1]*u[0]},b=(d[0]*c[0]+d[1]*c[1]+d[2]*c[2])*e;if(b<0||a+b>1)continue;float t=(v[0]*c[0]+v[1]*c[1]+v[2]*c[2])*e;if(t<=0)continue;left*=q->t;if(left<.04f)return 0;}
      if(!s)return left;i=st[--s];continue;}
    float en[2];int hit[2];for(int k=0;k<2;k++){Node*m=N+n->l+k;float x0=m->lo[0]*iv[0]-oi[0],x1=m->hi[0]*iv[0]-oi[0],y0=m->lo[1]*iv[1]-oi[1],y1=m->hi[1]*iv[1]-oi[1],z0=m->lo[2]*iv[2]-oi[2],z1=m->hi[2]*iv[2]-oi[2];
      float t0=fmaxf(fmaxf(fminf(x0,x1),fminf(y0,y1)),fmaxf(fminf(z0,z1),0)),t1=fminf(fminf(fmaxf(x0,x1),fmaxf(y0,y1)),fmaxf(z0,z1));en[k]=t0;hit[k]=t0<=t1;}
    if(hit[0]&&hit[1]){int f=en[1]<en[0];st[s++]=n->l+1-f;i=n->l+f;}else if(hit[0])i=n->l;else if(hit[1])i=n->l+1;else{if(!s)return left;i=st[--s];}}
}
static float G[4];
static float sky(const float*o,const float*d){                   /* the open sky, or the lit ground, or the ground under the car */
  if(d[1]>=0)return 1;float t=o[1]/-d[1],x=o[0]+d[0]*t,z=o[2]+d[2]*t;float dx=fmaxf(G[0]-x,x-G[1]),dz=fmaxf(G[2]-z,z-G[3]),e=fmaxf(dx,dz);return e<0?.04f:.34f*fminf(1,.35f+e/.9f*.65f);
}
static float seen(const float*p,const float*n,int rays){
  float o[3]={p[0]+n[0]*.0015f,p[1]+n[1]*.0015f,p[2]+n[2]*.0015f},a[3],b[3];if(fabsf(n[1])<.9f){a[0]=-n[2];a[1]=0;a[2]=n[0];}else{a[0]=0;a[1]=n[2];a[2]=-n[1];}float l=1/sqrtf(a[0]*a[0]+a[1]*a[1]+a[2]*a[2]);for(int k=0;k<3;k++)a[k]*=l;
  b[0]=n[1]*a[2]-n[2]*a[1];b[1]=n[2]*a[0]-n[0]*a[2];b[2]=n[0]*a[1]-n[1]*a[0];float got=0,all=0;
  for(int i=0;i<rays;i++){float r2=(i+.5f)/rays,r=sqrtf(r2),f=i*2.39996323f,x=r*cosf(f),y=r*sinf(f),z=sqrtf(1-r2),d[3];for(int k=0;k<3;k++)d[k]=a[k]*x+b[k]*y+n[k]*z;
    all+=d[1]>=0?1:.34f;float w=sky(o,d);got+=w*through(o,d);}
  return got/all;
}
int main(int c,char**v){
  int n;FILE*f=fopen(v[1],"rb");if(!f||fread(&n,4,1,f)!=1||fread(G,4,4,f)!=4)return 1;float*r=malloc(40L*n);if(fread(r,40,n,f)!=(size_t)n)return 1;fclose(f);
  T=malloc(sizeof(Tri)*(size_t)n);C=malloc(12L*n);O=malloc(4L*n);N=malloc(sizeof(Node)*(2L*n+2));for(int i=0;i<n;i++){float*q=r+i*10;O[i]=i;for(int k=0;k<3;k++){T[i].a[k]=q[k];T[i].u[k]=q[3+k]-q[k];T[i].v[k]=q[6+k]-q[k];C[i*3+k]=(q[k]+q[3+k]+q[6+k])/3;}T[i].t=q[9];}nn=1;grow(0,0,n);S=malloc(sizeof(Tri)*(size_t)n);for(int i=0;i<n;i++)S[i]=T[O[i]];
  int m;f=fopen(v[2],"rb");if(!f||fread(&m,4,1,f)!=1)return 1;float*p=malloc(28L*m),*o=malloc(4L*m);if(fread(p,28,m,f)!=(size_t)m)return 1;fclose(f);int rays=atoi(v[4]);
  #pragma omp parallel for schedule(dynamic,256)
  for(int i=0;i<m;i++){float*q=p+i*7,l=sqrtf(q[3]*q[3]+q[4]*q[4]+q[5]*q[5]);if(l<1e-6f){o[i]=1;continue;}float e[3]={q[3]/l,q[4]/l,q[5]/l};float f=seen(q,e,24);o[i]=f>.995f||f<.002f?f:seen(q,e,rays);if(q[6]>0&&o[i]<.9f){float g[3]={-e[0],-e[1],-e[2]},h=seen(q,g,24);if(h>.8f*o[i]&&h>.002f){h=seen(q,g,rays);if(h>o[i])o[i]=h;}}}
  f=fopen(v[3],"wb");fwrite(o,4,m,f);fclose(f);return 0;
}
