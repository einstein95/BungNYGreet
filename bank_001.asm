SECTION "ROM Bank $001", ROMX[$4000], BANK[$1]

FontGfx:
    INCBIN "gfx/font.2bpp"

SpriteGfx:
    INCBIN "gfx/misc_tiles.2bpp"

BungLogoGfx:
    ds 16
    INCBIN "gfx/bung_logo.2bpp"

BungLogoTilemap:
    INCBIN "gfx/bung_logo.tilemap"

GreetingsString:
    db "    Bung Enterprises Wishes All Our Customers A Prosperous and Happy New Year! "
    db "Doctor GB Card allows you to make your own greeting cards for your friends and family. "
    db "Check out www.bung.com.hk     "
