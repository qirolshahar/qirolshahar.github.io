// Which triangles of a car can be seen from outside, and from which side: an id buffer from many directions (far.py).
#include <math.h>
#include <stdlib.h>
#include <string.h>
// P: nt*9 places; views: nv*3 directions towards the eye; seen: nt*2 pixels counted from the front and from the back of each triangle
void look(const float*P,int nt,const float*views,int nv,float pixel,int*seen){
	for(int k=0;k<nv;k++){
		const float*d=views+3*k; float a[3]={0,1,0}; if(fabsf(d[1])>.9f){a[0]=1;a[1]=0;}
		float u[3]={a[1]*d[2]-a[2]*d[1],a[2]*d[0]-a[0]*d[2],a[0]*d[1]-a[1]*d[0]}; float l=sqrtf(u[0]*u[0]+u[1]*u[1]+u[2]*u[2]); for(int j=0;j<3;j++)u[j]/=l;
		float v[3]={d[1]*u[2]-d[2]*u[1],d[2]*u[0]-d[0]*u[2],d[0]*u[1]-d[1]*u[0]};
		float*Q=malloc(sizeof(float)*nt*9),lo[2]={1e9f,1e9f},hi[2]={-1e9f,-1e9f};
		for(int i=0;i<nt*3;i++){const float*p=P+3*i; float x=(p[0]*u[0]+p[1]*u[1]+p[2]*u[2])/pixel,y=(p[0]*v[0]+p[1]*v[1]+p[2]*v[2])/pixel; Q[3*i]=x;Q[3*i+1]=y;Q[3*i+2]=p[0]*d[0]+p[1]*d[1]+p[2]*d[2]; if(x<lo[0])lo[0]=x;if(x>hi[0])hi[0]=x;if(y<lo[1])lo[1]=y;if(y>hi[1])hi[1]=y;}
		int W=(int)(hi[0]-lo[0])+3,H=(int)(hi[1]-lo[1])+3; float*Z=malloc(sizeof(float)*W*H); int*I=malloc(sizeof(int)*W*H); for(int i=0;i<W*H;i++){Z[i]=-1e9f;I[i]=-1;}
		for(int t=0;t<nt;t++){
			float*q=Q+9*t; float x0=q[0]-lo[0]+1,y0=q[1]-lo[1]+1,x1=q[3]-lo[0]+1,y1=q[4]-lo[1]+1,x2=q[6]-lo[0]+1,y2=q[7]-lo[1]+1; float A=(x1-x0)*(y2-y0)-(x2-x0)*(y1-y0); if(fabsf(A)<1e-9f)continue;
			int ax=(int)ceilf(fminf(x0,fminf(x1,x2))-.5f),bx=(int)floorf(fmaxf(x0,fmaxf(x1,x2))-.5f),ay=(int)ceilf(fminf(y0,fminf(y1,y2))-.5f),by=(int)floorf(fmaxf(y0,fmaxf(y1,y2))-.5f);
			for(int y=ay;y<=by;y++)for(int x=ax;x<=bx;x++){float px=x+.5f,py=y+.5f; float w1=((px-x0)*(y2-y0)-(x2-x0)*(py-y0))/A,w2=((x1-x0)*(py-y0)-(px-x0)*(y1-y0))/A; if(w1<0||w2<0||w1+w2>1)continue; float z=q[2]+w1*(q[5]-q[2])+w2*(q[8]-q[2]); int n=y*W+x; if(z>Z[n]){Z[n]=z;I[n]=2*t+(A<0);}}
		}
		for(int i=0;i<W*H;i++)if(I[i]>=0)seen[I[i]]++;
		free(Q);free(Z);free(I);
	}
}
