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
local function textures(source,donor)
    local tv,qw=entries(read(source),16),entries(read(donor),32)
    local slots={19,1,2,3,4,5,7,20,12,13,14,15,-1,10,6}
    local dir,body={},{}
    local at=512
    for i,slot in ipairs(slots) do
        local t=slot==-1 and qw[i-1] or tv[slot]
        local fmt,data=t.fmt,t.pixels
        if slot==3 or slot==12 or slot==15 then
            data=Studio.wasm("studio/convert.wasm","N"..data)
        end
        if i==3 or i==11 then
            local alpha,r,g=255,162,183
            if i==11 then alpha,r,g=192,109,140 end
            fmt=string.char(136,3)..fmt:sub(3,8)..pack(">I2I2",4,4)..fmt:sub(13)
            local colour=(r>>3)<<11 | (g>>2)<<5 | 31
            data=pack("<BBxxxxxxI2I2I4",alpha,alpha,colour,colour,0):rep(3)
        end
        local chunk=pad(pack(">I4I4I4I4I4I4",0x01040100,(#data+127)&~127,1,0,128,#data)..fmt,128,80)..pad(data,128,238)
        dir[i]=string.rep("\0",20)..pack(">I4I4",qw[i-1].key,at-i*32+8)
        if i<15 then dir[i]=dir[i]..string.rep("\0",4) end
        body[i]=chunk
        at=at+#chunk
    end
    return compress(pad(pack(">I4I2I2",65536,15,504)..table.concat(dir),128)..table.concat(body))
end
local function portraits(disc,hash)
    local file="Global/GRAPHICS/BZ3_GUI/ContSel.ete"
    local tv=entries(read(assert(Studio.read(disc,"GLOBAL.PAK",file))),16)
    local rows=entries(read(assert(Studio.read("game","GLOBAL.PAK",file))),32)
    local wanted={}
    for s in ("CONT_SEL_ASH CONT_SEL_ASH_OFF COSTUME_SEL_ASH COSTUME_SEL_ASH_A COSTUME_SEL_ASH_B COSTUME_SEL_ASH_C"):gmatch("%S+") do
        wanted[hash("BZ3_GUI_"..s..".GTF")]=true
    end
    for i=0,#tv do
        local v=tv[i]
        if wanted[v.key] then
            rows[#rows+1]=v
            wanted[v.key]=nil
        end
    end
    assert(not next(wanted),"Missing Quiz TV portraits")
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
    Studio.write("GLOBAL.PAK",file,compress(pad(pack(">I4I2I2",65536,count,size)..table.concat(dir),128)..table.concat(body)))
end
return {convert=textures,portraits=portraits}
