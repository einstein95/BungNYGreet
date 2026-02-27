RGBDS ?=
RGBASM  ?= $(RGBDS)rgbasm
RGBFIX  ?= $(RGBDS)rgbfix
RGBGFX  ?= $(RGBDS)rgbgfx
RGBLINK ?= $(RGBDS)rgblink

RGBASMFLAGS  ?= -Weverything -Wtruncation=1
RGBLINKFLAGS ?= -Weverything -Wtruncation=1
RGBFIXFLAGS  ?= -Weverything
RGBGFXFLAGS  ?= -Weverything

IMAGEDEPS = gfx/font.2bpp gfx/misc_tiles.2bpp gfx/bung_logo.2bpp

all: game.gb

gfx/bung_logo.2bpp: RGBGFXFLAGS += -u -t gfx/bung_logo.tilemap -b 1

%.2bpp: %.png
	$(RGBGFX) --colors dmg $(RGBGFXFLAGS) -o $@ $<

game.o: game.asm bank_*.asm $(IMAGEDEPS)
	$(RGBASM) -o game.o -s all:game.state game.asm

game.gb: game.o
	$(RGBLINK) -d -n game.sym -m game.map -o $@ $<
	$(RGBFIX) -v -p 0 -t "BUNGCART" -m MBC1+RAM -r 3 -n 1 -Weverything -Werror $@

	@sha1sum -c roms.sha1

clean:
	rm -f game.o game.gb game.sym game.map
	find . \( -iname '*.2bpp' -o -iname '*.tilemap' \) -exec rm {} +