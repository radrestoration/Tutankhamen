; snd.s - the BBC's SOUND and ENVELOPE on the SID, enough for this game (and a start on a reusable one).
;
; BBC channels 1 and 2 (square tones) are SID voices 1 and 2 (pulse, 50%); channel 0 (noise) is voice 3 (noise).  Each channel has a queue of 16 notes
; (the BBC's holds 4 and SOUND waits when it is full; the closing tune queues 10).  A note is amplitude (-15..0 fixed, or envelope 1-2), pitch (BBC
; units: 53 middle C, 4 a semitone) and duration (twentieths of a second).  snd_cs runs once a centisecond (twice per 50 Hz tick) and steps the
; envelopes as the MOS does: pitch sections, then attack / decay / sustain / release in amplitude units 0-126 (SN76489 volume = amplitude / 8).
; The SID has no per-voice volume, so the amplitude is the voice's sustain level: lowering it lets the envelope fall to it, raising it re-gates the voice.
;
;   snd_init         once
;   snd_sound        snd_ch (BBC channel byte: &10 = flush, low 2 bits the channel), snd_amp, snd_pitch, snd_dur
;   snd_flush_all    *FX 15: every queue emptied, every voice silent
;   snd_cs           from the interrupt, once per centisecond
;   snd_mute         nonzero = sound off (*FX 210,1)

.segment "ZEROPAGE"
snd_ch:     .res 1
snd_amp:    .res 1
snd_pitch:  .res 1
snd_dur:    .res 1
snd_t:      .res 1
snd_d:      .res 1
snd_e:      .res 1              ; envelope table offset during env_step

.segment "BSS"
snd_mute:   .res 1
qa:         .res 48
qp:         .res 48
qd:         .res 48
qhead:      .res 3
qcount:     .res 3
s_active:   .res 3
s_rel:      .res 3              ; past its duration (envelope release)
s_env:      .res 3              ; 0 fixed amplitude, else envelope offset + 1
s_amp:      .res 3
s_pitch:    .res 3
s_durlo:    .res 3
s_durhi:    .res 3
s_step:     .res 3
s_phase:    .res 3
s_psec:     .res 3
s_pcnt:     .res 3
s_vol:      .res 3              ; the level last given to the SID (0-15)
.ifdef VIC20
s_fv:       .res 3              ; the VIC voice's frequency value (0-126)
.endif

.segment "RODATA"
qbase:      .byte 0, 16, 32
.ifdef VIC20
voff:       .byte 2, 0, 1       ; register ($900B +) of BBC channel 0, 1, 2: noise, alto, soprano
noise_n:    .byte 122, 107, 87  ; BBC noise "high", "medium", "low"
.else
voff:       .byte 14, 0, 7      ; SID register offset of BBC channel 0, 1, 2
wave:       .byte $80, $40, $40 ; noise, pulse, pulse
noise_hi:   .byte $50, $28, $14 ; BBC noise "high", "medium", "low"
.endif
; the two envelopes, as the listing's ENVELOPE lines (3700, 3710): T, PI1-3, PN1-3, AA, AD, AS, AR, ALA, ALD, has-pitch
E_T = 0
E_PI = 1
E_PN = 4
E_AA = 7
E_AD = 8
E_AS = 9
E_AR = 10
E_ALA = 11
E_ALD = 12
E_HASP = 13
envtab:
        .byte 1,   0,0,0, 0,0,0,  90, <-1, <-2, <-3,  97, 97, 0, 0, 0       ; ENVELOPE 1,1,0,0,0,0,0,0,90,-1,-2,-3,97,97
        .byte 133, 8,4,8, 3,1,1, 126,   0,   0,<-10, 126,  0, 1, 0, 0       ; ENVELOPE 2,133,8,4,8,3,1,1,126,0,0,-10,126,0

.segment "CODE"
snd_init:
.ifdef VIC20
        lda #0
        sta $900A
        sta $900B
        sta $900C
        sta $900D
        sta $900E
.else
        ldx #$18
        lda #0
:       sta $D400,x
        dex
        bpl :-
        lda #$08
        sta $D403
        sta $D40A
        lda #$0F
        sta $D418
.endif
        ldx #2
:       lda #0
        sta qcount,x
        sta qhead,x
        sta s_active,x
        sta s_vol,x
        dex
        bpl :-
        sta snd_mute
        rts

