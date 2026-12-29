local function hash(s)
    local crc=0xffffffff
    for i=1,#s do
        crc=crc~s:byte(i)
        for _=1,8 do crc=(crc>>1)~((-(crc&1))&0xedb88320) end
    end
    return crc
end
local function replace(s,off,value)
    return s:sub(1,off)..string.pack(">I4",value)..s:sub(off+5)
end
local suffixes=[[
        BET_PLACED BET_PLACED_IN BET_PLACED_OUT BOMB_CATCH BOMB_EXPLODE BOMB_HOLD BOMB_HOLD_ALTER BOMB_INTRO
        BOMB_OUTRO BOMB_THROW CHOOSE_CATEGORY CHOOSE_CATEGORY_ALTER CHOOSE_CATEGORY_TRANS FINAL_COUNTDOWN_DOWN
        FINAL_COUNTDOWN_OUT FINAL_COUNTDOWN_UP HIT_BUZZER IDLE_LOSING IDLE_LOSING_ALTER IDLE_NEUTRAL IDLE_NEUTRAL_ALTER_A
        IDLE_NEUTRAL_ALTER_B IDLE_WINNING IDLE_WINNING_ALTER KNOCKED_OUT KNOCKED_OUT_TRANS OVER_THE_EDGE_FALL
        OVER_THE_EDGE_TEETER OVER_THE_EDGE_TRANS_IN OVER_THE_EDGE_TRANS_OUT PIE_HIT_CHEST PIE_HIT_FACE POINT_LOSE_A
        POINT_LOSE_B POINT_WIN_A POINT_WIN_B ROUND_LOSE ROUND_WIN TAUNT_A TAUNT_B
    ]]
