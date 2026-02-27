; Disassembly of "Bung New Year's Greetings Demo (World) (Demo) (Unl).gb"

SECTION "rst00", ROM0[$0000]
RST_00::
    ret

SECTION "rst10", ROM0[$0010]
RST_10::
    db $80, $40, $20, $10, $08, $04, $02, $01
    db $01, $02, $04, $08, $10, $20, $40, $80

SECTION "rst24", ROM0[$0024]
RST_24:

SECTION "vblank",ROM0[$0040]
VBlankInterrupt::
    push hl
    ld hl, wVBlankHandlerChain
    jp RunInterruptHandlers
    nop

SECTION "lcd", ROM0[$0048]
LCDCInterrupt::
    push hl
    ld hl, wLCDCHandlerChain
    jp RunInterruptHandlers
    nop

SECTION "timer", ROM0[$0050]
TimerOverflowInterrupt::
    push hl
    ld hl, wTimerHandlerChain
    jp RunInterruptHandlers
    nop

SECTION "serial", ROM0[$0058]
SerialTransferCompleteInterrupt::
    push hl
    ld hl, wSerialHandlerChain
    jp RunInterruptHandlers
    nop

SECTION "joypad", ROM0[$0060]
JoypadTransitionInterrupt::
    push hl
    ld hl, wJoypadHandlerChain
    jp RunInterruptHandlers

RunInterruptHandlers:
    push af
    push bc
    push de

.nextHandler:
    ld a, [hl+]
    or [hl]
    jr z, .done

    push hl
    ld a, [hl-]
    ld l, [hl]
    ld h, a
    call CallHL
    pop hl
    inc hl
    jr .nextHandler

.done:
    pop de
    pop bc
    pop af
    pop hl
    reti

CallHL:
    jp hl

SECTION "Header", ROM0[$0100]
Start::
    nop
    jp _Start

    ds $0150 - @

_Start:
    di
    ld d, a                     ; save boot ROM A value (hardware type: $01=DMG, $11=CGB, etc.)
    xor a
    ld sp, $e000
    ; Zero $c000–$dfff (internal WRAM, 8KB)
    ld hl, $dfff
    ld c, $20
    ld b, $00
.clearWRAM:
    ld [hl-], a
    dec b
    jr nz, .clearWRAM
    dec c
    jr nz, .clearWRAM
    ; Zero $fe00–$feff (OAM + unusable region)
    ld hl, $feff
    ld b, $00
.clearOAM:
    ld [hl-], a
    dec b
    jr nz, .clearOAM
    ; Zero $ff80–$ffff (HRAM)
    ld hl, $ffff
    ld b, $80
.clearHRAM:
    ld [hl-], a
    dec b
    jr nz, .clearHRAM
    ld a, d
    ld [wHardwareType], a       ; store hardware type byte for later use
    call WaitForSafeVRAMWindow  ; disable LCD safely
    xor a
    ldh [rSCY], a
    ldh [rSCX], a
    ldh [rSTAT], a
    ldh [rWY], a
    ld a, $07
    ldh [rWX], a                ; window X = 7 (leftmost visible position)
    ; Copy DMA routine to HRAM at $ff80
    ld bc, $ff80
    ld hl, DMARoutine
    ld b, $0a                   ; 10 bytes
.copyDMA:
    ld a, [hl+]
    ldh [c], a
    inc c
    dec b
    jr nz, .copyDMA
    ; Register VBlank handler
    ld bc, $0248                ; address of VBlankHandler (stored in bc = pointer)
    call RegisterVBlankHandler
    ; Register serial handler
    ld bc, $0283                ; address of SerialHandler
    call RegisterSerialHandler
    ; Set palettes
    ld a, $e4                   ; 11 10 01 00 — normal grayscale
    ldh [rBGP], a
    ldh [rOBP0], a
    ld a, $1b                   ; 00 01 10 11 — inverted
    ldh [rOBP1], a
    ld a, $c0                   ; LCD on, BG using $9800, BG tiles $8800-$97ff, OBJ off, BG on
    ldh [rLCDC], a
    ; Enable interrupts: VBlank + Serial
    xor a
    ldh [rIF], a
    ld a, $09                   ; IE: bit 0 (VBlank) + bit 3 (Serial)
    ldh [rIE], a
    ; Init serial: send $66 handshake byte as internal clock
    xor a
    ldh [rNR52], a              ; sound off
    ldh [rSC], a                ; serial control off
    ld a, $66
    ldh [rSB], a                ; serial data = $66 (handshake byte)
    ld a, $80
    ldh [rSC], a                ; start transfer, external clock
    call RST_00                 ; no-op (RST_00 just rets)
    ei
    call MainInit
.hang:
    jr .hang                    ; should never reach here

SECTION "UnrefRet", ROM0[$1E0]
UnreferencedRet:
    ret                         ; padding / alignment ret, never called directly

SECTION "Code", ROM0[$200]

; Switch to "game mode" based on value in L.
; Stores L to wCurrentMode, then jumps to a handler via a jump table at $01e0 + L*4.
SwitchGameMode:
    ld a, l
    ld [wCurrentMode], a        ; store current mode index
    ld bc, $01e0                ; base of mode jump table
    sla l
    sla l                       ; L *= 4 (each entry is 4 bytes)
    add hl, bc
    jp hl                       ; jump to mode handler

; Register a handler into the VBlank handler chain
RegisterVBlankHandler:
    ld hl, wVBlankHandlerChain
    jp AppendHandlerToChain

; Register a handler into the LCDC handler chain
RegisterLCDCHandler:
    ld hl, wLCDCHandlerChain
    jp AppendHandlerToChain

; Register a handler into the Timer handler chain
RegisterTimerHandler:
    ld hl, wTimerHandlerChain
    jp AppendHandlerToChain

