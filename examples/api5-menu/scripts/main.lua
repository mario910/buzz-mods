Buzz.on("frontend.home", function()
    Buzz.menu.register {
        id = "party",
        title = "Party (2-8)",
        description = "Play the standard quiz with friends",
        plan = Buzz.playlists.plan("GAMEPLAN_STANDARD_4P","ChannelHopperGame4p",
                                  "GAMEPLAN_STANDARD_8P","ChannelHopperGame8p")
    }
end)
