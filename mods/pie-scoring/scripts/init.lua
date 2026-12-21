Buzz.include("scripts/awards.lua")

BuzzPie = {}
function BuzzPie.points(context)
    local row = piePoints[context.players]
    if row then return row[context.place] end
end
Buzz.on('pie.scoring', function(context)
    return BuzzPie.points(context)
end)
