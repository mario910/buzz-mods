-- Sample one pixel per BC1/BC3 block for the Studio gallery. No disc
-- textures are included in the package or written to the project.
local cache={}
local function rgb(c)
    return ((c>>11)*255)//31, (((c>>5)&63)*255)//63, ((c&31)*255)//31
end
local function thumbnail(t)
    local format=t.fmt:byte(1)&0x9f
    local width,height=string.unpack(">I2I2",t.fmt,9)
    if (format~=134 and format~=136) or width%4~=0 or height%4~=0 or width*height==0 then return end
    local size=format==134 and 8 or 16
    if width*height//16*size>#t.pixels then return end
    local out={}
    for y=0,63 do
        for x=0,63 do
            local u,v=x*width//64,y*height//64
            local pos=((v//4)*(width//4)+u//4)*size+1
            local a,b,bits=string.unpack("<I2I2I4",t.pixels,pos+size-8)
            local offset=(v%4)*4+u%4
            local index=(bits>>(2*offset))&3
            local r,g,blue=rgb(a)
            local rr,gg,bb=rgb(b)
            local alpha=255
            if size==16 then
                local lo,hi,codes=string.unpack("<BBI6",t.pixels,pos)
                local i=(codes>>(3*offset))&7
                local d=lo>hi and 7 or 5
                if i<2 then alpha=i==0 and lo or hi
                elseif i>d then alpha=i==6 and 0 or 255
                else alpha=((d+1-i)*lo+(i-1)*hi)//d end
            end
            if index==1 then r,g,blue=rr,gg,bb
            elseif index>=2 then
                local d=(size==8 and a<=b) and 2 or 3
                local k=index-1
                if d==2 and k==2 then alpha=0 end
                r,g,blue=((d-k)*r+k*rr)//d,((d-k)*g+k*gg)//d,((d-k)*blue+k*bb)//d
            end
            out[#out+1]=string.char(r,g,blue,alpha)
        end
    end
    return table.concat(out)
end
return function(source,actor,hash,graphics,textures)
    if not cache[source] then
        local rows=textures.preview(graphics(source,"Global/GRAPHICS/BZ3_GUI/ContSel.ete"),source:match("^qtv") and 16 or 32)
        local index={}
        for i=0,#rows do index[rows[i].key]=rows[i] end
        cache[source]=index
    end
    local prefix=source=="previous" and actor.stock and "BZ9_GUI_" or actor.music and "MUM_GUI_" or "BZ3_GUI_"
    local key=hash(prefix.."CONT_SEL_"..(actor[6] or actor[2]):upper()..".GTF")
    local t=cache[source][key]
    if t then return thumbnail(t) end
end