; Register a handler into the Serial handler chain
RegisterSerialHandler:
    ld hl, wSerialHandlerChain
    jp AppendHandlerToChain

; Register a handler into the Joypad handler chain
RegisterJoypadHandler:
    ld hl, wJoypadHandlerChain
    jp AppendHandlerToChain

; Remove handler BC from the chain pointed to by HL.
; Walks the 2-byte pointer chain; when it finds an entry matching BC, zeroes it.
; Returns A=1 if found and removed, A=0 (via ret z) if not found.
RemoveHandlerFromChain:
    ld a, [hl+]
    ld e, a
    ld d, [hl]
    or d
    ret z                       ; end of chain, not found
    ld a, e
    cp c
    jr nz, RemoveHandlerFromChain
    ld a, d
    cp b
    jr nz, RemoveHandlerFromChain
    ; Found — zero the slot
    xor a
    ld [hl-], a
    ld [hl], a
    inc a                       ; A = 1 (success)
    ret

; Walk the chain at HL, find the first empty (zero) slot, write BC into it.
AppendHandlerToChain:
.findEmpty:
    ld a, [hl+]
    or [hl]
    jr z, .found
    inc hl
    jr .findEmpty
.found:
    ld [hl], b
    dec hl
    ld [hl], c
    ret

DeadCode:
    ; Dead code — unreachable block
    call $ff80                  ; call DMA routine in HRAM
    ld a, $01
    ld [wVBlankFlag], a
    ret

; Wait for the next VBlank (spin until wVBlankFlag is set by VBlank handler, then clear it).
; Halts if LCD is off (no point waiting).
WaitForVBlank:
    ldh a, [rLCDC]
    add a                       ; shift bit 7 into carry — LCD on?
    ret nc                      ; LCD off, return immediately
.wait:
    halt
    nop
    ld a, [wVBlankFlag]         ; VBlank flag
    or a
    jr z, .wait
    xor a
    ld [wVBlankFlag], a         ; clear flag
    ret

; Disable the LCD by waiting for a safe scanline window (LY 0x91–0x91),
; then clearing bit 7 of LCDC. Must be called with LCD on.
WaitForSafeVRAMWindow:
    ldh a, [rLCDC]
    add a
    ret nc                      ; LCD already off
.waitBelow:
    ldh a, [rLY]
    cp $92
    jr nc, .waitBelow           ; wait until LY < $92
.waitAbove:
    ldh a, [rLY]
    cp $91
    jr c, .waitAbove            ; wait until LY >= $91
    ; Now in the safe window: LY == $91
    ldh a, [rLCDC]
    and $7f                     ; clear LCD enable bit
    ldh [rLCDC], a
    ret

; DMA launch routine — copied to HRAM at $ff80 during init.
; Triggers OAM DMA from $c000, then busy-waits 40 cycles for it to complete.
DMARoutine:
    ld   a, $C0
    ldh  [rDMA], a              ; start DMA from $c000
    ld   a, $28                 ; 40 iterations
.wait:
    dec  a
    jr   nz, .wait
    ret

; Serial interrupt handler — parses link cable communication state machine.
; wSerialState holds the current serial state.
SerialHandler:
    ld a, [wSerialState]
    cp $02
    jr nz, .checkState1
    ; State 2: receive data byte
    ldh a, [rSB]
    ld [wSerialRecvByte], a     ; store received byte
    ld a, $00
    jr .gotHandshake
.checkState1:
    cp $01
    jr nz, .restartTransfer
    ; State 1: check for $55 handshake
    ldh a, [rSB]
    cp $55
    jr z, .gotHandshake
    ld a, $04                   ; unexpected byte — error state
    jr .writeState
.gotHandshake:
    ld a, $00
.writeState:
    ld [wSerialState], a
    xor a
    ldh [rSC], a
    ld a, $66
    ldh [rSB], a                ; queue next handshake byte
.restartTransfer:
    ld a, $80
    ldh [rSC], a                ; restart transfer
    ret

Thunk:
    ; Reads return address from stack, uses low byte as mode index
    ; to call SwitchGameMode. Effectively a computed goto from a call site.
    ld hl, sp+$02
    ld l, [hl]
    ld h, $00
    call SwitchGameMode
    ret

; Enable interrupts
EnableInterrupts:
    ei
    ret

; Disable interrupts
DisableInterrupts:
    di
    ret

; Reload hardware type byte and jump back to _Start
SoftReset:
    ld a, [wHardwareType]
    jp _Start

; Temporarily replace IE with a new value from the stack, re-enable interrupts.
; Caller pushes desired IE value, calls this. On return, new IE is active.
SetInterruptEnable:
    di
    ld hl, sp+$02
    xor a
    ldh [rIF], a                ; clear pending interrupts
    ld a, [hl]
    ldh [rIE], a
    ei
    ret

; Register a VBlank handler (stack-argument version — C calling convention wrapper).
RegisterVBlankHandlerStack:
    push bc
    ld hl, sp+$04
    ld c, [hl]
    inc hl
    ld b, [hl]
    call RegisterVBlankHandler
    pop bc
    ret

RegisterLCDCHandlerStack:
    push bc
    ld hl, sp+$04
    ld c, [hl]
    inc hl
    ld b, [hl]
    call RegisterLCDCHandler
    pop bc
    ret

RegisterTimerHandlerStack:
    push bc
    ld hl, sp+$04
    ld c, [hl]
    inc hl
    ld b, [hl]
    call RegisterTimerHandler
    pop bc
    ret

RegisterSerialHandlerStack:
    push bc
    ld hl, sp+$04
    ld c, [hl]
    inc hl
    ld b, [hl]
    call RegisterSerialHandler
    pop bc
    ret

