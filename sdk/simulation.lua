-- Development fixtures, not a sandbox. Only run code you trust.
local handlers, scores, values, messages, items, calls = {}, {}, {}, {}, {}, {}
for i=1,seats do scores[i]=0 end
local function record(name)
    return function(...) calls[#calls+1]={name,...} end
end
local function stub()
    return setmetatable({}, {__index=function(_,k) return record(k) end})
end
function IncludeScript(path,id,key,op,v)
    if path=='@buzz-port/state' then
        if op=='save' then values[key]=v elseif op=='reset' then values[key]=nil
        elseif op=='byte' then return string.byte(values[key] or '',v)
        elseif op=='is' then return values[key]==v end
        return true
    elseif path=='@buzz-port/mod' then return true end
    record(path)(id,key,op,v)
end
function GetNumberOfContestantsCurrentlyPlayingIncludingLeftPlayers() return seats end
function HasContestantLeftGame(i) return (ctx.left or {})[i] or false end
function IsButtonPressed(i,b) return (ctx.buttons or {})[i+1]==b end
function GetContestantTotalPointsForGame(i) return scores[i] end
function SetContestantIterationScore(i,v) scores[i]=scores[i]+v end
CalculatePositions=record('positions')
for _,f in ipairs({'ShowCountdownTimer','UpdateCountdownTimer','StopCountdownTimer','HideCountdownTimer'}) do
    _G[f]=record(f)
end
Text={DEBUGGetQuestionText=function() return ctx.question end,
      DEBUGGetAnswerText=function(i) return ctx.answers[i] end}
QuestionTabSupport,AnswerBarSupport,AvatarInteraction,ModelAnimation=stub(),stub(),stub(),stub()
Animation={GetDuration=function() return ctx.duration or 1 end}
Menu={RAWSTRING='text',Home={GetGameModes=function()
    return {AddMenuItem=function(_,row) items[#items+1]=row._TitleString[2] end}
end}}
local function register(id,fn)
    local buzz={id=id,log=function(s) messages[#messages+1]=s end,hook={}}
    function buzz.on(e,h) handlers[e]=h end
    for _,kind in ipairs({'before','after','around','replace','modifyReturn','modifyArgs'}) do
        buzz.hook[kind]=function(target,h) handlers[kind..':'..target]=h end
    end
    fn(buzz)
end
BuzzFrontend={register=register}
BuzzGameplay={extension=function(id,events,hooks,fn) register(id,fn) end}
return function(entry)
    local ticks,step=0,false
    debug.sethook(function(kind,line)
        if kind=='count' then
            ticks=ticks+1
            if ticks>2000 then error('simulation instruction limit') end
            return
        end
        if debug.getinfo(2,'S').source~='@guest' then return end
        if trace then print('guest:'..line) end
        if step or line==stopline then
            local vars={'guest:'..line}
            for i=1,32 do
                local k,v=debug.getlocal(2,i)
                if not k then break end
                if k:sub(1,1)~='(' then vars[#vars+1]=k..'='..tostring(v) end
            end
            local answer=pause(table.concat(vars,' '))
            if answer=='q' then error('stopped by user') end
            step=answer~='c'
        end
    end,(trace or stopline) and 'l' or '',10000)
    entry()
    local value
    if event=='BuzzStartRound' then value=BuzzStartRound(unpack(ctx.args or {}))
    elseif event then value=assert(handlers[event],'no handler for '..event)(ctx) end
    if event=='frontend.home' then Menu.Home.GetGameModes() end
    debug.sethook()
    result={value=value,scores=scores,log=messages,menu=items,calls=calls,state=values}
end
