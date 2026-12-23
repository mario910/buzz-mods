// Ultimate Music Quiz to Quiz World, adapted from eftsev's emo_convert.py
// and skins_build.py (MIT). Offsets are relative to the owning record.
static U materialName(Buffer names,U value) {
    for (U i=0;i<names.n;i+=8)
        if (names.u(i)==value) return names.u(i+4);
    return value;
}

static U musicMesh(Buffer a,Buffer knight,Buffer out,Buffer config) {
    check(a.u(0)==0x10602 && knight.u(0)==0x10102);
    Buffer mesh=a.tail(a.u(a.u(16))),s=mesh.tail(96);
    U count=mesh.u(8)&0xffffff;
    U start=s.u(24),segments=s.u(12),sk=s.u(16),inv=s.u(20);
    check(count && count<=128 && start<segments && segments<sk && sk<inv && inv<s.n);
    auto es=s.slice(sk,inv-sk);
    U len=es.u(4),nj=es.h(16);
    check(es.u(0)==0x45533032 && !es.u(8) && len>=64 && len<=es.n && nj && nj<256);
    U end=inv+48*nj;
    U matrix=align(144+8*count);
    if (matrix<320) matrix=320;
    U chunk=64+matrix+48;
    // Maintain original segment alignment within a disc sector.
    chunk+=((s.at(start)-a.ptr)-chunk)&2047;
    U node=align(chunk+end-start,128);
    out.copy(0,knight,0,48);
    out.W(48,64); out.W(52,node);
    auto dst=out.tail(64);
    dst.copy(0,mesh,0,64);
    dst.W(64,144); dst.W(68,matrix);
    dst.F(84,mesh.f(40)+mesh.f(56));
    dst.copy(88,s,0,12);
    for (U k=12;k<=24;k+=4) dst.W(88+k,chunk-152+s.u(k)-start);
    dst.copy(144,mesh,mesh.u(64),8*count);
    for (U i=148;i<144+count*8;i+=8) dst.W(i,materialName(config.tail(1),dst.u(i)));
    dst.copy(matrix,mesh,mesh.u(68),48);
    out.copy(chunk,s,start,end-start);

    auto rig=out.slice(chunk+sk-start,len);
    rig.W(0,0x45533031); rig.W(4,len-16-es.u(12)); rig.W(8,len-16);
    rig.copy(12,es,16,8);
    for (U i=20;i<44;i+=4) rig.W(i,es.u(i+4)-12);
    rig.W(44,0);
    rig.copy(48,es,64,len-64);
    for (U i=len-16;i<len;i+=4) rig.W(i,0);
    check(rig.u(4)==28+rig.u(28) && rig.u(4)+nj*4<=len-16);

    auto camera=knight.tail(knight.u(52));
    out.copy(node,camera,0,camera.n);
    check(a.u(8)<=32);
    for (U j=0;j<a.u(8);j++) {
        auto names=a.tail(a.u(a.u(20)+4*j)).tail(512);
        for (U p=end+4;p+72<=s.n;p+=4) {
            if (s.u(p)!=0x45fa0000 || s.u(p+4)!=0x41200000 || s.u(p-4)!=names.u(12)) continue;
            out.W(node+4,names.u(4));
            for (U i=0;i<4;i++) out.W(node+60+i*8,names.u(i*4));
            if (config.b(0)==46) {
                out.F(node+524,0); out.F(node+540,150); out.F(node+556,134);
            } else {
                out.copy(node+512,s,p+8,64);
                // Keep General's face below the helmet in the score panel.
                if (config.b(0)==39) out.F(node+556,out.f(node+556)-7);
            }
            return node+camera.n;
        }
    }
    __builtin_trap();
}

static U musicMaterials(Buffer a,Buffer names,Buffer out) {
    U count=a.h(4);
    check(a.u(0)==0x20200 && count && count<=128);
    out.copy(0,a,0,24); out.W(0,0x20100);
    U pos=align(24+4*count);
    for (U i=0;i<count;i++) {
        U p=a.u(32+4*i),end=i+1<count ? a.u(36+4*i) : a.n;
        check(end>p && end<=a.n);
        while (end>p && !a.b(end-1)) --end;
        check(end>=p+8);
        out.W(24+4*i,pos);
        out.copy(pos,a,p,end-p);
        auto block=out.slice(pos,align(end-p));
        block.W(4,materialName(names,block.u(4)));
        for (U k=8;k+4<end-p;k+=4) {
            if (block.u(k)==0x0c000000 && block.u(k+4)==0x5878) block.W(k+4,0x9400);
            else if (!block.u(k) && !block.u(k-8) && (block.h(k+6)==0x5878 || (k%16==8 && block.h(k+6)==0x5478))) {
                block.W(k,0x0f000000); block.H(k+6,0x9400);
            }
        }
        pos+=align(end-p);
    }
    return pos;
}