RegisterJoypadHandlerStack:
    push bc
    ld hl, sp+$04
    ld c, [hl]
    inc hl
    ld b, [hl]
    call RegisterJoypadHandler
    pop bc
    ret

; VRAM write loop with STAT mode-0 gating.
; Reads from StringStartPos. Loops until destination pointer
; reaches VRAMWriteEnd.
VRAMWriteGated_Loop:
    add sp, -$02
    push bc
    ; Load start address from StringStartPos
    ld a, [StringStartPos+1]
    ld d, a
    ld a, [StringStartPos]
    ld e, a
    ld hl, sp+$02
    ld a, e
    ld [hl+], a
    ld [hl], d                  ; push start address onto stack frame
    jp .checkEnd
.waitMode0:
    ; Wait for STAT mode 0 (HBlank) before writing
    ldh a, [rSTAT]
    ld e, a
    ld a, $03
    and e
    ld e, a
    cp $00
    jp nz, .waitMode0
    ; Write $80 to VRAM at (ptr + VRAMWriteOffsetB)
    ld hl, sp+$02
    ld a, [hl+]
    ld d, [hl]
    ld e, a
    ld a, [VRAMWriteOffsetB+1]
    ld b, a
    ld a, [VRAMWriteOffsetB]
    ld c, a
    ld a, e
    add c
    ld e, a
    ld a, d
    adc b
    ld d, a
    ld a, $80
    ld [de], a
    ; Advance pointer by Stride
    ld hl, sp+2
    ld a, [hl+]
    ld d, [hl]
    ld e, a
    ld a, [Stride+1]
    ld b, a
    ld a, [Stride]
    ld c, a
    ld a, e
    add c
    ld e, a
    ld a, d
    adc b
    ld d, a
    ld hl, sp+2
    ld a, e
    ld [hl+], a
    ld [hl], d
.checkEnd:
    ld hl, sp+2
    ld a, [hl+]
    ld d, [hl]
    ld e, a
    ld a, [VRAMWriteEnd+1]
    ld b, a
    ld a, [VRAMWriteEnd]
    ld c, a
    ld a, d
    cp b
    jr nz, .notDone
    ld a, e
    cp c
.notDone:
    jp c, .waitMode0
    pop bc
    add sp, 2
    ret

; Scrolling text renderer — updates SCX/SCY and writes one tile per 8 scanlines
; into the window tilemap. Reads characters from GreetingsString.
; $c0f8 = current write position in tilemap VRAM
; $c0fa = column index within current row
; $c0fb = scroll counter (indexes into sine/scroll table)
; $c0fc = fine scroll X counter
ScrollTextUpdate:
    add sp, -$03
    push bc
    ; Update SCX from scroll table
    ld a, [wFineScrollX]
    ld e, a
    ldh [rSCX], a
    ld a, [wScrollTableIndex]
    ld c, a
    ld d, c
    inc d
    ld a, d
    ld [wScrollTableIndex], a               ; advance scroll position
    ; Look up SCY from ScrollTextTable @ $075c (page_base + c + $5c)
    ld a, c
    add LOW(ScrollTextTable)
    ld c, a
    ld a, $00
    adc HIGH(ScrollTextTable)
    ld b, a
    ld a, [bc]
    ld c, a
    ldh [rSCY], a
    ; Every 8 fine-scroll ticks, write the next character tile
    inc e
    ld a, e
    ld [wFineScrollX], a
    ld e, a
    ld a, $07
    and e
    ld e, a
    cp $00
    jp nz, .done                ; not on an 8-tick boundary yet
    ; Fetch next character from GreetingsString
    ld a, [wStringWritePos+1]
    ld d, a
    ld a, [wStringWritePos]
    ld e, a
    ld hl, GreetingsString
    add hl, de
    ld d, h
    ld e, l
    ld a, [de]                  ; raw character byte
    push af
    inc sp
    call RemapCharTile          ; remap to tile index
    inc sp
    ; Save remapped tile index to stack
    ld hl, sp+$04
    ld [hl], e
    ld hl, sp+$03
    ld [hl], $00
    ; Remap uppercase range: chars $61–$7a ($61+$80 wraps below $c1)
    ld hl, sp+$04
    ld e, [hl]
    ld a, e
    add $80
    cp $c1
    jp c, .skipUpper
    ld a, e
    add $80
    cp $db
    jp nc, .skipUpper
    ld hl, sp+$04
    ld e, [hl]
    ld a, e
    sub $40                     ; shift uppercase into tile range
    ld e, a
    ld hl, sp+$03
    ld [hl], e
.skipUpper:
    ; Remap digit range: chars $30–$39
    ld hl, sp+$04
    ld e, [hl]
    ld a, e
    add $80
    cp $b0
    jp c, .skipDigit
    ld a, e
    add $80
    cp $ba
    jp nc, .skipDigit
    ld hl, sp+$04
    ld e, [hl]
    ld a, e
    sub $15                     ; shift digits into tile range
    ld e, a
    ld hl, sp+$03
    ld [hl], e
.skipDigit:
    ; Remap punctuation to special tile indices
    ld hl, sp+$04
    ld a, '!'
    cp [hl]
    jp nz, .notBang
    ld hl, sp+$03
    ld [hl], $25
.notBang:
    ld hl, sp+$04
    ld a, '?'
    cp [hl]
    jp nz, .notQuestion
    ld hl, sp+$03
    ld [hl], $26
.notQuestion:
    ld hl, sp+$04
    ld a, '.'
    cp [hl]
    jp nz, .notPeriod
    ld hl, sp+$03
    ld [hl], $27
.notPeriod:
    ld hl, sp+$04
    ld a, ','
    cp [hl]
    jp nz, .notComma
    ld hl, sp+$03
    ld [hl], $28
