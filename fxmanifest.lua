fx_version 'cerulean'
game 'gta5'
name 'rsg-hotwire'
author 'RexShack'
version '1.0.2'
repository 'https://github.com/Rexshack-FiveM/rsg-hotwire'
description 'RSG locked street cars for FiveM for GTA V Enhanced: every NPC car is locked, parked ones open with a lockpick and are started by connecting the wires'
shared_scripts { '@rsg-core/shared/locale.lua', '@rsg-core/shared/callback.lua', 'shared/config.lua' }
client_scripts { 'client/locks.lua', 'client/games.lua' }
server_scripts { 'server/main.lua' }
files { 'locales/*.json' }
dependencies { 'rsg-core', 'rsg-inventory' }
