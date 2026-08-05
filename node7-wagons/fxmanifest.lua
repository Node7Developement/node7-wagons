fx_version 'cerulean'
game 'rdr3'

rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'

name 'node7-wagons'
author 'NODE7 Development Studios'
description 'NODE7 wagon ownership, ox_target interaction, persistent storage, keys, locking, trading, and active wagon calling.'
version '1.3.6'

lua54 'yes'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_scripts {
    'client/main.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
}

dependencies {
    'ox_lib',
    'oxmysql',
    'node7-core',
    'node7-inventory',
    'node7-menu',
    'ox_target',
    'node7-lockpick-minigame',
}