.notComma:
    ; Write tile to VRAM (wait for HBlank)
    ld a, [wTileColumnIndex]
    ld e, a
    add $15
    ld e, a
    ld a, $1f
    and e
    ld e, a
    ld hl, sp+$02
    ld [hl], e                  ; X tile position (wraps at 32)
.waitHBlank:
    ldh a, [rSTAT]
    ld e, a
    ld a, $03
    and e
    ld e, a
    cp $00
    jp nz, .waitHBlank
    ld hl, sp+$02
    ld e, [hl]
    ld d, $00
    ld a, [VRAMWriteOffsetA+1]
    ld b, a
    ld a, [VRAMWriteOffsetA]
    ld c, a
    ld a, e
    add c
    ld e, a
    ld a, d
    adc b
    ld d, a
    ld hl, sp+$03
    ld c, [hl]
    ld a, c
    add $80                     ; offset into tile bank
    ld c, a
    ld [de], a                  ; write tile index to VRAM
    ; Advance string position
    ld hl, wTileColumnIndex
    inc [hl]
    ld a, [wStringWritePos+1]
    ld d, a
    ld a, [wStringWritePos]
    ld e, a
    ld a, [Stride+1]
    ld b, a
    ld a, [Stride]
    ld c, a
    ld a, e
    add c
    ld e, a
    ld a, d
    adc b
    ld d, a
    ld a, e
    ld [wStringWritePos], a
    ld a, d
    ld [wStringWritePos+1], a
    ; Check if we've reached the end of string buffer
    ld d, a
    ld a, [wStringWritePos]
    ld e, a
    ld a, [StringEndPos+1]
    ld b, a
    ld a, [StringEndPos]
    ld c, a
    ld a, d
    cp b
    jr nz, .notEnd
    ld a, e
    cp c
.notEnd:
    jp c, .done
    ; Wrap string position back to start
    ld a, [StringStartPos+1]
    ld d, a
    ld a, [StringStartPos]
    ld e, a
    ld [wStringWritePos], a
    ld a, d
    ld [wStringWritePos+1], a
.done:
    pop bc
    add sp, $03
    ret

; Render one row of sprite entries from two parallel tables (column A and column B).
; Iterates 16 entries; each entry uses a byte from table A ($0a5c base) and
; table B ($095c base), plus a shared Y offset from wSpriteRowIndex.
; After all 16 entries, increments wSpriteRowIndex (row counter).
RenderSpriteRow:
    add sp, -$03
    push bc
    ld hl, sp+$04
    ld [hl], $00
    jp .checkDone
.nextSprite:
    ; Load X position from RenderSpriteRowTableA (base $0a5c + wSpriteRowIndex + index)
    ld a, [wSpriteRowIndex]
    ld e, a
    ld hl, sp+$02
    ld a, e
    add [hl]
    ld c, a
    add LOW(RenderSpriteRowTableA)
    ld c, a
    ld a, $00
    adc HIGH(RenderSpriteRowTableA)
    ld b, a
    ld a, [bc]                  ; X byte from table A
    push af
    inc sp
    ; Load tile index RenderSpriteRowTableB (base $095c + wSpriteRowIndex + index)
    ld hl, sp+$04
    ld a, e
    add [hl]
    ld e, a
    add LOW(RenderSpriteRowTableB)
    ld e, a
    ld a, $00
    adc HIGH(RenderSpriteRowTableB)
    ld d, a
    ld a, [de]                  ; tile byte from table B
    push af
    inc sp
    ; Load Y position from stack arg
    ld hl, sp+$06
    ld a, [hl]
    push af
    inc sp
    call WriteSpriteEntry       ; write (Y, tile, X) to OAM shadow
    add sp, $03
    ; Advance Y and X offsets for next sprite
    ld hl, sp+$03
    ld a, [hl]
    add $09
    ld [hl], a                  ; Y += 9
    ld hl, sp+$02
    ld a, [hl]
    add $0d
    ld [hl], a                  ; X += 13
    ld hl, sp+$04
    inc [hl]                    ; sprite index++
.checkDone:
    ld hl, sp+$04
    ld a, [hl]
    cp $10
    jp c, .nextSprite           ; loop for all 16 sprites
    ld hl, wSpriteRowIndex
    inc [hl]                    ; advance row counter
    pop bc
    add sp, $03
    ret

VBlankHandler:
    call ScrollTextUpdate
    ret

; Main initialization and main loop entry point.
; Sets up display, loads tiles, shows logo, starts scroll.
MainInit:
    dec sp
    call WaitForSafeVRAMWindow
    ; Load tile graphics into VRAM
    ld de, FontGfx
    push de
    ld a, 60                    ; tile count = 60
    push af
    inc sp
    ld a, $80                   ; starting tile index
    push af
    inc sp
    call LoadTilesToVRAM_BankSwitch
    add sp, $04
    call VRAMWriteGated_Loop
    ; Enable BG display
    ldh a, [rLCDC]
    or $01
    ldh [rLCDC], a
    ; Load additional tiles
    ld de, BungLogoGfx
    push de
    ld a, 120                   ; tile count = 120
    push af
    inc sp
    ld a, $00                   ; starting tile index
    push af
    inc sp
    call LoadTilesToVRAM_BankSwitch
    add sp, $04
    ; Load logo tilemap
    ld de, BungLogoTilemap
    push de
    ld a, 18                    ; height = 18 tiles
    push af
    inc sp
    ld a, 20                    ; width = 20 tiles
    push af
    inc sp
    ld a, 0                     ; X offset
    push af
    inc sp
    ld a, 0                     ; Y offset
    push af
    inc sp
    call WriteTilemapRect
    add sp, $06
    ; Enable window display
    ldh a, [rLCDC]
    or $20
    ldh [rLCDC], a
    ; Load sprite tiles
    ld de, SpriteGfx
    push de
    ld a, 6                     ; tile count = 6
    push af
    inc sp
    ld a, $00                   ; starting tile index
    push af
    inc sp
    call LoadTilesDirectToVRAM
    add sp, $04
    ld hl, sp+$00
    ld [hl], $00
    jp .checkFade
