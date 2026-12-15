; c64.inc - where the C64 port keeps things (before any code: gfx.s needs these)

SCENE   = $8000                 ; 25 * 40 * 16 = 16000 bytes, to $BE7F
BITMAP  = $6000
SCREEN  = $5C00
COLRAM  = $D800
FONT    = $C000                 ; the C64 character ROM's upper/lower case set, copied at start-up
SPRMAN  = $5800                 ; sprite data blocks (VIC bank 1: pointer $60, $61)
SPRSPI  = $5840

SCN_PX0 = 0                     ; the scene's pixel columns (all 160)
SCN_PX1 = 160
.macro TEXT_COLUMN                ; carry clear: every text column is shown
        clc
.endmacro


; keyboard matrix: column (CIA 1 port A, the bit low) and row bit (port B) of the pause keys
KEY_Q_COL = $7F
KEY_Q_ROW = $40
KEY_S_COL = $FD
KEY_S_ROW = $20
KEY_R_COL = $FB
KEY_R_ROW = $02
KEY_C_COL = $FB
KEY_C_ROW = $10
