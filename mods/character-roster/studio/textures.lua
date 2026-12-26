-- SEGS and ETE containers. Numeric offsets below are zero based.
local pack,unpack=string.pack,string.unpack
local function read(data)
    if data:sub(1,4)~="segs" then return data end
    local version,count,total,size=unpack(">I2I2I4I4",data,5)
    assert(version==4 and count<=512 and total<=32*1024*1024 and size==#data,"Invalid SEGS")
    local blocks={}
    for i=0,count-1 do
        local n,raw,off=unpack(">I2I2I4",data,17+8*i)
        local pos=off&~1
        local b=data:sub(pos+1,pos+(n==0 and 65536 or n))
        if off&1==1 then b=Studio.inflateRaw(b) end
        assert(#b==(raw==0 and 65536 or raw),"SEGS size mismatch")
        blocks[i+1]=b
    end
    local out=table.concat(blocks)
    assert(#out==total)
    return out
end
local function pad(data,n,byte)
    return data..string.rep(string.char(byte or 0),(-#data)%n)
end
local function compress(data)
    local n=(#data+65535)//65536
    local header,body={},{}
    local at=(16+n*8+15)&~15
    for i=1,n do
        local b=data:sub(1+(i-1)*65536,i*65536)
        local c=Studio.deflateRaw(b)
        local use=#c<#b
        if not use then c=b end
        header[i]=pack(">I2I2I4",#c%65536,#b%65536,at+(use and 1 or 0))
        body[i]=pad(c,16)
        at=at+#body[i]
    end
    return pad(pack(">c4I2I2I4I4","segs",4,n,#data,at)..table.concat(header),16)..table.concat(body)
end
local function entries(data,stride)
    local version,n,dir=unpack(">I4I2I2",data)
    assert(dir==(n+1)*stride-8 and n<256)
    local t={}
    for i=0,n-1 do
        local p=(i+1)*stride
        local key,delta=unpack(">I4I4",data,p-3)
        local start=p-8+delta
        local size=unpack(">I4",data,start+21)
        assert(start+128+size<=#data)
        t[i]={key=key,fmt=data:sub(start+25,start+48),pixels=data:sub(start+129,start+128+size)}
    end
    return t
end
local function encode(rows)
    local count=#rows+1
    local dir,body={},{}
    local size=(count+1)*32-8
    local at=(size+127)&~127
    for i=0,count-1 do
        local t=rows[i]
        local n=#t.pixels
        local chunk=pad(pack(">I4I4I4I4I4I4",0x01040100,(n+127)&~127,1,0,128,n)..t.fmt,128,80)..pad(t.pixels,128,238)
        dir[i+1]=string.rep("\0",20)..pack(">I4I4",t.key,at-(i+1)*32+8)..(i<count-1 and string.rep("\0",4) or "")
        body[i+1]=chunk
        at=at+#chunk
    end
    return compress(pad(pack(">I4I2I2",65536,count,size)..table.concat(dir),128)..table.concat(body))
end
local function decode(data) return entries(read(data),32) end
local function portraits(hash,actors,graphics)
    local file="Global/GRAPHICS/BZ3_GUI/ContSel.ete"
    local rows=decode(assert(Studio.read("game","GLOBAL.PAK",file)))
    local wanted={}
    for _,actor in ipairs(actors) do
        if not actor.stock then
            local source=actor.source
            wanted[source]=wanted[source] or {}
            local prefix=actor.music and "MUM_GUI_" or "BZ3_GUI_"
            for i,id in ipairs({"CONT_SEL_%s","CONT_SEL_%s_OFF","COSTUME_SEL_%s","COSTUME_SEL_%s_A","COSTUME_SEL_%s_B","COSTUME_SEL_%s_C"}) do
                if i<6 or not actor.music then
                    wanted[source][hash(prefix..id:format(actor.portrait:upper())..".GTF")]=true
                end
            end
        end
    end
    for _,source in ipairs({"previous","qtv_eu","qtv_us","umq"}) do
        if wanted[source] then
            local stride=source:match("^qtv") and 16 or 32
            local other=entries(read(graphics(source,file)),stride)
            for i=0,#other do
                local v=other[i]
                if wanted[source][v.key] then
                    rows[#rows+1]=v
                    wanted[source][v.key]=nil
                end
            end
            assert(not next(wanted[source]),"Missing portraits in "..source)
        end
    end
    Studio.write("GLOBAL.PAK",file,encode(rows))
end
local families=Studio.include("studio/materials.lua")
local function u(s,p) return (unpack(">I4",s,p+1)) end
local function replace(s,p,n) return s:sub(1,p)..pack(">I4",n)..s:sub(p+5) end
local function blocks(data,base)
    local n=unpack(">I2",data,5)
    assert(n<64)
    local result={}
    for i=0,n-1 do
        local at=u(data,base+4*i)
        local block=data:sub(at+1,i==n-1 and #data or u(data,base+4*i+4))
        result[u(block,4)]=block
    end
    return result
end
local function convert(src,qw,model,hash)
    local tv,original=entries(read(src("ete")),16),entries(read(qw("ete")),32)
    local textures,used,rows={},{},{}
    for i=0,#tv do textures[tv[i].key]=tv[i] end
    for i=0,#original do textures[original[i].key]=original[i] end
    local function use(key,normal)
        if not used[key] then
            local v=assert(textures[key])
            if normal and v.fmt:byte()==136 then v.pixels=Studio.wasm("studio/convert.wasm","N"..v.pixels) end
            rows[used.count or 0]=v
            used.count=(used.count or 0)+1
            used[key]=true
        end
    end
    local source=blocks(read(src("ema")),8)
    local base=read(qw("ema"))
    local templates=blocks(base,24)
    local root=u(model,32)
    local nm=unpack(">I2",model,root+11)
    assert(nm>0 and nm<=22)
    local headers,body,flags={},{},{}
    local at=(24+4*nm+15)&~15
    for i=0,nm-1 do
        local key=u(model,root+u(model,root+12)+8*i+4)
        local block=assert(source[key])
        local shader=u(block,28)
        local family=assert(families[shader],("Unknown TV shader %08x"):format(shader))
        local template=assert(templates[family[2]])
        local mat=replace(template,4,key)
        local refs={}
        for p=0,#block-4,4 do
            local id=u(block,p)
            if textures[id] then refs[#refs+1]=id end
        end
        for k=3,#family do
            local offset,role=table.unpack(family[k])
            local id=refs[role] or u(template,offset)
            if (family[1]=="cloth" or family[1]=="cloth2" or family[1]=="face") and k==5 then
                local skin=family[1]=="face"
                id=hash(skin and "CRE_SKIN_SPEC" or "CRE_CLOTH_SPEC")
                local alpha=skin and 192 or 255
                local colour=skin and 0x6c7f or 0xa5bf
                textures[id]={key=id,fmt=string.char(136,3)..original[0].fmt:sub(3,8)..pack(">I2I2",4,4)..original[0].fmt:sub(13),
                    pixels=pack("<BBxxxxxxI2I2I4",alpha,alpha,colour,colour,0):rep(3)}
            end
            use(id,offset==0x264 or (family[1]=="nodiff" and offset==0x244))
            mat=replace(mat,offset,id)
        end
        flags[i+1]=string.char(family[1]=="pie" and 0 or 1)
        headers[i+1]=pack(">I4",at)
        body[i+1]=mat
        at=at+#mat
    end
    local ema=pad(base:sub(1,4)..pack(">I2",nm)..base:sub(7,24)..table.concat(headers),16)..table.concat(body)
    return encode(rows),ema,table.concat(flags)
end
return {preview=function(data,stride) return entries(read(data),stride) end,convert=convert,portraits=portraits,decode=decode,encode=encode}
