// Quiz TV -> Quiz World. Adapted from eftsev's tvemo, tvclip and tvean (MIT).
#include "buzz.h"
using namespace buzz;
using U = uint32_t;
using Wide = uint64_t;
static void check(bool valid) { if (!valid) __builtin_trap(); }
static U align(U n,U a=16) { return (n+a-1)&~(a-1); }
struct Buffer {
    byte *ptr;
    U n;
    byte *at(U p,U len=1) const {
        check(p<=n && len<=n-p);
        return ptr+p;
    }
    Buffer slice(U p,U len) const { return {at(p,len),len}; }
    Buffer tail(U p) const { return slice(p,n-p); }
    U b(U p) const { return *at(p); }
    U h(U p) const { return b(p)*256+b(p+1); }
    U u(U p) const { return h(p)*65536+h(p+2); }
    float f(U p) const { return __builtin_bit_cast(float,u(p)); }
    void B(U p,U x) { *at(p)=x; }
    void H(U p,U x) { B(p,x>>8); B(p+1,x); }
    void W(U p,U x) { H(p,x>>16); H(p+2,x); }
    void F(U p,float x) { W(p,__builtin_bit_cast(U,x)); }
    void copy(U p,Buffer x,U src,U len) {
        auto dst=at(p,len),s=x.at(src,len);
        for (U j=0;j<len;j++) dst[j]=s[j];
    }
};
static U half(float x) {
    // All normal components lie in [-1.01,1.01].
    U v=__builtin_bit_cast(U,x), sign=(v>>16)&32768;
    v&=0x7fffffff;
    if (v<0x38800000) return sign;
    return sign|((v-0x38000000+4095+((v>>13)&1))>>13);
}
struct Rig {
    U count=0,n=0,poses=0;
    U parent[128]={},old[128]={},id[128]={};
    bool drop[128]={};
    static U vertexCount(Buffer w) {
        U count=w.n/8;
        if (count && w.b(w.n-8)+w.b(w.n-6)+w.b(w.n-4)+w.b(w.n-2)!=255) count--;
        return count;
    }
    void read(Buffer a,U sk,U seg,U num) {
        count=a.h(sk+12);
        check(count && count<=128);
        poses=20+a.u(sk+20);
        U par=sk+24+a.u(sk+24);
        U weight[128]={},children[128]={};
        for (U j=1;j<count;j++) {
            parent[j]=a.h(par+j*2); check(parent[j]<j); children[parent[j]]++;
        }
        for (U i=0;i<num;i++) {
            auto t=a.tail(seg+16+i*128);
            auto w=a.slice(seg+t.u(60),t.h(52));
            for (U k=0,kend=vertexCount(w)*8;k<kend;k+=2) if (w.b(k)) {
                U bone=global(t,w.b(k+1)); check(bone<count);
                weight[bone]+=w.b(k);
            }
        }
        for (U left=count;left>88;--left) {
            U best=0;
            for (U j=1;j<count;j++) if (!drop[j] && !children[j] &&
                (!best || weight[j]<weight[best])) best=j;
            check(best);
            drop[best]=true; children[parent[best]]--;
            weight[parent[best]]+=weight[best];
        }
        for (U j=0;j<count;j++) {
            if (drop[j]) id[j]=id[parent[j]];
            else { old[n]=j; id[j]=n++; }
        }
    }
    static U global(Buffer t,U index) {
        U first=t.h(48)/48;
        return index<first ? t.h(44)/48+index : t.h(46)/48+index-first;
    }
    U skeleton(Buffer a,U sk,Buffer es,U bind) {
        // World-space joints land at the origin under their inverse bind.
        // Some rigs store local transforms in every outfit.
        U matches=0;
        for (U j=0;j<count;j++) {
            U src=sk+poses+j*48+16;
            bool ok=true;
            for (U k=0;k<12;k+=4) {
                U row=bind+64*j+k;
                float residual=a.f(row+48);
                for (U h=0;h<3;h++) residual+=a.f(row+16*h)*a.f(src+4*h);
                ok &= __builtin_fabsf(residual)<0.1f;
            }
            matches+=ok;
        }
        check(matches==count || matches*2<count);
        bool done[128]={}; U pos=48,left=n;
        while (left) {
            U row[4]={},m=0;
            for (U j=0;j<n && m<4;j++) if (!done[j] && (!j || done[id[parent[old[j]]]])) row[m++]=j;
            check(m);
            for (U k=0;k<4;k++) {
                U j=row[k<m ? k : m-1];
                es.H(pos,j); es.H(pos+2,j ? id[parent[old[j]]] : 65535);
                pos+=4; done[j]=true;
            }
            left-=m;
        }
        U par=pos+n*48,names=align(par+n*2),end=align(names+n*4);
        es.W(0,0x45533031); es.W(4,names); es.W(8,end); es.H(12,n); es.H(16,(pos-48)/16);
        es.W(20,pos-20); es.W(24,par-24); es.W(28,names-28);
        es.W(32,names+n*4-32); es.W(36,names+n*4-36); es.W(40,par+n*2-40);
        for (U i=0;i<n;i++) {
            U j=old[i],p=pos+i*48,src=sk+poses+j*48;
            es.H(par+i*2,i ? id[parent[j]] : 65535);
            es.W(names+4*i,a.u(sk+a.u(sk+4)+j*4));
            es.copy(p,a,src,48);
            if (!i) {
                es.F(p,-a.f(src+4)); es.F(p+4,a.f(src));
                es.F(p+8,a.f(src+12)); es.F(p+12,-a.f(src+8));
                es.F(p+16,-a.f(src+16)); es.F(p+20,-a.f(src+20));
            } else if (matches==count) {
                U q=sk+poses+parent[j]*48;
                float x=-a.f(q),y=-a.f(q+4),z=-a.f(q+8),w=a.f(q+12);
                float l=a.f(src),m=a.f(src+4),v=a.f(src+8),o=a.f(src+12);
                es.F(p,w*l+x*o+y*v-z*m); es.F(p+4,w*m+y*o+z*l-x*v);
                es.F(p+8,w*v+z*o+x*m-y*l); es.F(p+12,w*o-x*l-y*m-z*v);
                l=a.f(src+16)-a.f(q+16); m=a.f(src+20)-a.f(q+20); v=a.f(src+24)-a.f(q+24);
                float dx=2*(y*v-z*m),dy=2*(z*l-x*v),dz=2*(x*m-y*l);
                es.F(p+16,l+w*dx+y*dz-z*dy);
                es.F(p+20,m+w*dy+z*dx-x*dz);
                es.F(p+24,v+w*dz+x*dy-y*dx);
            }
        }
        return end;
    }
};
static U geom(Buffer a,Buffer d,Buffer out,Buffer config) {
    U root=a.u(32),s=root+40,seg=s+a.u(s+12),sk=s+a.u(s+16),bind=s+a.u(s+20);
    U num=a.u(s+8),nm=a.h(root+10);
    check(a.u(0)==13 && num<=32 && nm<=22 && d.u(0)==0x10102 && a.u(sk)==0x45533030);
    Rig rig; rig.read(a,sk,seg,num);
    out.copy(0,d,0,432);
    out.W(68,a.u(root+4)); out.W(156,a.u(s+4)); out.H(74,nm);
    out.copy(208,a,root+a.u(root+12),8*nm);
    U total=0,indices[32]={};
    for (U i=0;i<num;i++) {
        U mat=a.u(s+a.u(s+24)+4*i);
        check(mat<nm);
        if (!config.b(mat)) continue;
        out.W(432+total*4,mat);
        indices[total++]=i;
    }
    check(total);
    U start=align(432+4*total,128);
    out.W(160,total); out.W(164,start-152);
    auto mesh=out.tail(start);
    U cursor=align(16+total*128,128);
    for (U j=0;j<total;j++) {
        auto t=a.slice(seg+16+128*indices[j],128);
        U p=16+128*j,v=t.h(8),r=seg+t.u(24),skin=seg+t.u(60);
        check(v && v<=1024 && skin>=r && t.b(0)==4);
        U count=Rig::vertexCount(a.slice(skin,t.h(52)));
        if (count>(skin-r)/28) count=(skin-r)/28;
        check(count && count<=v);
        mesh.W(p,0x840000ff|(t.b(1)<<16)); mesh.W(p+4,0xffff3100);
        mesh.copy(p+8,t,8,8);
        mesh.W(p+16,cursor); mesh.H(p+20,t.h(20));
        mesh.copy(cursor,a,seg+t.u(16),t.h(20)); cursor=align(cursor+t.h(20));
        mesh.W(p+24,cursor); mesh.W(p+28,cursor+12*v);
        mesh.H(p+32,12*v); mesh.H(p+38,16*v);
        for (U i=0;i<v;i++) {
            U src=r+(i<count ? i : 0)*28, dst=cursor+i*12;
            mesh.W(dst,a.u(src)^0x80000000); mesh.W(dst+4,a.u(src+4)^0x80000000);
            mesh.W(dst+8,a.u(src+8));
            U n=a.u(src+12);
            dst=cursor+12*v+i*16;
            mesh.H(dst,half(-(int(n<<21)>>21)/1023.f));
            mesh.H(dst+2,half(-(int(n<<10)>>21)/1023.f));
            mesh.H(dst+4,half((int(n)>>22)/511.f));
            mesh.W(dst+6,a.u(src+24)); mesh.W(dst+10,a.u(src+16)^0x80008000);
            mesh.H(dst+14,a.h(src+20));
        }
        cursor+=v*28;
        mesh.H(p+56,rig.n*48); mesh.H(p+60,v*8);
        mesh.W(p+64,cursor); mesh.W(p+68,49152); mesh.W(p+72,t.u(68)+32);
        for (U i=0;i<v;i++) {
            U w=skin+(i<count ? i : 0)*8;
            U pairs[4]={};
            for (U x=0;x<4;x++) {
                U item=a.h(w+x*2);
                if (item>>8) {
                    U joint=Rig::global(t,item&255);
                    check(joint<rig.count);
                    item=(item&0xff00)|rig.id[joint];
                } else item=0;
                for (U k=0;k<4;k++) if ((item>>8)>(pairs[k]>>8)) {
                    U tmp=pairs[k]; pairs[k]=item; item=tmp;
                }
            }
            for (U x=0;x<4;x++) mesh.H(cursor+2*x,pairs[x]);
            cursor+=8;
        }
        mesh.W(p+108,cursor); mesh.W(p+112,cursor+32);
        mesh.W(p+120,32); mesh.W(p+124,0x300000);
        mesh.W(cursor,0x03100300); mesh.W(cursor+8,0x00030302); mesh.W(cursor+12,0x06020000);
        mesh.W(cursor+16,0x06030205); mesh.W(cursor+20,0x04080000);
        mesh.W(cursor+24,0x0a030303); mesh.W(cursor+28,0x060e0000);
        mesh.copy(cursor+32,d,0x3500,48); cursor+=80;
    }
    mesh.W(0,total); mesh.W(4,16); mesh.W(8,2+6*total); mesh.W(12,cursor);
    mesh.W(cursor,4); mesh.W(cursor+4,12); cursor+=8;
    const byte offsets[]={16,24,28,64,108,112};
    for (U i=0;i<total;i++) for (U offset:offsets) {
        mesh.W(cursor,16+i*128+offset); cursor+=4;
    }
    cursor=start+align(cursor);
    out.W(168,cursor-152);
    cursor+=rig.skeleton(a,sk,out.tail(cursor),bind);
    out.W(172,cursor-152);
    for (U i=0;i<rig.n;i++) for (U y=0;y<3;y++) for (U x=0;x<4;x++) {
        out.W(cursor,a.u(bind+64*rig.old[i]+16*x+4*y)^(x<2 ? 0x80000000 : 0)); cursor+=4;
    }
    out.W(52,cursor);
    auto tail=d.tail(d.u(52)); out.copy(cursor,tail,0,tail.n);
    U node=a.u(32+4*a.u(8));
    check(a.u(node+12)==0x280);
    out.W(cursor+4,a.u(node+4)); out.W(cursor+56,a.u(node+4));
    out.W(cursor+0x54,a.u(node+0x44));
    return cursor+tail.n;
}
// Repack EA01 keys, preserving sparse key masks and moving constant rotations
// to the base of each set (tvean.fit_header). Prune bind-pose translations.
static void rotate(Buffer b,U p,bool translation) {
    if (translation) {
        b.W(p,b.u(p)^0x80000000); b.W(p+4,b.u(p+4)^0x80000000);
        return;
    }
    Wide raw=Wide(b.u(p))<<16 | b.h(p+4);
    // Multiplication by a Z half-turn is a signed permutation. The omitted
    // component stays the largest, so no unpacking to float is necessary.
    int v[4]={};
    U omitted=raw&3, shift=32;
    for (U j=0;j<4;j++) if (j!=omitted) {
        v[j]=int((raw>>shift)&32767)-16384; shift-=15;
    }
    int w[]={-v[1],v[0],v[3],-v[2]};
    int sign=(omitted==1 || omitted==2) ? -1 : 1;
    omitted^=1; raw=omitted; shift=32;
    for (U j=0;j<4;j++) if (j!=omitted) {
        int value=16384+sign*w[j];
        raw|=Wide(value>32767 ? 32767 : value)<<shift;
        shift-=15;
    }
    b.W(p,raw>>16); b.H(p+4,raw);
}
static U clip(Buffer a,Buffer b,Buffer es,const Rig &rig) {
    U n=a.h(18),joints=a.h(14);
    check(a.u(0)==0x45413031 && joints==rig.count && n>0 && n<=64);
    U ids[8]={},c[8]={},at=80;
    for (U i=0;i<8;i++) {
        c[i]=a.h(22+2*i);
        check(c[i]<=joints && ((i&2)==0 || !c[i]));
        ids[i]=at; at+=2*align(c[i],i==0 ? 8 : 4);
    }
    U r=c[4],t=c[5],rot=60+a.u(60),trans=64+a.u(64),pose=20+es.u(20);
    U order[128]={},kept=0;
    b.copy(0,a,0,76); b.B(3,'3'); b.H(14,rig.n);
    b.H(22,0);
    for (U i=0;i<c[1];i++) {
        U joint=a.h(ids[1]+i*2);
        check(joint<joints);
        if (rig.drop[joint]) continue;
        U mapped=rig.id[joint];
        bool keep=joint==0;
        for (U k=0;k<3;k++)
            keep|=__builtin_fabsf(a.f(trans+i*12+4*k)-es.f(pose+mapped*48+16+4*k))>0.002f;
        if (keep) { b.H(96+kept*2,mapped); order[kept++]=i; }
    }
    b.H(24,kept); at=96+2*kept;
    while (at%8) { b.H(at,rig.n); at+=2; }
    struct Track { U source,constant; bool root; } tracks[256]={};
    U count=0,nr=0;
    for (U kind=4;kind<=5;kind++) {
        for (U joint=0;joint<joints;joint++) {
            if (rig.drop[joint]) continue;
            bool found=false;
            for (U k=0;k<c[kind];k++) if (a.h(ids[kind]+2*k)==joint) {
                check(count<256);
                tracks[count++]={kind==4 ? k : r+k,0,!joint};
                found=true; break;
            }
            if (!found && kind==4) {
                for (U k=0;k<c[0];k++) if (a.h(ids[0]+2*k)==joint) {
                    check(count<256);
                    tracks[count++]={0,rot+k*6,!joint}; found=true; break;
                }
            }
            if (found) { b.H(at,rig.id[joint]); at+=2; }
        }
        if (kind==4) nr=count;
        while (at%8) { b.H(at,rig.n); at+=2; }
    }
    U nt=count-nr;
    b.H(30,nr); b.H(32,nt);
    at=align(at); b.W(60,at-60); b.W(64,at-64);
    for (U i=0;i<kept;i++) {
        b.copy(at,a,trans+order[i]*12,12);
        if (!b.h(96+2*i)) rotate(b,at,true);
        at+=12;
    }
    at=align(at);
    U table=at,times=at+n*8,srcTable=52+a.u(52),srcTimes=56+a.u(56);
    b.W(68,at-68); b.W(72,at-72); b.W(52,at-52); b.W(56,times-56);
    b.copy(times,a,srcTimes,n*4); at=align(times+n*4);
    check(at<=0x3c0); b.H(12,at);
    U prev=0;
    for (U j=0;j<n;j++) {
        U frames=a.h(srcTimes+4*j+2),p=a.u(srcTable+8*j+4);
        check(frames<=128);
        U marker=p+align(r*6+t*12,4),bits=marker+8;
        U srcKeys=bits+((r+t)*frames+7)/8,offset[256]={};
        for (U i=0;i<r+t;i++) {
            offset[i]=srcKeys;
            for (U k=i*frames;k<(i+1)*frames;k++)
                if (a.b(bits+k/8)&(128>>(k%8))) srcKeys+=i<r ? 6 : 12;
        }
        U base=at+16,mask=base+align(nr*6+nt*12,4);
        U keys=mask+(count*frames+7)/8;
        if (j) {
            U bytes=align(mask-prev);
            check(bytes<=8192);
            b.W(table+8*(j-1),bytes);
        }
        b.W(table+8*j+4,at);
        b.H(at,nr*6); b.H(at+2,nt*12); b.H(at+4,(-nr*6)&3);
        U extra[2]={};
        for (U i=0;i<count;i++) {
            bool tr=i>=nr;
            U dst=base+(tr ? nr*6+(i-nr)*12 : i*6);
            Track track=tracks[i]; U src=track.source,width=tr?12:6;
            b.copy(dst,a,track.constant ? track.constant : p+(tr ? r*6+(src-r)*12 : src*6),width);
            if (track.root) rotate(b,dst,tr);
            if (track.constant) continue;
            U from=offset[src];
            for (U k=0;k<frames;k++) {
                U bit=src*frames+k;
                if (!(a.b(bits+bit/8)&(128>>(bit%8)))) continue;
                bit=i*frames+k;
                b.B(mask+bit/8,b.b(mask+bit/8)|(128>>(bit%8)));
                b.copy(keys,a,from,width);
                if (track.root) rotate(b,keys,tr);
                keys+=width; from+=width; extra[tr]+=width;
            }
        }
        b.H(at+8,extra[0]); b.H(at+10,extra[1]);
        b.H(at+12,align(keys,4)-keys); b.H(at+14,align(keys)-align(keys,4));
        prev=at; at=align(keys);
    }
    return at;
}
static U anim(Buffer a,Buffer d,Buffer es,Buffer out,Buffer config) {
    check(a.u(0)==6 && d.u(0)==0x10200 && d.h(4)==53);
    Rig rig;
    auto model=config.tail(40);
    U s=model.u(32)+40;
    check(model.u(s+8)<=32);
    rig.read(model,s+model.u(s+16),s+model.u(s+12),model.u(s+8));

    U at=52*48+24;
    out.copy(0,d,0,at); out.H(4,52); out.H(6,at);
    for (U i=0;i<52;i++) {
        at=align(at,128);
        U p=24+i*48;
        out.W(p+20,at-p);
        if (i<40) {
            U start=8+config.b(i)*32;
            at+=clip(a.tail(start+a.u(start+20)),out.tail(at),es,rig);
        } else {
            U begin=p+d.u(p+20),end=p+48+d.u(p+68);
            if (i<49) {
                U skeleton=p+d.u(p+24);
                U next=p+48+d.u(p+72);
                if (i<48) end=next;
                check(skeleton<begin && end>begin);
                out.W(p+24,at-p);
                out.copy(at,d,skeleton,begin-skeleton); at+=begin-skeleton;
                out.W(p+20,at-p);
            }
            out.copy(at,d,begin,end-begin); at+=end-begin;
        }
    }
    return at;
}
#include "music.h"
BUZZ_RUN {
    Buffer input{buzz::input(),size},out{reinterpret_cast<byte *>(32u<<20),32u<<20};
    if (input.b(0)=='N') {
        check((size-1)%16==0);
        for (U i=1;i<size;i+=16) {
            input.ptr[i+9]&=7;
            input.ptr[i+11]&=7;
        }
        return result(input.ptr+1,size-1);
    }
    U n=input.u(1),m=input.u(5);
    Buffer source=input.slice(9,n),donor=input.slice(9+n,m);
    if (input.b(0)=='U') return result(out.ptr,musicMesh(source,donor,out,input.tail(9+n+m)));
    if (input.b(0)=='E') return result(out.ptr,musicMaterials(source,donor,out));
    if (input.b(0)=='M') return result(out.ptr,geom(source,donor,out,input.tail(9+n+m)));
    check(input.b(0)=='A');
    auto model=input.tail(9+n+m);
    return result(out.ptr,anim(source,donor,model.tail(152+model.u(168)),out,model.tail(model.u(52)+0x290)));
}
