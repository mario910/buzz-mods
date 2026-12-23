-- Music Quiz containers. Based on eftsev's skins_build and prop_clip (MIT).
local pack,unpack=string.pack,string.unpack
local function h(s,p) return (unpack(">I2",s,p+1)) end
local function u(s,p) return (unpack(">I4",s,p+1)) end
local function put(s,p,b) return s:sub(1,p)..b..s:sub(p+#b+1) end
local function align(n,a) return (n+a-1)&-a end
local function clips(data,offset)
    local list,ends={}, {#data}
    for i=0,h(data,4)-1 do
        local p=offset+i*48
        local row={at=p+u(data,p+20),props=data:sub(p+13,p+20)}
        if u(data,p+12)~=0 then row.extra=p+u(data,p+24); ends[#ends+1]=row.extra end
        ends[#ends+1]=row.at
        list[u(data,p+4)]=row
    end
    table.sort(ends)
    local function block(start)
        for _,v in ipairs(ends) do if v>start then return data:sub(start+1,v) end end
        error("Bad animation offset")
    end
    for _,row in pairs(list) do
        row.clip=block(row.at)
        assert(row.clip:sub(1,3)=="EA0")
        if row.extra then row.sec=block(row.extra) end
    end
    return list
end
-- Extract the single moving prop joint from a full masked pose.
local function prop(c)
    local n,size,mask=h(c,14),u(c,40),u(c,48)
    local joint
    for j=0,n-1 do
        if c:byte(mask+j+1)~=0 then assert(not joint); joint=j end
    end
    assert(joint and mask+size<=#c)
    local out=c:sub(1,mask)..c:sub(mask+size+1)
    out=put(put(put(out,14,pack(">I2",1)),40,pack(">I4",0)),48,pack(">I4",0))
    local first=#c
    for i=52,72,4 do first=math.min(first,i+u(c,i)) end
    for i=96,first-2,2 do
        local v=h(c,i)
        assert(v==n or v==joint or v==0)
        out=put(out,i,pack(">I2",v==n and 1 or 0))
    end
    for i=0,h(c,18)-1 do
        local p=56+u(c,52)+8*i
        if u(out,p)>=mask then out=put(out,p,pack(">I4",u(out,p)-size)) end
    end
    return out
end
-- Adapted from eftsev's bomb_build2.PLAN and bombfit.VAMPIRE_FROM_GRAN.
local donors={ROBOTSUIT="Wrestler",GENERAL="Quizman",RAZOR="Gran",BALLERINA="Gran",VAMPIRE="Gran"}
local vampireMap=string.char(
    0,1, 11,24, 12,25, 13,26, 14,27, 38,53, 39,54, 41,55, 42,56, 43,57, 44,58, 45,59,
    1,4, 2,5, 3,6, 4,7, 6,14, 7,15, 8,16, 9,17, 15,29, 16,30, 18,31, 21,32, 22,33,
    23,34, 24,35, 25,36, 26,37, 27,38, 28,39, 32,43, 33,44, 34,45, 29,40, 30,41, 31,42,
    35,46, 36,47, 37,48, 48,62, 49,63, 51,64, 52,65, 53,66, 54,67, 55,68, 56,69, 57,70,
    58,71, 59,72, 63,76, 64,77, 65,78, 60,73, 61,74, 62,75, 66,79, 67,80, 68,81)
local function skeleton(model)
    local p=152+u(model,168)
    return model:sub(p+1,p+u(model,p+8))
end
local function bombSet(ch,rig,hash,read)
    local donor=assert(donors[ch])
    local source=skeleton(read("game",donor.."1","emo"))
    local anim=clips(read("game",donor.."1","ean"),24)
    local result={}
    local map=ch=="VAMPIRE" and vampireMap or ""
    for i,phase in ipairs({"INTRO","HOLD","HOLD_ALTER","CATCH","THROW","EXPLODE","OUTRO"}) do
        local suffix="BOMB_"..phase
        local item="BOMB"..phase:gsub("_","")
        local clip=assert(anim[hash("BZ9_"..donor:upper().."_"..suffix..".ANIM")]).clip
        local obj=anim[hash("MO.BOMBPARENT."..donor:upper()..item..".ANIM")]
        assert(phase=="EXPLODE" or (obj and obj.sec))
        local data=pack(">Bs4s4s4s4s4",i-1,source,rig,clip,obj and obj.clip or "",obj and obj.sec or "")..map
        local bytes=Studio.wasm("studio/bomb.wasm",data)
        local body,at=unpack(">s4",bytes)
        result[suffix]=body
        if obj then
            obj.clip=bytes:sub(at)
            result[item]=obj
        end
    end
    return result
end
local function animation(src,knight,ch,hash,suffixes,bombs)
    assert(u(src,0)==0x10400 and u(knight,0)==0x10200,"Unknown animation version")
    local own,base=clips(src,16),clips(knight,24)
    local rows,body={},{}
    local size=24+51*48
    local pos=size
    local function blob(bytes,boundary)
        local at=align(pos,boundary)
        body[#body+1]=string.rep("\0",at-pos)..bytes
        pos=at+#bytes
        return at
    end
    local function emit(key,clip,extra)
        local p=24+#rows*48
        local sec=extra and extra.sec and blob(extra.sec,16)-p or 0
        local off=blob("EA03"..clip:sub(5),128)-p
        rows[#rows+1]=pack(">xxxxI4xxxxc8I4I4",key,extra and extra.props or string.rep("\0",8),off,sec)..string.rep("\0",20)
    end
    local function lookup(name)
        for _,prefix in ipairs({"MUM_","BZ9_","BZ3_",""}) do
            local row=own[hash(prefix..ch.."_"..name..".ANIM")]
            if row then return row end
        end
    end
    for s in suffixes:gmatch("%S+") do
        local r=lookup(s) or (s=="TAUNT_B" and lookup("TAUNT_A"))
        emit(hash("BZ9_"..ch.."_"..s..".ANIM"),assert(bombs[s] or r and r.clip,"Missing "..ch.." "..s))
    end
    local function add(name,pie)
        local r=assert(base[hash(name:format("KNIGHT"))],"Missing prop "..name)
        local key=hash(name:format(ch))
        emit(key,pie and own[key] and prop(own[key].clip) or r.clip,r)
    end
    for s in ("PIE1CHEST PIE1FACE PIE3FACE"):gmatch("%S+") do add("MO.PIEPARENT."..s.."%s.ANIM",true) end
    for s in ("CATCH HOLD HOLDALTER INTRO OUTRO THROW"):gmatch("%S+") do
        local item=assert(bombs["BOMB"..s])
        emit(hash("MO.BOMBPARENT."..ch.."BOMB"..s..".ANIM"),item.clip,item)
    end
    for i=1,2 do add("AN.SOOT_CHEST_"..i..".SHADERANIM") end
    assert(#rows==51)
    blob("",128)
    return pack(">I4I2I2",0x10200,#rows,size)..string.rep("\0",16)..table.concat(rows)..table.concat(body)
end
-- Keep each costume's UV normal map and parameter tags on the QW pie shader.
local function pieMaterials(mats,base)
    local function blocks(data,fn)
        local n=h(data,4)
        for i=0,n-1 do
            local at=u(data,24+4*i)
            local stop=i<n-1 and u(data,28+4*i) or #data
            local shader=u(data,at+12)
            if shader==0xfe3ee897 or shader==0x707238a6 then
                fn(at,shader,data:sub(at+1,stop))
            end
        end
    end
    local templates={}
    blocks(base,function(_,shader,b) templates[shader]=b end)
    blocks(mats,function(at,shader,b)
        local t=assert(templates[shader])
        assert(#b==#t)
        for k=0,#b-4,4 do
            if k==4 or k==0x264 or (h(t,k+2)==0x9400 and h(b,k+2)==0x9400) then
                t=put(t,k,b:sub(k+1,k+4))
            end
        end
        mats=put(mats,at,t)
    end)
    return mats
end
return function(disc,hash,convert,read,textures,suffixes,graphics)
    local base=read("game","80sGirl1","ema")
    local shared={}
    local rows=textures.decode(graphics(disc,"Global/GRAPHICS/SHAREDTEXTURES/SharedTextures.ete"))
    for i=0,#rows do shared[rows[i].key]=rows[i] end
    local function donor(ext) return read("game","Knight1",ext) end
    local cache={}
    return function(actor,i)
        local name,ch=actor[2]..i,actor[2]:upper()
        local function src(ext) return read(disc,name,ext) end
        local rename=""
        for _,alt in ipairs({"","_ALT01","_ALT02"}) do
            for _,part in ipairs({"FACE","CHEST"}) do
                local tail=ch..alt.."_PIESPLAT_"..part
                rename=rename..pack(">I4I4",hash("MUM_"..tail),hash("BZ9_"..tail))
            end
        end
        local model=convert("U",src("emo"),donor("emo"),string.char(actor[1])..rename)
        local mats=pieMaterials(convert("E",src("ema"),rename,""),base)
        local texturesUsed=textures.decode(src("ete"))
        local used={}
        for k=0,#texturesUsed do used[texturesUsed[k].key]=true end
        for p=0,#mats-32,4 do
            if u(mats,p)==0 and u(mats,p+24)==0x0c000000 then
                local id=u(mats,p+4)
                if shared[id] and not used[id] then
                    texturesUsed[#texturesUsed+1]=shared[id]
                    used[id]=true
                end
            end
        end
        local cam=u(model,52)+84
        local esc=put(read("game","Yogi1","esc"),36,model:sub(cam+1,cam+4))
        local fov=({[46]=0.32,[39]=0.245,[44]=0.235})[actor[1]]
        if fov then esc=put(put(esc,112,pack(">f",fov)),120,pack(">f",1.75*fov)) end
        local rig=skeleton(model)
        local key=ch..rig
        cache[key]=cache[key] or bombSet(ch,rig,hash,read)
        return {emo=model,ema=mats,esc=esc,esh=src("esh"),ete=textures.encode(texturesUsed),
            ean=animation(src("ean"),donor("ean"),ch,hash,suffixes,cache[key])}
    end
end
