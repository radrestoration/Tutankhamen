; The Tombs of Tutankhamen, unexpanded VIC-20: the first file, a BASIC line that loads the game.
;
; The game fills the VIC's RAM to $1FF2, screen included, so it can't be LOADed and RUN from BASIC: READY. and the RUN
; typed after it land on the screen, in the middle of the game.  This loads it from a program instead (no messages, no
; cursor), from the device this came from (disk or tape: the next file), and starts it.

LOADADR = $0200                 ; BASIC's input line: free once RUN is under way

.segment "LOADADDR"
        .word $1001
.segment "BASIC"
        .word @next, 10
        .byte $9E, "4109", 0    ; SYS 4109
@next:  .word 0
.segment "CODE"
        ldx #(stage2_end - stage2 - 1)
:       lda stage2,x            ; the load overwrites this: it runs from $0200
        sta LOADADR,x
        dex
        bpl :-
        jmp LOADADR

stage2:
.org LOADADR
        lda #(name_end - name)
        ldx #<name
        ldy #>name
        jsr $FFBD               ; SETNAM
        lda #1
        ldx $BA                 ; the device this file came from
        ldy #1                  ; at the file's own address
        jsr $FFBA               ; SETLFS
        lda #0
        jsr $FFD5               ; LOAD
        bcs @fail
        jmp $1E00               ; the game's start
@fail:  rts                     ; back to BASIC
name:   .byte "TUT.CODE"
name_end:
.reloc
stage2_end:
