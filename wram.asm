SECTION "WRAM", WRAM0
    ; OAM shadow (copied to OAM each frame via DMA)
    ; 4 bytes per sprite: Y, Tile, X, Attrs
wOAMShadow:: ds 160     ; 40 sprites * 4 bytes = $a0 bytes ($c000–$c09f)

wHardwareType:: db      ; boot ROM A value (DMG=$01, SGB=$02, CGB=$11, etc.)
wCurrentMode:: db       ; current game mode index (set by SwitchGameMode)

    ds 1

wSerialRecvByte:: db    ; last byte received over link cable
wSerialState:: db       ; serial state machine (0=idle, 1=await $55, 2=recv data, 4=error)
wVBlankFlag:: db        ; set to 1 by VBlank handler, cleared by WaitForVBlank

; Interrupt handler chains (2 bytes each — pointer to handler function)
; Each chain has room for up to 8 handler slots, though only 1 is used
wVBlankHandlerChain:: ds 16
wLCDCHandlerChain:: ds 16
wTimerHandlerChain:: ds 16
wSerialHandlerChain:: ds 16
wJoypadHandlerChain:: ds 16

; Scroll text / animation state
wWindowYTableIndex:: db   ; index into window Y scroll table
wSpriteRowIndex:: db      ; current sprite row being rendered
wStringWritePos:: dw      ; current VRAM write position in tilemap
wTileColumnIndex:: db     ; column index within current tilemap row
wScrollTableIndex:: db    ; index into SCX/SCY scroll table
wFineScrollX:: db         ; fine scroll X counter (0–7, triggers tile write at 0)