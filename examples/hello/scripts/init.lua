Buzz.on("frontend.boot", function()
    if Buzz.setting("greeting") then
        Buzz.log("hello")
    end
end)