.fadeStep:
    ld a, $00
    push af
    inc sp
    ld hl, sp+$01
    ld a, [hl]
    push af
    inc sp
    call FadeInStep
    add sp, $02
    ld hl, sp+$00
    inc [hl]
.checkFade:
    ld hl, sp+$00
    ld a, [hl]
    cp 32                      ; 32 fade steps
    jp c, .fadeStep
    ; Switch to sprite/OBJ mode
    ldh a, [rLCDC]
    and $fb                     ; disable window
    ldh [rLCDC], a
    ldh a, [rLCDC]
    or $02                      ; enable OBJ
    ldh [rLCDC], a
    ldh a, [rLCDC]
    or $80
    ldh [rLCDC], a
    call DisableInterrupts
    ld de, VBlankHandler
    push de
    call RegisterVBlankHandlerStack
    add sp, 2
    call EnableInterrupts
    ; Set IE to $03 (VBlank + LCD STAT)
    ld a, $03
    push af
    inc sp
    call SetInterruptEnable
    inc sp
    ; Set string write position to start of tilemap
    ld a, [StringStartPos+1]
    ld d, a
    ld a, [StringStartPos]
    ld e, a
    ld [wStringWritePos], a
    ld a, d
    ld [wStringWritePos+1], a
.mainLoop:
    call WaitForVBlank
    call RenderSpriteRow
    ld a, 7
    ldh [rWX], a
    ld a, [wWindowYTableIndex]
    ld e, a
    ld c, e
    inc c
    ld a, c
    ld [wWindowYTableIndex], a
    ld a, e
    add 92
    ld e, a
    ld a, 0
    adc 11
    ld d, a
    ld a, [de]
    ld e, a
    add 100
    ld e, a
    ldh [rWY], a                ; scroll window Y from table
    jp .mainLoop
    inc sp
    ret

; Write sprite Y+tile entry to OAM shadow at $c000 (slot = C*4)
WriteOAMEntry_YTile:
    ld hl, wOAMShadow
    sla c
    sla c                       ; slot *= 4
    ld b, 0
    add hl, bc
    ld a, e                     ; Y
    ld [hl+], a
    ld a, d                     ; tile
    ld [hl+], a
    ret

; Wrapper: pops C (slot), D (tile), E (Y) from stack and calls WriteOAMEntry_YTile
WriteSpriteEntry:
    push bc
    ld hl, sp+4
    ld c, [hl]
    inc hl
    ld d, [hl]
    inc hl
    ld e, [hl]
    call WriteOAMEntry_YTile
    pop bc
    ret

; Load tile data into VRAM at $9000 (signed tile addressing).
; Handles bank switching based on LCDC bit 4.
; Falls through to LoadTilesDirectToVRAM if bit 4 set.
LoadTilesToVRAM_BankSwitch:
    ldh a, [rLCDC]
    bit 4, a
    jp nz, LoadTilesDirectToVRAM
    push bc
    ld hl, sp+7
    ld b, [hl]                  ; tile count high
    dec hl
    ld c, [hl]                  ; tile count low
    dec hl
    ld e, [hl]                  ; tile index
    dec hl
    ld l, [hl]                  ; source address low (H loaded below)
    push hl
    xor a
    or e
    jr nz, .hasTileIndex
    ld de, $1000                ; default: 4096 bytes ($1000)
    jr .gotSize
.hasTileIndex:
    ld h, 0
    ld l, e
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl                  ; e * 16 bytes per tile
    ld d, h
    ld e, l
.gotSize:
    pop hl
    ld a, l
    rlca
    sbc a                       ; sign-extend bit 7 of L into A
    ld h, a
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl                  ; hl = tile index * 16
    push bc
    ld bc, $9000
    add hl, bc                  ; VRAM destination = $9000 + offset
    pop bc
.writeLoop:
    ; Wrap around within $9000–$97ff / $9800 boundary using bit manipulation
    bit 3, h
    jr z, .noWrap
    bit 4, h
    jr z, .noWrap
    res 4, h
.noWrap:
    ldh a, [rSTAT]
    and $02
    jr nz, .noWrap              ; wait for mode 0 or 1 (not mode 2/3)
    ld a, [bc]
    ld [hl+], a
    inc bc
    dec de
    ld a, d
    or e
    jr nz, .writeLoop
    pop bc
    ret

; Load tile data directly into VRAM at $8000 (unsigned tile addressing).
LoadTilesDirectToVRAM:
    push bc
    ld hl, sp+7
    ld b, [hl]
    dec hl
    ld c, [hl]
    dec hl
    ld e, [hl]
    dec hl
    ld l, [hl]
    push hl
    xor a
    or e
    jr nz, .hasTileIndex
    ld de, $1000
    jr .gotSize
.hasTileIndex:
    ld h, 0
    ld l, e
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld d, h
    ld e, l
.gotSize:
    pop hl
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl                  ; hl = tile index * 16
    push bc
    ld bc, $8000
    add hl, bc                  ; VRAM destination = $8000 + offset
    pop bc
    call VRAMCopyLoop
    pop bc
    ret

; Write a tile map rectangle to VRAM.
; Args (stack): source ptr (DE), height, width, X offset, Y offset
WriteTilemapRect:
    push bc
    ld hl, sp+4
    ld d, [hl]
    inc hl
    ld e, [hl]                  ; DE = source data pointer
    ld hl, sp+9
    ld b, [hl]
    dec hl
    ld c, [hl]                  ; BC = source pointer (alt)
    dec hl
    ld a, [hl-]
    ld h, [hl]
    ld l, a                     ; HL = width/height/offset args
    call WriteTilemapRect_WindowSelect
    pop bc
    ret

