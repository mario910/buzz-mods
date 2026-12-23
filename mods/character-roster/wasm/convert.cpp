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
static U hash(const char *s) {
    U crc=~0u;
    while (*s) {
        crc^=*s++;
        for (int j=0;j<8;j++) crc=(crc>>1)^((0-(crc&1))&0xedb88320);
    }
    return crc;
}
static U half(float x) {
    // All normal components lie in [-1.01,1.01].
    U v=__builtin_bit_cast(U,x), sign=(v>>16)&32768;
    v&=0x7fffffff;
    if (v<0x38800000) return sign;
    return sign|((v-0x38000000+4095+((v>>13)&1))>>13);
}
static U geom(Buffer a,Buffer d,Buffer out,U costume) {
    check(a.u(0)==13 && a.u(96)==22 && a.u(100)==424 && d.u(0)==0x10102);
    const U sk=88+a.u(104), bind=88+a.u(108);
    check(a.u(sk)==0x45533030 && a.h(sk+12)==85 && a.u(sk+8)==0x13b0);
    const byte materials[]={12,12,12,11,7,2,2,2,6,4,9,9,9,9,10,10,3,9,9,9};
    const byte order[]={0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,18,19,20,21};
    const byte alt[]={8,9,10,11,12,13,14,15,16,17,1,2,3,4,18,19,0,7,6,5};
    out.copy(0,d,0,432);
    out.W(68,a.u(52)); out.W(156,a.u(92));
    out.W(160,20); out.W(164,512-152);
    auto mesh=out.tail(512);
    U cursor=align(16+20*128,128);
    for (U j=0;j<20;j++) {
        U index=costume==4 ? alt[j] : order[j];
        out.W(432+j*4,materials[j]);
        auto t=a.slice(528+128*index,128);
        U p=16+128*j,v=t.h(8),r=512+t.u(24),skin=512+t.u(60);
        check(v && v<=1024 && skin>=r && t.b(0)==4);
        U count=t.h(52)/8;
        if (count>(skin-r)/28) count=(skin-r)/28;
        check(count && count<=v);
        mesh.W(p,0x840000ff|(t.b(1)<<16)); mesh.W(p+4,0xffff3100);
        mesh.copy(p+8,t,8,8);
        mesh.W(p+16,cursor); mesh.H(p+20,t.h(20));
        mesh.copy(cursor,a,512+t.u(16),t.h(20)); cursor=align(cursor+t.h(20));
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
        mesh.copy(p+52,t,44,8); mesh.H(p+60,v*8);
        mesh.W(p+64,cursor); mesh.W(p+68,t.u(64)); mesh.W(p+72,t.u(68)+32);
        for (U i=0;i<v;i++) {
            U w=skin+(i<count ? i : 0)*8;
            U pairs[4]={};
            for (U x=0;x<4;x++) {
                U item=a.h(w+x*2);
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
    mesh.W(0,20); mesh.W(4,16); mesh.W(8,122); mesh.W(12,cursor);
    mesh.W(cursor,4); mesh.W(cursor+4,12); cursor+=8;
    const byte offsets[]={16,24,28,64,108,112};
    for (U i=0;i<20;i++) for (U offset:offsets) {
        mesh.W(cursor,16+i*128+offset); cursor+=4;
    }
    cursor=512+align(cursor);
    out.W(168,cursor-152);
    out.copy(cursor,a,sk,0x13b0);
    auto es=out.slice(cursor,0x13b0);
    es.B(3,'1'); es.W(40,0x1222);
    es.W(28+es.u(28)+21*4,hash("RigHead"));
    es.W(28+es.u(28)+13*4,hash("Rig_Spine3"));
    for (U i=0;i<85;i++) {
        U p=432+i*48;
        if (i && costume==4) continue;
        if (i) {
            U parent=es.h(0x11a0+i*2);
            check(parent<85);
            U q=sk+432+parent*48;
            float x=-a.f(q),y=-a.f(q+4),z=-a.f(q+8),w=a.f(q+12);
            float l=a.f(sk+p),m=a.f(sk+p+4),n=a.f(sk+p+8),o=a.f(sk+p+12);
            es.F(p,w*l+x*o+y*n-z*m);
            es.F(p+4,w*m+y*o+z*l-x*n);
            es.F(p+8,w*n+z*o+x*m-y*l);
            es.F(p+12,w*o-x*l-y*m-z*n);
            l=a.f(sk+p+16)-a.f(q+16); m=a.f(sk+p+20)-a.f(q+20); n=a.f(sk+p+24)-a.f(q+24);
            float dx=2*(y*n-z*m),dy=2*(z*l-x*n),dz=2*(x*m-y*l);
            es.F(p+16,l+w*dx+y*dz-z*dy);
            es.F(p+20,m+w*dy+z*dx-x*dz);
            es.F(p+24,n+w*dz+x*dy-y*dx);
            continue;
        }
        es.F(p,-a.f(sk+p+4)); es.F(p+4,a.f(sk+p));
        es.F(p+8,a.f(sk+p+12)); es.F(p+12,-a.f(sk+p+8));
        for (U k=0;k<3;k++) {
            float x=a.f(sk+p+16+4*k)-(i ? a.f(sk+448+4*k) : 0.f);
            es.F(p+16+4*k,k<2 ? -x : x);
        }
    }
    cursor+=0x13b0; out.W(172,cursor-152);
    for (U i=0;i<85;i++) for (U y=0;y<3;y++) for (U x=0;x<4;x++) {
        out.W(cursor,a.u(bind+64*i+16*x+4*y)^(x<2 ? 0x80000000 : 0)); cursor+=4;
    }
    out.W(52,cursor);
    auto tail=d.tail(d.u(52)); out.copy(cursor,tail,0,tail.n);
    U node=a.u(44);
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
static U clip(Buffer a,Buffer b,Buffer es) {
    U n=a.h(18), joints=a.h(14);
    check(a.u(0)==0x45413031 && joints==85 && n>0 && n<=64);
    U ids[8]={},c[8]={},at=80;
    for (U i=0;i<8;i++) {
        c[i]=a.h(22+2*i);
        check(c[i]<=joints && ((i&2)==0 || !c[i]));
        ids[i]=at; at+=2*align(c[i],i==0 ? 8 : 4);
    }
    check(c[0]+c[4]==joints && c[1]+c[5]==joints);
    U r=c[4],t=c[5],rot=60+a.u(60),trans=64+a.u(64);
    int order[85]={}; U kept=0;
    b.copy(0,a,0,76); b.B(3,'3');
    b.H(22,0); b.H(30,joints);
    for (U i=0;i<c[1];i++) {
        U joint=a.h(ids[1]+i*2);
        check(joint<joints);
        bool keep=joint==0;
        for (U k=0;k<3;k++)
            keep|=__builtin_fabsf(a.f(trans+i*12+4*k)-es.f(432+joint*48+16+4*k))>0.002f;
        if (keep) {
            b.H(96+kept*2,joint);
            order[kept++]=i;
        }
    }
    b.H(24,kept);
    at=96+2*kept;
    while (at%8) { b.H(at,joints); at+=2; }
    int channel[85]={};
    for (U i=0;i<joints;i++) {
        bool constant=i<c[0];
        U j=constant ? i : i-c[0];
        U joint=a.h(ids[constant ? 0 : 4]+2*j);
        check(joint<joints && !channel[joint]);
        channel[joint]=constant ? -int(j+1) : int(j+1);
        b.H(at,i); at+=2;
    }
    while (at%8) { b.H(at,joints); at+=2; }
    b.copy(at,a,ids[5],align(t,4)*2); at=align(at+align(t,4)*2);
    b.W(60,at-60); b.W(64,at-64);
    for (U i=0;i<kept;i++) {
        b.copy(at,a,trans+order[i]*12,12);
        if (!b.h(96+2*i)) rotate(b,at,true);
        at+=12;
    }
    at=align(at);
    U table=at, times=at+n*8, srcTable=52+a.u(52), srcTimes=56+a.u(56);
    b.W(68,at-68); b.W(72,at-72); b.W(52,at-52); b.W(56,times-56);
    b.copy(times,a,srcTimes,n*4); at=align(times+n*4);
    check(at<=0x3c0); b.H(12,at);
    U prev=0;
    for (U j=0;j<n;j++) {
        U frames=a.h(srcTimes+4*j+2), p=a.u(srcTable+8*j+4);
        check(frames<=128);
        U marker=p+align(r*6+t*12,4), bits=marker+8;
        U nr=frames ? a.h(marker) : 0, nt=frames ? a.h(marker+2) : 0;
        U srcKeys=bits+((r+t)*frames+7)/8;
        U base=at+16, mask=base+align(joints*6+t*12,4);
        U keys=mask+((joints+t)*frames+7)/8;
        if (j) {
            U bytes=align(mask-prev);
            check(bytes<=8192);
            b.W(table+8*(j-1),bytes);
        }
        b.W(table+8*j+4,at);
        b.H(at,joints*6); b.H(at+2,t*12); b.H(at+4,2);
        b.H(at+8,nr*6); b.H(at+10,nt*12);
        U begin=keys;
        for (U i=0;i<joints+t;i++) {
            bool translation=i>=joints;
            U dst=base+(translation ? joints*6+(i-joints)*12 : i*6);
            bool root=translation ? !a.h(ids[5]+2*(i-joints)) : i==0;
            if (!translation && channel[i]<0) {
                b.copy(dst,a,rot+6*(-channel[i]-1),6);
                if (root) rotate(b,dst,false);
                continue;
            }
            U src=translation ? r+i-joints : channel[i]-1;
            U width=translation ? 12 : 6;
            b.copy(dst,a,p+(translation ? r*6+(i-joints)*12 : src*6),width);
            if (root) rotate(b,dst,translation);
            for (U k=0;k<frames;k++) {
                U bit=src*frames+k;
                if (!(a.b(bits+bit/8)&(128>>(bit%8)))) continue;
                bit=i*frames+k;
                b.B(mask+bit/8,b.b(mask+bit/8)|(128>>(bit%8)));
                b.copy(keys,a,srcKeys,width);
                if (root) rotate(b,keys,translation);
                keys+=width; srcKeys+=width;
            }
        }
        check(keys-begin==nr*6+nt*12);
        b.H(at+12,align(keys,4)-keys); b.H(at+14,align(keys)-align(keys,4));
        prev=at; at=align(keys);
    }
    return at;
}
static U anim(Buffer a,Buffer d,Buffer es,Buffer out) {
    check(a.u(0)==6 && a.h(4)==53 && d.u(0)==0x10200 && d.h(4)==53);
    // Same-name Quiz TV clips in Quiz World order. Alternate hold/choice
    // reuse the base action. The four OTE slots use countdown/losing clips.
    const byte map[]={0,1,2,3,4,5,5,6,7,8,9,9,10,13,14,15,20,21,22,23,24,25,26,27,28,29,14,21,13,15,31,32,33,34,36,37,39,40,41,42};
    U at=52*48+24;
    out.copy(0,d,0,at); out.H(4,52); out.H(6,at);
    for (U i=0;i<52;i++) {
        at=align(at,128);
        U p=24+i*48;
        out.W(p+20,at-p);
        if (i<40) {
            U start=8+map[i]*32;
            at+=clip(a.tail(start+a.u(start+20)),out.tail(at),es);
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
    if (input.b(0)=='M') return result(out.ptr,geom(source,donor,out,input.b(9+n+m)));
    check(input.b(0)=='A');
    auto model=input.tail(9+n+m);
    return result(out.ptr,anim(source,donor,model.tail(152+model.u(168)),out));
}
