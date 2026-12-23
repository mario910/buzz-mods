-- Test the scoring rule independently of the retail round loop.
function BuzzStartRound(points,button)
    local winners=0
    for _,seat in ipairs(Buzz.players.list()) do
        if Buzz.input.pressed(seat,button) then
            Buzz.scoring.award(seat,points)
            Buzz.ui.result(seat,true)
            winners=winners+1
        end
    end
    return winners
end