; Character tile remapping for the scroll text.
; Converts ASCII punctuation in the range $61–$79 by subtracting $20.
; Returns remapped value in E.
RemapCharTile:
    dec sp
    ld hl, sp+3
    ld e, [hl]
    ld a, e
    add $80
    cp $e1
    jp c, .noRemap              ; below lowercase range
    ld a, e
    add $80
    cp $fa
    jr z, .doRemap
    jp nc, .noRemap             ; above lowercase range
.doRemap:
    ld hl, sp+3
    ld e, [hl]
    ld a, e
    sub $20                     ; shift down by $20
    ld e, a
    ld hl, sp+0
    ld [hl], e
    jp .return
.noRemap:
    ld hl, sp+3
    ld e, [hl]
    ld hl, sp+0
    ld [hl], e
.return:
    ld hl, sp+0
    ld e, [hl]
    inc sp
    ret


; Write OAM entry X byte to OAM shadow at $c002 (slot = C*4)
WriteOAMEntry_X:
    ld hl, wOAMShadow+2
    sla c
    sla c
    ld b, 0
    add hl, bc
    ld a, d                     ; X position
    ld [hl], a
    ret

; Wrapper: pops C (slot), D (X) from stack and calls WriteOAMEntry_X
FadeInStep:
    push bc
    ld hl, sp+4
    ld c, [hl]
    inc hl
    ld d, [hl]
    call WriteOAMEntry_X
    pop bc
    ret

; Copy BC bytes from BC to HL, waiting for VRAM access (STAT mode 0/1) each byte.
VRAMCopyLoop:
.wait:
    ldh a, [rSTAT]
    and $02
    jr nz, .wait
    ld a, [bc]
    ld [hl+], a
    inc bc
    dec de
    ld a, d
    or e
    jr nz, .wait
    ret

VRAMCopyLoopAlt:
    ; Unreferenced copy variant (reads BC/DE/HL from deep stack)
    push bc
    ld hl, sp+9
    ld d, [hl]
    dec hl
    ld e, [hl]
    dec hl
    ld b, [hl]
    dec hl
    ld c, [hl]
    dec hl
    ld a, [hl-]
    ld l, [hl]
    ld h, a
    call VRAMCopyLoop
    pop bc
    ret


; Select tilemap base address based on LCDC bit 6 (window tilemap select).
; Then fall through into WriteTilemapRectInner.
WriteTilemapRect_WindowSelect:
    push hl
    ldh a, [rLCDC]
    bit 6, a
    jr nz, .useHigh
    ld hl, $9800
    jr WriteTilemapRectInner
.useHigh:
    ld hl, $9c00
    jr WriteTilemapRectInner

WriteTilemapRect_WindowSelect_Alt:
    ; (Alternate version checking LCDC bit 3 — BG tilemap select — dead/unreachable)
    push hl
    ldh a, [rLCDC]
    bit 3, a
    jr nz, .useHigh
    ld hl, $9800
    jr WriteTilemapRectInner
.useHigh:
    ld hl, $9c00

; Write a width×height block of tiles from BC into VRAM tilemap at HL,
; offset by (D columns, E rows). Each row is 32 tiles wide in VRAM.
WriteTilemapRectInner:
    push bc
    xor a
    or e
    jr z, .noRowOffset
    ld bc, 32                   ; 32 tiles per row
.advanceRows:
    add hl, bc
    dec e
    jr nz, .advanceRows
.noRowOffset:
    ld b, 0
    ld c, d                     ; D = column offset
    add hl, bc                  ; advance to column
    pop bc
    pop de
    push hl
    push de
.writeRow:
    ldh a, [rSTAT]
    and $02
    jr nz, .writeRow            ; wait for HBlank
    ld a, [bc]
    ld [hl+], a
    inc bc
    dec d
    jr nz, .writeRow            ; write D tiles across
    pop hl                      ; restore row start
    ld d, h
    pop hl
    dec e
    jr z, .done                 ; E rows written
    push bc
    ld bc, 32
    add hl, bc                  ; advance to next row
    pop bc
    push hl
    push de
    jr .writeRow
.done:
    ret

WriteTilemapRectInnerWrapper:
    ; Unreferenced wrapper for WriteTilemapRectInner with full stack args
    push bc
    ld hl, sp+11
    ld b, [hl]
    dec hl
    ld c, [hl]
    dec hl
    ld d, [hl]
    dec hl
    ld e, [hl]
    ld hl, sp+4
    push de
    ld d, [hl]
    inc hl
    ld e, [hl]
    inc hl
    ld a, [hl+]
    ld l, [hl]
    ld h, a
    call WriteTilemapRectInner
    pop bc
    ret