local function mapping(ch,src)
    local prefix="BZ3_"..ch.."_"
    local clips={}
    for i=0,string.unpack(">I2",src,5)-1 do clips[string.unpack(">I4",src,13+i*32)]=i end
    local fallback={BOMB_HOLD_ALTER="BOMB_HOLD",CHOOSE_CATEGORY_ALTER="CHOOSE_CATEGORY",
        OVER_THE_EDGE_TEETER="IDLE_LOSING",OVER_THE_EDGE_FALL="KNOCKED_OUT",
        OVER_THE_EDGE_TRANS_IN="IDLE_LOSING",OVER_THE_EDGE_TRANS_OUT="IDLE_NEUTRAL",TAUNT_B="TAUNT_A"}
    local order={}
    local names={}
    local function add(s) names[hash(s)]=hash((s:gsub("BZ3_80SGIRL","BZ9_"..ch):gsub("80SGIRL",ch))) end
    for suffix in (suffixes):gmatch("%S+") do
        add("BZ3_80SGIRL_"..suffix..".ANIM")
        local index=clips[hash(prefix..suffix)] or clips[hash(prefix..(fallback[suffix] or "IDLE_NEUTRAL"))] or clips[hash(prefix.."IDLE_NEUTRAL")]
        order[#order+1]=string.char((assert(index,"Missing TV clip "..ch)))
    end
    for stage in ("CATCH HOLD HOLDALTER INTRO OUTRO THROW"):gmatch("%S+") do add("MO.BOMBPARENT.80SGIRLBOMB"..stage..".ANIM") end
    for stage in ("PIE1CHEST PIE1FACE PIE3FACE"):gmatch("%S+") do add("MO.PIEPARENT."..stage.."80SGIRL.ANIM") end
    return table.concat(order),names
end
local function rename(bytes,names)
    local out={}
    for i=0,48 do
        local p=28+48*i
        local id=string.unpack(">I4",bytes,p+1)
        out[#out+1]=bytes:sub(i==0 and 1 or p-43,p)..string.pack(">I4",assert(names[id],"Unknown clip "..i))
    end
    return table.concat(out)..bytes:sub(33+48*48)
end
local textures=Studio.include("studio/textures.lua")
local function convert(mode,a,d,suffix)
    return Studio.wasm("studio/convert.wasm",string.pack(">c1I4I4",mode,#a,#d)..a..d..suffix)
end
-- Some regional builds differ in archive member case. Preserve canonical
-- output paths, and look up a variant only when the exact key is absent.
local catalogs={}
local function graphics(disc,key)
    local data=Studio.read(disc,"GLOBAL.PAK",key)
    if data then return data end
    if not catalogs[disc] then
        local index={}
        for _,name in ipairs(Studio.members(disc,"GLOBAL.PAK")) do
            local lower=name:lower()
            if index[lower]==nil then index[lower]=name else index[lower]=false end
        end
        catalogs[disc]=index
    end
    local actual=assert(catalogs[disc][key:lower()],"Missing or ambiguous "..key.." in "..disc)
    return assert(Studio.read(disc,"GLOBAL.PAK",actual))
end
local function read(disc,stem,ext)
    local key="Global/GRAPHICS/BZ3_CONTESTANTS/BZ3_"..stem:sub(1,-2):upper().."/"..stem.."."..ext
    return graphics(disc,key)
end
local cast={
    {5,"Stevie","StevieSpine3","StevieHead"},
    {2,"Nerd","Nerd_Spine3","Nerd_Head"},
    {3,"Pelvis","PelvisSpine3","PelvisHead"},
    {8,"ActionGirl","AGirl_Spine3","AGirl_Head",true,"Trixie"},
    {12,"Gina","GinaSpine2","GinaHead",true},
    {13,"Ash","AshSpine3","AshHead"},
    {18,"Napoleon","Nap_Spine3","Nap_Head"},
    {25,"Sakura","SakuraRigSpine3","SakuraRigHead",true},
    {35,"CaveGirl","Cavegirl_SpineCATRigSpine1","Cavegirl_Head",true},
    {46,"RobotSuit","RigBox_01","RigRobotHead",music=true},
    {44,"Razor",music=true,stock=true},
    {34,"Vampire",music=true,stock=true},
    {36,"Ballerina",music=true,stock=true},
    {39,"General",music=true,stock=true}
}
local function costume(disc,actor,i)
    local function src(ext) return read(disc,actor[2]..i,ext) end
    local function qw(ext) return read("game","80sGirl1",ext) end
    local ch=actor[2]:upper()
    local mesh,clips=src("emo"),src("ean")
    local maps,materials,flags=textures.convert(src,qw,mesh,hash)
    local model=convert("M",mesh,qw("emo"),flags)
    local order,names=mapping(ch,clips)
    local motion=convert("A",clips,qw("ean"),model..order..mesh)
    local camera=string.unpack(">I4",model,string.unpack(">I4",model,53)+85)
    local data={emo=model,ean=rename(motion,names),ete=maps,ema=materials,esh=qw("esh"),esc=replace(qw("esc"),36,camera)}
    return data
end
local function save(actor,i,data)
    local ch=actor[2]:upper()
    for ext,bytes in pairs(data) do
        Studio.write("GLOBAL.PAK","Global/GRAPHICS/BZ3_CONTESTANTS/BZ3_"..ch.."/"..actor[2]..i.."."..ext,bytes)
    end
end
local languages=Studio.game and Studio.game.languages
local function voice(disc,actor)
    local bank=("CHRSND%02d.PAK"):format(actor[1])
    local samples={}
    for _,key in ipairs(Studio.members(disc,bank)) do
        local lang,filename=key:lower():match("^(%a%a%a)/audio/commentary/preloaded/(%d+%.rsf)$")
        if lang then
            lang=lang:upper()
            samples[lang]=samples[lang] or {}
            samples[lang]["/Audio/Commentary/PreLoaded/"..filename]=key
        end
    end
    local available={}
    for lang in pairs(samples) do available[#available+1]=lang end
    table.sort(available)
    actor.takes={}
    for _,lang in ipairs(languages) do
        local files=samples[lang] or samples.INE or samples.GBR or samples.ENG or samples.USA or samples.POL or samples[available[1]]
        local takes={}
        actor.takes[lang]=takes
        local function save(suffix,bytes)
            Studio.write(bank,lang..suffix,bytes)
            local sid,take=suffix:match("/PreLoaded/(90%d%d%d%d%d%d%d)(%d%d)%.rsf$")
            if sid then
                takes[sid]=takes[sid] or {}
                table.insert(takes[sid],tonumber(take))
            end
        end
        for suffix,key in pairs(assert(files,"No voice bank "..bank)) do
            local bytes=assert(Studio.read(disc,bank,key))
            save(suffix,bytes)
            if not actor.music and suffix:find("/PreLoaded/9024127") then
                for _,block in ipairs({"24925","24926"}) do
                    local alt=suffix:gsub("9024127","90"..block)
                    if not files[alt] then save(alt,bytes) end
                end
            end
        end
    end
end
return function(inputs,preview)
    local tv=inputs.qtv_eu or inputs.qtv_us
    assert(preview or Studio.retarget or tv or inputs.umq,"Select Quiz TV or Ultimate Music Quiz")
    local wanted={}
    for name in (inputs.selection or ""):lower():gmatch("[^, ]+") do wanted[name]=true end
    local all=not next(wanted)
    local actors,labels={},{}
    local patch=Studio.include("studio/patch.lua")
    local function add(actor,source)
        if not actor.source then
            actor.portrait=actor[6] or actor[2]
            actors[#actors+1]=actor
            labels[#labels+1]=actor[2]
        end
        actor.source=source
    end
    if Studio.hasPrevious and (preview or inputs.mode~="Replace") then
        local previous=assert(Studio.read("previous","GLOBALSCRIPTS.PAK","Global/SCRIPTS/characterlist.clu"))
        local byId={}
        for _,actor in ipairs(cast) do byId[actor[1]]=actor end
        for _,id in ipairs(patch.order(previous)) do
            add(assert(byId[id],"Unsupported installed roster. Use Replace to reset."),"previous")
        end
    end
    if preview then
        local portrait=Studio.include("studio/portrait.lua")
        for _,actor in ipairs(cast) do
            local source=tv
            if actor.music then source=inputs.umq end
            local installed=actor.source=="previous"
            local disc=source or actor.source
            local icon
            if disc then
                icon=portrait(disc,actor,hash,graphics,textures)
            end
            Studio.item(actor[2],source~=nil,installed,icon,actor.music and "Ultimate Music Quiz" or "Quiz TV")
        end
        return
    end
    for _,actor in ipairs(cast) do
        local key=actor[2]:lower()
        local source=tv
        if actor.music then source=inputs.umq end
        if source and (all or wanted[key]) then
            wanted[key]=nil
            add(actor,source)
        end
    end
    assert(#actors>0,"No compatible characters in this pack")
    assert(not next(wanted),"Missing source disc or unknown character: "..tostring(next(wanted)))
    local done,total=0,3
    for _,actor in ipairs(actors) do total=total+(actor.music and 3 or 4) end
    if Studio.progress then Studio.progress("GLOBAL.PAK",done,total) end
    assert(languages,"Select a prepared Quiz World installation in an up-to-date Question Studio")
    patch.apply(actors)
    textures.portraits(hash,actors,graphics)
    local music
    local speakers={}
    for _,actor in ipairs(actors) do
        local function build(i)
            done=done+1
            if Studio.progress then Studio.progress(actor[2],done,total) end
            if actor.source=="previous" then
                local data={}
                for _,ext in ipairs({"emo","ean","ema","ete","esh","esc"}) do
                    data[ext]=read("previous",actor[2]..i,ext)
                end
                return data
            end
            if not actor.music then return costume(actor.source,actor,i) end
            music=music or Studio.include("studio/music.lua")(actor.source,hash,convert,read,textures,suffixes,graphics)
            return music(actor,i)
        end
        for i=1,actor.music and 3 or 4 do save(actor,i,build(i)) end
        if not actor.stock then
            voice(actor.source,actor)
            speakers[#speakers+1]=actor
        end
    end
    if Studio.progress then Studio.progress("CHRSND",done+1,total) end
    if #speakers>0 then Studio.include("studio/speech.lua")(patch.transform,speakers,languages) end
    if Studio.progress then Studio.progress(".buzzresources",done+2,total) end
    return table.concat(labels,", ")
end
