return Studio.tools.register {
    sources={
        {id="umq",kind="disc",label="Ultimate Music Quiz",titles="BCES00828|BCES00831",match="Ultimate Music Quiz"},
        {id="qtv_eu",kind="disc",label="Quiz TV",titles="BCES00303|BCES00305",match="Quiz TV"},
        {id="qtv_us",kind="disc",label="Quiz TV (USA)",titles="BCUS98145"},
        {id="mode",kind="choice",label="Mode",options="Extend|Replace",default="Extend"},
        {id="selection",kind="text",gallery="1",label="Names (e.g. RobotSuit,Ash) • empty = all"}
    },
    preview=function(inputs) return Studio.include("studio/disc.lua")(inputs,true) end,
    build=Studio.include("studio/disc.lua")
}