ScrollTextTable:
    ; Small sine, signed — used for SCY (vertical BG scroll)
    db $00, $00, $00, $01, $01, $01, $02, $02, $03, $03, $03, $04, $04, $05, $05, $05
    db $06, $06, $06, $07, $07, $07, $08, $08, $08, $09, $09, $09, $0A, $0A, $0A, $0B
    db $0B, $0B, $0B, $0C, $0C, $0C, $0C, $0D, $0D, $0D, $0D, $0D, $0E, $0E, $0E, $0E
    db $0E, $0E, $0F, $0F, $0F, $0F, $0F, $0F, $0F, $0F, $0F, $0F, $0F, $0F, $0F, $0F
    db $10, $0F, $0F, $0F, $0F, $0F, $0F, $0F, $0F, $0F, $0F, $0F, $0F, $0F, $0F, $0E
    db $0E, $0E, $0E, $0E, $0E, $0D, $0D, $0D, $0D, $0D, $0C, $0C, $0C, $0C, $0B, $0B
    db $0B, $0B, $0A, $0A, $0A, $09, $09, $09, $08, $08, $08, $07, $07, $07, $06, $06
    db $06, $05, $05, $05, $04, $04, $03, $03, $03, $02, $02, $01, $01, $01, $00, $00
    db $00, $00, $00, $FF, $FF, $FF, $FE, $FE, $FD, $FD, $FD, $FC, $FC, $FB, $FB, $FB
    db $FA, $FA, $FA, $F9, $F9, $F9, $F8, $F8, $F8, $F7, $F7, $F7, $F6, $F6, $F6, $F5
    db $F5, $F5, $F5, $F4, $F4, $F4, $F4, $F3, $F3, $F3, $F3, $F3, $F2, $F2, $F2, $F2
    db $F2, $F2, $F1, $F1, $F1, $F1, $F1, $F1, $F1, $F1, $F1, $F1, $F1, $F1, $F1, $F1
    db $F0, $F1, $F1, $F1, $F1, $F1, $F1, $F1, $F1, $F1, $F1, $F1, $F1, $F1, $F1, $F2
    db $F2, $F2, $F2, $F2, $F2, $F3, $F3, $F3, $F3, $F3, $F4, $F4, $F4, $F4, $F5, $F5
    db $F5, $F5, $F6, $F6, $F6, $F7, $F7, $F7, $F8, $F8, $F8, $F9, $F9, $F9, $FA, $FA
    db $FA, $FB, $FB, $FB, $FC, $FC, $FD, $FD, $FD, $FE, $FE, $FF, $FF, $FF, $00, $00

    ; Medium sine, signed — used for SCX (horizontal BG scroll)
    db $20, $1F, $1F, $1F, $1F, $1F, $1F, $1F, $1F, $1F, $1F, $1E, $1E, $1E, $1E, $1D
    db $1D, $1D, $1C, $1C, $1C, $1B, $1B, $1B, $1A, $1A, $19, $19, $18, $18, $17, $17
    db $16, $16, $15, $14, $14, $13, $13, $12, $11, $11, $10, $0F, $0F, $0E, $0D, $0C
    db $0C, $0B, $0A, $0A, $09, $08, $07, $07, $06, $05, $04, $03, $03, $02, $01, $00
    db $00, $00, $FF, $FE, $FD, $FD, $FC, $FB, $FA, $F9, $F9, $F8, $F7, $F6, $F6, $F5
    db $F4, $F4, $F3, $F2, $F1, $F1, $F0, $EF, $EF, $EE, $ED, $ED, $EC, $EC, $EB, $EA
    db $EA, $E9, $E9, $E8, $E8, $E7, $E7, $E6, $E6, $E5, $E5, $E5, $E4, $E4, $E4, $E3
    db $E3, $E3, $E2, $E2, $E2, $E2, $E1, $E1, $E1, $E1, $E1, $E1, $E1, $E1, $E1, $E1
    db $E0, $E1, $E1, $E1, $E1, $E1, $E1, $E1, $E1, $E1, $E1, $E2, $E2, $E2, $E2, $E3
    db $E3, $E3, $E4, $E4, $E4, $E5, $E5, $E5, $E6, $E6, $E7, $E7, $E8, $E8, $E9, $E9
    db $EA, $EA, $EB, $EC, $EC, $ED, $ED, $EE, $EF, $EF, $F0, $F1, $F1, $F2, $F3, $F4
    db $F4, $F5, $F6, $F6, $F7, $F8, $F9, $F9, $FA, $FB, $FC, $FD, $FD, $FE, $FF, $00
    db $00, $00, $01, $02, $03, $03, $04, $05, $06, $07, $07, $08, $09, $0A, $0A, $0B
    db $0C, $0C, $0D, $0E, $0F, $0F, $10, $11, $11, $12, $13, $13, $14, $14, $15, $16
    db $16, $17, $17, $18, $18, $19, $19, $1A, $1A, $1B, $1B, $1B, $1C, $1C, $1C, $1D
    db $1D, $1D, $1E, $1E, $1E, $1E, $1F, $1F, $1F, $1F, $1F, $1F, $1F, $1F, $1F, $1F

RenderSpriteRowTableB:
    ; Large positive sine — likely sprite tile indices (table B in RenderSpriteRow)
    db $50, $51, $53, $54, $56, $57, $59, $5A, $5C, $5E, $5F, $61, $62, $64, $65, $67
    db $68, $69, $6B, $6C, $6E, $6F, $70, $72, $73, $74, $76, $77, $78, $79, $7A, $7C
    db $7D, $7E, $7F, $80, $81, $82, $83, $84, $85, $86, $86, $87, $88, $89, $89, $8A
    db $8B, $8B, $8C, $8C, $8D, $8D, $8E, $8E, $8E, $8F, $8F, $8F, $8F, $8F, $8F, $8F
    db $90, $8F, $8F, $8F, $8F, $8F, $8F, $8F, $8E, $8E, $8E, $8D, $8D, $8C, $8C, $8B
    db $8B, $8A, $89, $89, $88, $87, $86, $86, $85, $84, $83, $82, $81, $80, $7F, $7E
    db $7D, $7C, $7A, $79, $78, $77, $76, $74, $73, $72, $70, $6F, $6E, $6C, $6B, $69
    db $68, $67, $65, $64, $62, $61, $5F, $5E, $5C, $5A, $59, $57, $56, $54, $53, $51
    db $50, $4F, $4D, $4C, $4A, $49, $47, $46, $44, $42, $41, $3F, $3E, $3C, $3B, $39
    db $38, $37, $35, $34, $32, $31, $30, $2E, $2D, $2C, $2A, $29, $28, $27, $26, $24
    db $23, $22, $21, $20, $1F, $1E, $1D, $1C, $1B, $1A, $1A, $19, $18, $17, $17, $16
    db $15, $15, $14, $14, $13, $13, $12, $12, $12, $11, $11, $11, $11, $11, $11, $11
    db $10, $11, $11, $11, $11, $11, $11, $11, $12, $12, $12, $13, $13, $14, $14, $15
    db $15, $16, $17, $17, $18, $19, $1A, $1A, $1B, $1C, $1D, $1E, $1F, $20, $21, $22
    db $23, $24, $26, $27, $28, $29, $2A, $2C, $2D, $2E, $30, $31, $32, $34, $35, $37
    db $38, $39, $3B, $3C, $3E, $3F, $41, $42, $44, $46, $47, $49, $4A, $4C, $4D, $4F

