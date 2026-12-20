-- AI Commander Mode (github.com/axisrow/ai-commander): the player points at the ground, the Commander goes there. A mod
-- of two parts, both Lua: the interface takes the order (hook/lua/keymap: the key; lua/order.lua: the order mode) and
-- the simulation executes it (hook/lua/SimCallbacks.lua). It changes nothing until it is switched on in the mods
-- manager. The repository's README.md says what it does, how it is loaded and what it does not do yet.
name = "AI Commander Mode"
uid = "1717b0ea-875c-4526-a7b9-675ec6dae717"
version = 1
copyright = "MIT"
description = "The first order: Ctrl-G turns the order mode on, one click on the ground sends your Commander there although nothing is selected; Ctrl-G or Esc ends the mode. A prototype of one order, not for play yet."
author = "axisrow"
url = "https://github.com/axisrow/ai-commander"
selectable = true
enabled = true
exclusive = false
ui_only = false
requires = {}
requiresNames = {}
conflicts = {}
before = {}
after = {}