snd_sound:
        lda snd_ch
        and #3
        tax
        sei
        lda snd_ch
        and #$10
        beq @q
        jsr flush_ch
@q:     lda qcount,x
        cmp #16
        bcs @out
        clc
        adc qhead,x
        and #15
        ora qbase,x
        tay
        lda snd_amp
        sta qa,y
        lda snd_pitch
        sta qp,y
        lda snd_dur
        sta qd,y
        inc qcount,x
@out:   cli
        rts

snd_flush_all:
        sei
        ldx #2
:       jsr flush_ch
        dex
        bpl :-
        cli
        rts

flush_ch:                       ; X = channel
        lda #0
        sta qcount,x
        sta s_active,x
        jmp voice_off

voice_off:
        ldy voff,x
.ifdef VIC20
        lda #0
        sta $900B,y
.else
        lda wave,x
        sta $D404,y
        lda #0
.endif
        sta s_vol,x
        rts

snd_cs:
.ifdef VIC20
        lda #0                  ; the VIC has one volume: the loudest channel's
        ldx snd_mute
        bne @v
        ldx #2
:       cmp s_vol,x
        bcs @lt
        lda s_vol,x
@lt:    dex
        bpl :-
@v:     sta $900E
.else
        lda snd_mute
        beq :+
        lda #0
        .byte $2C
:       lda #$0F
        sta $D418
.endif
        ldx #2
@ch:    jsr chan
        dex
        bpl @ch
        rts

chan:
        lda s_active,x
        beq @next
        lda s_rel,x
        beq @run
        lda qcount,x            ; in its release: a waiting note takes over
        beq @run
        bne @start
@next:  lda qcount,x
        bne @start
        rts
@start: jmp start_note
@run:   lda s_rel,x
        bne @env
        lda s_durlo,x           ; the note's duration
        bne :+
        dec s_durhi,x
:       dec s_durlo,x
        lda s_durlo,x
        ora s_durhi,x
        bne @env
        lda s_env,x
        bne @rel
        lda #0                  ; a fixed-amplitude note just stops
        sta s_active,x
        jmp voice_off
@rel:   lda #1
        sta s_rel,x
        lda #3
        sta s_phase,x
@env:   lda s_env,x
        beq @done
        dec s_step,x
        bne @done
        jmp env_step
@done:  rts

start_note:
        lda qhead,x
        ora qbase,x
        tay
        lda qhead,x
        clc
        adc #1
        and #15
        sta qhead,x
        dec qcount,x
        lda qp,y
        sta s_pitch,x
        lda qd,y                ; duration * 5 centiseconds
        sta s_durlo,x
        lda #0
        sta s_durhi,x
        sta s_rel,x
        sta s_phase,x
        sta s_psec,x
        sta s_pcnt,x
        sta s_amp,x
        asl s_durlo,x
        rol s_durhi,x
        asl s_durlo,x
        rol s_durhi,x
        lda s_durlo,x
        clc
        adc qd,y
        sta s_durlo,x
        bcc :+
        inc s_durhi,x
:       lda #1
        sta s_active,x
        sta s_step,x
        lda #0
        sta s_vol,x             ; so the first level gates the voice
        lda qa,y
        beq @fixed
        bmi @fixed
        sec                     ; envelope n: table offset (n-1)*16, kept + 1
        sbc #1
        asl a
        asl a
        asl a
        asl a
        clc
        adc #1
        sta s_env,x
        jmp set_freq            ; the first envelope step comes on the next centisecond
@fixed: eor #$FF                ; -amp
        clc
        adc #1
        and #$0F
        pha
        lda #0
        sta s_env,x
        jsr set_freq
        pla
        jmp set_vol

; one envelope step for channel X
env_step:
        lda s_env,x
        sec
        sbc #1
        tay                     ; Y = envelope table offset
        lda envtab+E_T,y
        and #$7F
        sta s_step,x
        ; pitch
        lda envtab+E_HASP,y
        beq @amp
        lda s_psec,x
        cmp #3
        bcs @amp
        sty snd_e
        clc
        adc snd_e
        tay
        lda s_pitch,x
        clc
        adc envtab+E_PI,y
        sta s_pitch,x
        inc s_pcnt,x
        lda s_pcnt,x
        cmp envtab+E_PN,y
        bcc @pdone
        lda #0
        sta s_pcnt,x
        inc s_psec,x
        ldy snd_e
        lda s_psec,x
        cmp #3
        bcc @pdone
        lda envtab+E_T,y
        bmi @pdone
        lda #0
        sta s_psec,x
