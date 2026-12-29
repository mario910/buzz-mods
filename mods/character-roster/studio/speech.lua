-- Adapted from eftsev's moodfix.py and speechfix.py (MIT).
local channels={[5]="00",[2]="04",[3]="02",[8]="10",[12]="01",[13]="03",[18]="13",[25]="11",[35]="15",[46]="26"}
local function comments(text,lang,actors,items)
    local nl="\r\r\n"
    local lines,headers={},{}
    for line in (text..nl):gmatch("(.-)"..nl) do lines[#lines+1]=line end
    for i,line in ipairs(lines) do
        if line:match("^%d+,%d+$") and lines[i+1] and lines[i+1]:find("\t") then headers[#headers+1]=i end
    end
    headers[#headers+1]=#lines+1
    for h=1,#headers-1 do
        local first=headers[h]
        local block,count=lines[first]:match("^(%d+),(%d+)$")
        local have,last={},nil
        for i=first+1,headers[h+1]-1 do
            local uid=lines[i]:match("^80%d%d%d%d%d%d%d,(%d+),")
            if uid then have[tonumber(uid)]=true; last=i end
        end
        if have[44] and #block==5 then
            local added=0
            for _,actor in ipairs(actors) do
                local id=actor[1]
                local key=block..channels[id]
                local takes=actor.takes[lang]["90"..key]
                if takes and not have[id] then
                    table.sort(takes)
                    items[#items+1]={sid="90"..key,id=id,takes=takes,block=block}
                    lines[last]=lines[last]..nl.."80"..key..","..id..",["..actor[2].."]"
                    added=added+1
                end
            end
            if added>0 then lines[first]=block..","..(tonumber(count)+added) end
        end
    end
    return table.concat(lines,nl)
end
local function speech(f,items)
    local keys,known,moods={}, {}, {}
    for i,v in ipairs(f.const) do keys[v]=i-1 end
    local args
    for _,op in ipairs(f.code) do
        if op&63==5 then args={f.const[(op>>14)+1]}
        elseif args and op&63==1 then args[#args+1]=f.const[(op>>14)+1]
        elseif args and op&63==28 then
            if args[1]=="AddCommentaryItem" then known[args[2]]=args[3]
            elseif args[1]=="AddCommentaryItemVariation" and (known[args[2]] or 0)>0 then
                local key=args[2]:sub(3,7)
                moods[key]=moods[key] or {}
                local m=moods[key]
                m[args[4]]=(m[args[4]] or 0)+1
                if not m.best or m[args[4]]>m[m.best] then m.best=args[4] end
            end
            args=nil
        end
    end
    local ret=table.remove(f.code)
    assert(ret&63==30)
    local function call(...)
        local values={...}
        for i,v in ipairs(values) do
            if not keys[v] then keys[v]=#f.const; f.const[#f.const+1]=v end
            assert(keys[v]<262144)
            f.code[#f.code+1]=(i==1 and 5 or 1)|((i-1)<<6)|(keys[v]<<14)
        end
        f.stack=math.max(f.stack,#values)
        f.code[#f.code+1]=28|(#values<<23)|(1<<14)
    end
    for _,item in ipairs(items) do
        if not known[item.sid] then
            local mood=assert(moods[item.block],"Missing animation "..item.block).best
            call("AddCommentaryItem",item.sid,item.id,1,#item.takes)
            for _,take in ipairs(item.takes) do
                call("AddCommentaryItemVariation",item.sid,take,mood,0,1,1,"ContestantRazor")
            end
        end
    end
    f.code[#f.code+1]=ret
end
return function(transform,actors,languages)
    for _,lang in ipairs(languages) do
        local function update(archive,key,edit)
            local path=lang.."/"..key
            Studio.write(archive,path,edit(assert(Studio.read("game",archive,path),"Missing "..path)))
        end
        local items={}
        local prefix=Studio.game.title.."_"..lang
        local commentsFile=Studio.game.updated and prefix..".EDAT" or lang..".PAK"
        local scriptsFile=Studio.game.updated and prefix.."SCRIPTS.SDAT" or lang.."SCRIPTS.PAK"
        update(commentsFile,"COMMENTARY/comments.dat",function(text)
            return comments(text,lang,actors,items)
        end)
        assert(#items>0,"No compatible voice lines in "..lang)
        update(scriptsFile,"SCRIPTS/speechinfo.clu",function(bytes)
            return transform(bytes,function(f) speech(f.subs[1],items) end)
        end)
    end
end
