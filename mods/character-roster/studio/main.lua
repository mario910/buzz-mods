return Studio.tools.register {
    sources={
        {id="umq",kind="disc",label="Ultimate Music Quiz"},
        {id="qtv_eu",kind="disc",label="Quiz TV"},
        {id="qtv_us",kind="disc",label="Quiz TV (USA)"},
        {id="mode",kind="choice",label="Mode",options="Extend|Replace",default="Extend"},
        {id="selection",kind="text",label="Names (e.g. RobotSuit,Ash) • empty = all"}
    },
    build=Studio.include("studio/disc.lua")
}