RenderSpriteRowTableA:
    ; Full-range sine — likely sprite X positions (table A in RenderSpriteRow)
    db $88, $87, $87, $87, $87, $87, $87, $87, $86, $86, $86, $85, $85, $84, $84, $83
    db $83, $82, $81, $81, $80, $7F, $7E, $7E, $7D, $7C, $7B, $7A, $79, $78, $77, $76
    db $75, $74, $72, $71, $70, $6F, $6E, $6C, $6B, $6A, $68, $67, $66, $64, $63, $61
    db $60, $5F, $5D, $5C, $5A, $59, $57, $56, $54, $52, $51, $4F, $4E, $4C, $4B, $49
    db $48, $47, $45, $44, $42, $41, $3F, $3E, $3C, $3A, $39, $37, $36, $34, $33, $31
    db $30, $2F, $2D, $2C, $2A, $29, $28, $26, $25, $24, $22, $21, $20, $1F, $1E, $1C
    db $1B, $1A, $19, $18, $17, $16, $15, $14, $13, $12, $12, $11, $10, $0F, $0F, $0E
    db $0D, $0D, $0C, $0C, $0B, $0B, $0A, $0A, $0A, $09, $09, $09, $09, $09, $09, $09
    db $08, $09, $09, $09, $09, $09, $09, $09, $0A, $0A, $0A, $0B, $0B, $0C, $0C, $0D
    db $0D, $0E, $0F, $0F, $10, $11, $12, $12, $13, $14, $15, $16, $17, $18, $19, $1A
    db $1B, $1C, $1E, $1F, $20, $21, $22, $24, $25, $26, $28, $29, $2A, $2C, $2D, $2F
    db $30, $31, $33, $34, $36, $37, $39, $3A, $3C, $3E, $3F, $41, $42, $44, $45, $47
    db $48, $49, $4B, $4C, $4E, $4F, $51, $52, $54, $56, $57, $59, $5A, $5C, $5D, $5F
    db $60, $61, $63, $64, $66, $67, $68, $6A, $6B, $6C, $6E, $6F, $70, $71, $72, $74
    db $75, $76, $77, $78, $79, $7A, $7B, $7C, $7D, $7E, $7E, $7F, $80, $81, $81, $82
    db $83, $83, $84, $84, $85, $85, $86, $86, $86, $87, $87, $87, $87, $87, $87, $87

    ; Very small sine, signed — possibly a secondary wobble
    db $00, $00, $00, $00, $00, $00, $01, $01, $01, $01, $01, $02, $02, $02, $02, $02
    db $03, $03, $03, $03, $03, $03, $04, $04, $04, $04, $04, $04, $05, $05, $05, $05
    db $05, $05, $05, $06, $06, $06, $06, $06, $06, $06, $06, $06, $07, $07, $07, $07
    db $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07
    db $08, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07
    db $07, $07, $07, $07, $07, $06, $06, $06, $06, $06, $06, $06, $06, $06, $05, $05
    db $05, $05, $05, $05, $05, $04, $04, $04, $04, $04, $04, $03, $03, $03, $03, $03
    db $03, $02, $02, $02, $02, $02, $01, $01, $01, $01, $01, $00, $00, $00, $00, $00
    db $00, $00, $00, $00, $00, $00, $FF, $FF, $FF, $FF, $FF, $FE, $FE, $FE, $FE, $FE
    db $FD, $FD, $FD, $FD, $FD, $FD, $FC, $FC, $FC, $FC, $FC, $FC, $FB, $FB, $FB, $FB
    db $FB, $FB, $FB, $FA, $FA, $FA, $FA, $FA, $FA, $FA, $FA, $FA, $F9, $F9, $F9, $F9
    db $F9, $F9, $F9, $F9, $F9, $F9, $F9, $F9, $F9, $F9, $F9, $F9, $F9, $F9, $F9, $F9
    db $F8, $F9, $F9, $F9, $F9, $F9, $F9, $F9, $F9, $F9, $F9, $F9, $F9, $F9, $F9, $F9
    db $F9, $F9, $F9, $F9, $F9, $FA, $FA, $FA, $FA, $FA, $FA, $FA, $FA, $FA, $FB, $FB
    db $FB, $FB, $FB, $FB, $FB, $FC, $FC, $FC, $FC, $FC, $FC, $FD, $FD, $FD, $FD, $FD
    db $FD, $FE, $FE, $FE, $FE, $FE, $FF, $FF, $FF, $FF, $FF, $00, $00, $00, $00, $00

StringEndPos:
    ; end-of-string sentinel for scroll text
    dw 200

VRAMWriteOffsetA:
    dw $9900

VRAMWriteEnd:
    ; end sentinel for VRAMWriteGated_Loop
    dw $400

Stride:
    ; advance per write step
    dw 1

VRAMWriteOffsetB:
    dw $9800

StringStartPos:
    ; rewind target for scroll text
    dw 0