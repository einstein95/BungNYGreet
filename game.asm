; Disassembly of "Bung New Year's Greetings Demo (World) (Demo) (Unl).gb"
; This file was created with:
; mgbdis v3.0 - Game Boy ROM disassembler by Matt Currie and contributors.
; https://github.com/mattcurrie/mgbdis

DEF tiles EQUS "* TILE_SIZE"
DEF tile  EQUS "+ TILE_SIZE *"

INCLUDE "hardware.inc"
INCLUDE "wram.asm"
INCLUDE "bank_000.asm"
INCLUDE "bank_001.asm"

SECTION "ROM Bank $002", ROMX[$4000], BANK[$2]
    nop