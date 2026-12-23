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
local function rename(bytes)
    local names={}
    local function add(s) names[hash(s)]=hash((s:gsub("BZ3_80SGIRL","BZ9_ASH"):gsub("80SGIRL","ASH"))) end
    for suffix in ([[
        BET_PLACED BET_PLACED_IN BET_PLACED_OUT BOMB_CATCH BOMB_EXPLODE BOMB_HOLD BOMB_HOLD_ALTER BOMB_INTRO
        BOMB_OUTRO BOMB_THROW CHOOSE_CATEGORY CHOOSE_CATEGORY_ALTER CHOOSE_CATEGORY_TRANS FINAL_COUNTDOWN_DOWN
        FINAL_COUNTDOWN_OUT FINAL_COUNTDOWN_UP HIT_BUZZER IDLE_LOSING IDLE_LOSING_ALTER IDLE_NEUTRAL IDLE_NEUTRAL_ALTER_A
        IDLE_NEUTRAL_ALTER_B IDLE_WINNING IDLE_WINNING_ALTER KNOCKED_OUT KNOCKED_OUT_TRANS OVER_THE_EDGE_FALL
        OVER_THE_EDGE_TEETER OVER_THE_EDGE_TRANS_IN OVER_THE_EDGE_TRANS_OUT PIE_HIT_CHEST PIE_HIT_FACE POINT_LOSE_A
        POINT_LOSE_B POINT_WIN_A POINT_WIN_B ROUND_LOSE ROUND_WIN TAUNT_A TAUNT_B
    ]]):gmatch("%S+") do add("BZ3_80SGIRL_"..suffix..".ANIM") end
    for stage in ("CATCH HOLD HOLDALTER INTRO OUTRO THROW"):gmatch("%S+") do add("MO.BOMBPARENT.80SGIRLBOMB"..stage..".ANIM") end
    for stage in ("PIE1CHEST PIE1FACE PIE3FACE"):gmatch("%S+") do add("MO.PIEPARENT."..stage.."80SGIRL.ANIM") end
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
local function read(disc,stem,ext)
    local key="Global/GRAPHICS/BZ3_CONTESTANTS/BZ3_"..stem:sub(1,-2):upper().."/"..stem.."."..ext
    return assert(Studio.read(disc,"GLOBAL.PAK",key),"Missing "..key)
end
return function(inputs)
    local disc=assert(inputs.qtv_eu or inputs.qtv_us,"Select Quiz TV")
    local function actor(costume)
        local function src(ext) return read(disc,"Ash"..costume,ext) end
        local function qw(ext) return read("game","80sGirl1",ext) end
        local model=convert("M",src("emo"),qw("emo"),string.char(costume))
        local motion=convert("A",src("ean"),qw("ean"),model)
        local maps=textures.convert(src("ete"),qw("ete"))
        return {emo=model,ean=motion,ete=maps,ema=qw("ema"),esh=qw("esh"),esc=qw("esc")}
    end
    local function srcModel(i) return read(disc,"Ash"..i,"emo") end
    Studio.include("studio/patch.lua")()
    for i=1,4 do
        local data=actor(i)
        data.esc=replace(data.esc,36,string.unpack(">I4",srcModel(i),string.unpack(">I4",srcModel(i),45)+69))
        data.ean=rename(data.ean)
        for ext,bytes in pairs(data) do
            Studio.write("GLOBAL.PAK","Global/GRAPHICS/BZ3_CONTESTANTS/BZ3_ASH/Ash"..i.."."..ext,bytes)
        end
    end
    textures.portraits(disc,hash)
    local bank="CHRSND13.PAK"
    local samples={}
    for _,key in ipairs(Studio.members(disc,bank)) do
        local lang=key:sub(1,3)
        samples[lang]=samples[lang] or {}
        samples[lang][key:sub(4)]=key
    end
    for _,lang in ipairs({"POL","CZE","CRO","GRC","RUS"}) do
        local files=samples[lang] or samples.POL or samples.USA or samples.ENG or samples.GBR
        for suffix,key in pairs(assert(files,"No Ash voice bank")) do
            Studio.write(bank,lang..suffix,assert(Studio.read(disc,bank,key)))
        end
    end
    return "Ash"
end
