-- AI Commander Mode (github.com/axisrow/ai-commander): the lobby's options of the mod, added to the game's own list.
-- The simulation reads them as ScenarioInfo.Options.<key>.

table.insert(globalOpts, {
    -- 4 is AI: Adaptive, which plays as soon as the mod is switched on: nothing has to be set for it
    default = 4,
    label = "AI Commander: the AI playing for the players",
    help = "An AI plays every human army of this game as soon as the mod is on: it builds and attacks for the player, the player points at areas to attack or to defend, and the player's own orders always come first. Off turns all of it off",
    key = 'AICommanderAI',
    bUseKeyAsValueInScenarioInfo = true,
    value_text = "",
    value_help = "The AI playing for the players",
    values = {
        { text = 'Off', help = 'No AI plays for the players: the game as it is', key = 'off' },
        { text = 'AI: Easy', help = "The game's AI: Easy plays for the players", key = 'easy' },
        { text = 'AI: Normal', help = "The game's AI: Normal plays for the players", key = 'medium' },
        { text = 'AI: Adaptive', help = "The game's AI: Adaptive plays for the players", key = 'adaptive' },
        { text = 'AI: Rush', help = "The game's AI: Rush plays for the players", key = 'rush' },
        { text = 'AI: Turtle', help = "The game's AI: Turtle plays for the players", key = 'turtle' },
        { text = 'AI: Tech', help = "The game's AI: Tech plays for the players", key = 'tech' },
        { text = 'AI: Random', help = "The game's AI: Random plays for the players", key = 'random' },
    },
})

table.insert(globalOpts, {
    default = 2,
    label = "AI Commander: radius of an area",
    help = "How far from the point the player clicks an area to attack or to defend reaches",
    key = 'AICommanderRadius',
    bUseKeyAsValueInScenarioInfo = true,
    value_text = "%s units",
    value_help = "An area reaches %s units from the point clicked",
    values = {
        { text = '10', help = 'A small area', key = '10' },
        { text = '20', help = 'A medium area', key = '20' },
        { text = '30', help = 'A large area', key = '30' },
        { text = '40', help = 'A very large area', key = '40' },
    },
})

table.insert(globalOpts, {
    default = 2,
    label = "AI Commander: units in an area",
    help = "The most combat units the AI keeps in each area the player pointed at",
    key = 'AICommanderGroup',
    bUseKeyAsValueInScenarioInfo = true,
    value_text = "%s units",
    value_help = "Up to %s combat units are kept in each area",
    values = {
        { text = '3', help = 'A small group', key = '3' },
        { text = '6', help = 'A medium group', key = '6' },
        { text = '10', help = 'A large group', key = '10' },
        { text = '16', help = 'A very large group', key = '16' },
    },
})