@pdone: ldy snd_e
        jsr set_freq
        ldy snd_e
@amp:   lda s_phase,x
        beq @att
        cmp #1
        beq @dec
        cmp #2
        beq @sus
        lda envtab+E_AR,y       ; release
        jsr amp_add
        bne @out
        lda #0                  ; reached 0: the note is over
        sta s_active,x
        jmp voice_off
@att:   lda envtab+E_AA,y
        jsr amp_add
        cmp envtab+E_ALA,y
        bcc @out
        lda envtab+E_ALA,y
        sta s_amp,x
        lda #1
        sta s_phase,x
        bne @out
@dec:   lda envtab+E_AD,y
        beq @out
        bmi @dneg
        jsr amp_add
        cmp envtab+E_ALD,y
        bcc @out
        bcs @dend
@dneg:  jsr amp_add
        cmp envtab+E_ALD,y
        beq @dend
        bcs @out
@dend:  lda envtab+E_ALD,y
        sta s_amp,x
        lda #2
        sta s_phase,x
        bne @out
@sus:   lda envtab+E_AS,y
        jsr amp_add
@out:   lda s_amp,x
        lsr a
        lsr a
        lsr a
        jmp set_vol

; s_amp,x += A (signed), kept in 0..126; returns the new amplitude in A (Z set when 0)
amp_add:
        sta snd_d
        lda s_amp,x
        clc
        adc snd_d
        bit snd_d
        bmi @neg
        bcs @top
        cmp #127
        bcc @ok
@top:   lda #126
        bne @ok
@neg:   bcs @ok
        lda #0
@ok:    sta s_amp,x
        rts

.ifdef VIC20
; the VIC voice's value for channel X's pitch (channel 0: the noise rate)
set_freq:
        cpx #0
        bne @tone
        lda s_pitch,x
        and #3
        cmp #3
        beq @link
        tay
        lda noise_n,y
        bne @put
@link:  lda s_fv+1              ; "linked to channel 1": its value
        jmp @put
@tone:  ldy s_pitch,x
        cpx #1
        bne @sop
        bit is_ntsc
        bmi :+
        lda alto_pal,y
        jmp @put
:       lda alto_ntsc,y
        jmp @put
@sop:   bit is_ntsc
        bmi :+
        lda sop_pal,y
        jmp @put
:       lda sop_ntsc,y
@put:   sta s_fv,x
        lda s_vol,x
        beq :+
        jmp voice_on
:       rts

; channel X's level := A (0-15): the voice on or off (snd_cs sets the volume)
set_vol:
        sta s_vol,x
        cmp #0
        bne voice_on
        jmp voice_off
voice_on:
        ldy voff,x
        lda s_fv,x
        ora #$80
        sta $900B,y
        rts
.else
; the SID frequency for channel X's pitch (channel 0: the noise rate)
set_freq:
        ldy voff,x
        cpx #0
        bne @tone
        lda s_pitch,x
        and #3
        cmp #3
        beq @link
        sty snd_t
        tay
        lda noise_hi,y
        ldy snd_t
        sta $D401,y
        lda #0
        sta $D400,y
        rts
@link:  lda $D400               ; "linked to channel 1": its frequency
        sta $D400,y
        lda $D401
        sta $D401,y
        rts
@tone:  sty snd_t
        lda s_pitch,x
        tay
        bit is_ntsc
        bmi @ntsc
        lda pitch_pal_lo,y
        sta snd_d
        lda pitch_pal_hi,y
        bne @put
@ntsc:  lda pitch_ntsc_lo,y
        sta snd_d
        lda pitch_ntsc_hi,y
@put:   ldy snd_t
        sta $D401,y
        lda snd_d
        sta $D400,y
        rts

; channel X's level := A (0-15)
set_vol:
        cmp s_vol,x
        beq @out
        ldy voff,x
        cmp #0
        bne :+
        sta s_vol,x
        lda wave,x
        sta $D404,y             ; gate off
@out:   rts
:       pha
        asl a
        asl a
        asl a
        asl a
        sta $D406,y             ; sustain = level, release fast
        pla
        cmp s_vol,x
        sta s_vol,x
        bcc @out                ; lower: the envelope falls to it
        lda wave,x              ; higher: gate again (attack 0)
        sta $D404,y
        ora #1
        sta $D404,y
        rts
.endif
