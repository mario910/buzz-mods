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
local function roster(f,actors)
    assert(#f.code==55 and f.code[33]&63==34 and f.const[(f.code[34]>>23)-255]=="default","Unknown character list")
    -- Keep stock slots first. Profile restoration reads the final constructor.
    local code={table.unpack(f.code,1,18)}
    for i=19,33 do code[#code+1]=f.code[i] end
    code[34]=abc(9,0,256+k(f,"debug"),1)
    for i=19,32 do code[#code+1]=f.code[i] end
    for i,actor in ipairs(actors) do code[#code+1]=load(f,13+i,"Character_"..actor[1]) end
    code[#code+1]=abc(34,1,12+#actors,1)
    code[#code+1]=f.code[34]
    code[#code+1]=f.code[55]
    f.stack=math.max(f.stack,14+#actors)
    f.code=code
end
local function character(f,actor)
    local id,name=actor[1],actor[2]
    local ch=name:upper()
    local rename={MODEL_VAMPIRE="MODEL_"..ch,VAMPIRE=ch,Vampire=name,CharacterName_34="CharacterName_"..id,
        VAMPIRE1=ch.."1",VAMPIRE2=ch.."2",VAMPIRE3=ch.."3",RigSpine3=actor[3],RigHead=actor[4]}
    for i,v in ipairs(f.const) do
        if v==34 then f.const[i]=id
        elseif rename[v] then f.const[i]=rename[v]
        elseif type(v)=="string" and v:find("^BZ9_GUI_") then f.const[i]=v:gsub("BZ9_GUI_",actor.music and "MUM_GUI_" or "BZ3_GUI_"):gsub("Vampire",actor.portrait)
        elseif actor.music and type(v)=="string" and v:find("PIESPLAT") then f.const[i]=v:gsub("VAMPIRE",ch)
        elseif type(v)=="string" and v:find("OVERTHEEDGE") then f.const[i]=v:gsub("VAMPIRE","KNIGHT") end
    end
    assert(f.code[3]&63==2)
    f.code[3]=abc(2,0,actor[5] and 0 or 1,0)
    if actor.music then return end
    for pc,v in ipairs(f.code) do
        if v&63==7 and f.const[(v>>14)+1]=="CD_CS_COSTUMES" then
            local set=f.code[pc-2]
            local a=(set>>6)&255
            assert(set&63==34 and set>>23==3)
            local r=a+4
            local function pair(key,value) return abc(9,r,256+k(f,key),256+k(f,value)) end
            f.code[pc-2]=abc(34,a,4,1)
            append(f,pc-2,{abc(10,r,0,3),pair("source",ch.."4"),
                pair("selected_portrait","BZ3_GUI_COSTUME_SEL_"..actor.portrait.."_C"),pair("pie_material","BZ9_VAMPIRE_ALT02_PIESPLAT_")})
            f.stack=math.max(f.stack,r+1)
            return
        end
    end
    error("Unknown costume table")
end
local function contestants(f,ch)
    call(f.subs[2],"ResourceManagement","AddEdgeModelMapping","CAMERA_"..ch.."_PIP","CA.PIP"..ch.."PARENT")
    call(f.subs[5],"Contestants","RegisterCharacter",ch)
end
local function edge(f,ch)
    local at
    for pc,v in ipairs(f.code) do
        if v&63==9 and f.const[((v>>14)&511)-255]=="NO_ALTERNATIVE_AVAILABLE" then at=pc+1 end
    end
    assert(at)
    for _,suffix in ipairs({"_GUNGED_ANIMATION","_GUNGED_SHADER_ANIM"}) do
        append(f,at,{abc(5,0,0,k(f,"ContestantsEdge")),abc(6,0,0,k(f,"GeneralAnimationExceptions")+256),
            abc(9,0,k(f,"MODEL_"..ch..suffix)+256,k(f,"NO_ALTERNATIVE_AVAILABLE")+256)})
    end
end
local function apply(actors)
    local archives={"GLOBALSCRIPTS.PAK"}
    if Studio.game.updated then archives[2]=Studio.game.title.."_GLOBALSCRIPTS.SDAT" end
    for _,archive in ipairs(archives) do
        local function patch(source,dest,edit)
            local prefix="Global/SCRIPTS/"
            local data=assert(Studio.read("game",archive,prefix..source..".clu"),"Missing "..source)
            Studio.write(archive,prefix..dest..".clu",transform(data,edit))
        end
        patch("characterlist","characterlist",function(f) roster(f,actors) end)
        for _,actor in ipairs(actors) do
            if not actor.stock then patch("character_34","character_"..actor[1],function(f) character(f,actor) end) end
        end
        local function each(edit)
            return function(f)
                for _,actor in ipairs(actors) do if not actor.stock then edit(f,actor[2]:upper()) end end
            end
        end
        patch("quizsupportcode_contestants","quizsupportcode_contestants",each(contestants))
        patch("quizsupportcode_contestants_edge","quizsupportcode_contestants_edge",each(edge))
    end
end
local function order(bytes)
    local ids={}
    transform(bytes,function(f)
        assert(#f.code>51 and f.code[33]&63==34 and f.code[#f.code-2]&63==34,
            "Incompatible roster. Choose Replace to start over.")
        for i=49,#f.code-3 do
            local name=f.const[(f.code[i]>>14)+1]
            ids[#ids+1]=assert(tonumber(name:match("^Character_(%d+)$")),"Invalid slot")
        end
    end)
    return ids
end
return {apply=apply,order=order,transform=transform}
