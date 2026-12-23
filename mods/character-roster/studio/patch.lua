-- Based on eftsev's scripts_patch.py and tvscripts.py (MIT).
-- Edit only stripped, big-endian Lua 5.1 chunks from the selected retail game.
local pack,unpack=string.pack,string.unpack
local function word(x) return pack(">I4",x) end
local function transform(bytes,edit)
    local p=13
    local function take(n)
        assert(n>=0 and p+n<=#bytes+1,"Truncated script")
        p=p+n
        return bytes:sub(p-n,p-1)
    end
    local function int() return (unpack(">I4",take(4))) end
    local function fun(level)
        assert(level<12 and int()==0,"Expected stripped Quiz World script")
        local f={head=take(11),stack=take(1):byte(),code={},const={},subs={}}
        for i=1,int() do f.code[i]=int() end
        for i=1,int() do
            local tag=take(1):byte()
            if tag==4 then f.const[i]=take(int()):sub(1,-2)
            elseif tag==3 then f.const[i]=unpack(">f",take(4))
            elseif tag==1 then f.const[i]=take(1):byte()==1
            else assert(tag==0); f.const[i]={} end
        end
        for i=1,int() do f.subs[i]=fun(level+1) end
        assert(int()==0 and int()==0 and int()==0,"Unexpected debug information")
        return f
    end
    local function dump(f)
        local out={word(0),f.head,string.char(f.stack),word(#f.code)}
        for _,v in ipairs(f.code) do out[#out+1]=word(v) end
        out[#out+1]=word(#f.const)
        for _,v in ipairs(f.const) do
            if type(v)=="string" then out[#out+1]=pack(">BI4",4,#v+1)..v.."\0"
            elseif type(v)=="number" then out[#out+1]=pack(">Bf",3,v)
            elseif type(v)=="boolean" then out[#out+1]=string.char(1,v and 1 or 0)
            else out[#out+1]="\0" end
        end
        out[#out+1]=word(#f.subs)
        for _,sub in ipairs(f.subs) do out[#out+1]=dump(sub) end
        return table.concat(out)..string.rep("\0",12)
    end
    local f=fun(0)
    assert(p==#bytes+1)
    edit(f)
    return bytes:sub(1,12)..dump(f)
end
local function k(f,v)
    for i,x in ipairs(f.const) do if v==x then return i-1 end end
    assert(#f.const<256)
    f.const[#f.const+1]=v
    return #f.const-1
end
local function abc(op,a,b,c) return op|(a<<6)|(b<<23)|(c<<14) end
local function load(f,r,s) return abc(1,r,0,k(f,s)) end
local function append(f,pc,words)
    for i=#words,1,-1 do table.insert(f.code,pc,words[i]) end
end
local function call(f,g,method,...)
    local args={...}
    local list={abc(5,0,0,k(f,g)),abc(6,0,0,256+k(f,method))}
    for i,v in ipairs(args) do list[#list+1]=load(f,i,v) end
    list[#list+1]=abc(28,0,#args+1,1)
    assert(f.code[#f.code]&63==30)
    append(f,#f.code,list)
    f.stack=math.max(f.stack,#args+1)
end
local function roster(f)
    for pc,v in ipairs(f.code) do
        if v&63==9 and f.const[(v>>23)-255]=="default" then
            local set=f.code[pc-1]
            local a,n=(set>>6)&255,set>>23
            assert(set&63==34 and n==12)
            f.code[pc-1]=abc(34,a,n+1,1)
            append(f,pc-1,{load(f,a+n+1,"Character_13")})
            f.stack=math.max(f.stack,a+n+2)
            -- Profiles read the last constructor. Keep the two retail lists first.
            assert(pc==34 and #f.code==56)
            local code={table.unpack(f.code,1,18)}
            for i=19,34 do code[#code+1]=i==34 and abc(9,0,256+k(f,"debug"),1) or
                (i==33 and abc(34,1,12,1) or f.code[i]) end
            for i=19,35 do code[#code+1]=f.code[i] end
            code[#code+1]=f.code[#f.code]
            assert(#code==52)
            f.code=code
            return
        end
    end
    error("Unknown character list")
end
local function character(f)
    local rename={MODEL_VAMPIRE="MODEL_ASH",VAMPIRE="ASH",Vampire="Ash",CharacterName_34="CharacterName_13",
        VAMPIRE1="ASH1",VAMPIRE2="ASH2",VAMPIRE3="ASH3",RigSpine3="Rig_Spine3"}
    for i,v in ipairs(f.const) do
        if v==34 then f.const[i]=13
        elseif rename[v] then f.const[i]=rename[v]
        elseif type(v)=="string" and v:find("^BZ9_GUI_") then f.const[i]=v:gsub("BZ9_GUI_","BZ3_GUI_"):gsub("Vampire","Ash")
        elseif type(v)=="string" and v:find("OVERTHEEDGE") then f.const[i]=v:gsub("VAMPIRE","KNIGHT") end
    end
    assert(f.code[3]&63==2)
    f.code[3]=abc(2,0,1,0)
    for pc,v in ipairs(f.code) do
        if v&63==7 and f.const[(v>>14)+1]=="CD_CS_COSTUMES" then
            local set=f.code[pc-2]
            local a=(set>>6)&255
            assert(set&63==34 and set>>23==3)
            local r=a+4
            local function pair(key,value) return abc(9,r,256+k(f,key),256+k(f,value)) end
            f.code[pc-2]=abc(34,a,4,1)
            append(f,pc-2,{abc(10,r,0,3),pair("source","ASH4"),
                pair("selected_portrait","BZ3_GUI_COSTUME_SEL_Ash_C"),pair("pie_material","BZ9_VAMPIRE_ALT02_PIESPLAT_")})
            f.stack=math.max(f.stack,r+1)
            return
        end
    end
    error("Unknown costume table")
end
local function contestants(f)
    call(f.subs[2],"ResourceManagement","AddEdgeModelMapping","CAMERA_ASH_PIP","CA.PIPASHPARENT")
    call(f.subs[5],"Contestants","RegisterCharacter","ASH")
end
local function edge(f)
    local at
    for pc,v in ipairs(f.code) do
        if v&63==9 and f.const[((v>>14)&511)-255]=="NO_ALTERNATIVE_AVAILABLE" then at=pc+1 end
    end
    assert(at)
    for _,suffix in ipairs({"_GUNGED_ANIMATION","_GUNGED_SHADER_ANIM"}) do
        append(f,at,{abc(5,0,0,k(f,"ContestantsEdge")),abc(6,0,0,k(f,"GeneralAnimationExceptions")+256),
            abc(9,0,k(f,"MODEL_ASH"..suffix)+256,k(f,"NO_ALTERNATIVE_AVAILABLE")+256)})
    end
end
return function()
    for _,archive in ipairs({"GLOBALSCRIPTS.PAK","BCES00647_GLOBALSCRIPTS.SDAT"}) do
        local function patch(source,dest,edit)
            local prefix="Global/SCRIPTS/"
            local data=assert(Studio.read("game",archive,prefix..source..".clu"),"Missing "..source)
            Studio.write(archive,prefix..dest..".clu",transform(data,edit))
        end
        patch("characterlist","characterlist",roster)
        patch("character_34","character_13",character)
        patch("quizsupportcode_contestants","quizsupportcode_contestants",contestants)
        patch("quizsupportcode_contestants_edge","quizsupportcode_contestants_edge",edge)
    end
end
