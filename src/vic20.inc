; vic20.inc - where the VIC-20 port keeps things (before any code: gfx.s needs these).  Needs the +24K expansion (BLK1-3, $2000-$7FFF).
;
; The VIC shows 16 columns x 13 rows of 8x16 characters (the double-height mode): 128 x 208 hires pixels, the BBC's room (pixel columns 16-143,
; rows 8-199) and the status line, one VIC pixel a MODE 2 pixel.  Character n is at CHARS + n*16 and screen RAM holds 0-207 in order, so the
; display is a bitmap: VIC cell (cx, cy) is character cy*16 + cx.

SCENE   = $4E00                 ; logical colours, scene cell columns 4-35 only: 25 rows * 32 cells * 16 bytes = 12800, to $7FFF
CHARS   = $1000                 ; 208 characters * 16 bytes, to $1CFF
VSCREEN = $1E00                 ; screen RAM, 208 bytes
COLRAM  = $9600
FONT    = $8800                 ; the character ROM's upper/lower case set (the CPU reads it there too)

SCN_PX0 = 16                    ; the scene's pixel columns: the room's (the BBC's text columns 2-17)
SCN_PX1 = 144

; text: the room's columns 2-17 only; the status line (text row 25) is squeezed into them (status_col in vic20.s).  Carry set: not shown.
.macro TEXT_COLUMN
        cpx #24
        bne :+
        ldy gx0
        lda status_col,y
        sta gx0
:       lda gx0
        sec
        sbc #2
        cmp #16
.endmacro

; keyboard matrix: column (VIA 2 port B, the bit low) and row bit (port A) of the pause keys
KEY_Q_COL = $BF
KEY_Q_ROW = $01
KEY_S_COL = $DF
KEY_S_ROW = $02
KEY_R_COL = $FD
KEY_R_ROW = $04
KEY_C_COL = $EF
KEY_C_ROW = $04
