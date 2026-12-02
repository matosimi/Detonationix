/***************************************/
/*  Use MADS http://mads.atari8.info/  */
/*  Mode: DLI (char mode)              */
/***************************************/
	.ifndef integrated
	integrated = 0
w1	equ $a4
ntsc	equ $a8
ntsctimer	equ $a9
vram	equ $1000
	eif
	
	icl "dtnx_pg.h"
	ift integrated == 1
begin
	eif

	org $f0

fcnt	.ds 2
fadr	.ds 2
fhlp	.ds 2
cloc	.ds 1
regA	.ds 1
regX	.ds 1
regY	.ds 1

WIDTH	= 40
HEIGHT	= 30
CHANGES = 1
FADECHR	= 0
USESPRITES = 1
	ift integrated == 0
; ---	BASIC switch OFF
	org $2000\ mva #$ff portb\ rts\ ini $2000
	icl "..\..\matosimi_macros.asx"
; ---	MAIN PROGRAM
	org $2000
	els
	org begin ;$2000
	eif
.print	"free before DL: ",ant-*
	.align $100
ant	dta $70
	dta $70,$F0,$44,a(scr),$04,$84,$04,$04,$84,$84,$84
	dta $30+$80,$70,$20
	dta $42+$80,a(texts2026) ;mode
	dta $30
	dta 2	;mode selection options
	dta $70+$80
	dta 2+$80	;stage set text
	dta $30
stageptr	dta $42,a(texts2026+40*3)	;stage selection options
	dta $70
	dta $42+$80,a(texts2026+40*4)	;last/high score
	dta $30
	dta 2,2,$82	;bigscore+stage
	dta $80+$30
	dta $41,a(ant)

	;ift integrated==1
credits_active	dta 0
credits_splash_shown	dta 0
credits_ant
:9	dta $70
	dta $44,a(vram+5*40)
	dta $20
	dta $44,a(vram)
	dta $50,4
	dta $70
	dta $50,$44,a(vram+8*40+2)	;music by
	dta $10,$44,a(vram+2*40)	;stereo
	dta $70
	dta $50,4	
	dta $70,4
	dta $20
	dta $44,a(vram+5*40)
gitver	dta $70
	dta $41,a(credits_ant)
	;eif

scr	ins "dtnx_pg.scr"
texts2026	ins "..\texts2026.dat"
	.ALIGN $0400
fnt	ins "dtnx_pg.fnt"
	ift integrated==0
gamefont		ins "..\..\deto.fnt"
	eif
textfnt	ins "..\texts2026.fnt"
.print	"free before pmg: ",pmg-*
	ift USESPRITES
	.ALIGN $0800
pmg	.ds $0300
	ift FADECHR = 0
	SPRITES
	els
	.ds $500
	eif
	eif
	
main
; ---	init PMG

	ift USESPRITES
	mva >pmg pmbase		;missiles and players data address
	mva #$03 pmcntl		;enable players and missiles
	eif

	lda:cmp:req $14		;wait 1 frame

	sei			;stop IRQ interrupts
	mva #$00 nmien		;stop NMI interrupts
	sta dmactl
	mva #$fe portb		;switch off ROM to get 16k more ram

	lda joy_control.training_mode
	bne skip_score_update
	scoreboard.update
skip_score_update
	scoreboard.render

	mwa #NMI $fffa		;new NMI handler

	ift integrated==1
	mva #10 player.next_song
	lda #0
@	cmp vcount
	bne @-
	mva #0 player.song_finished
	eif
	
	lda credits_splash_shown
	bne splash_already_shown
	mva #1 credits_splash_shown
	credits_prepare
	lda #0
@	cmp vcount
	bne @-
	mva #$c0 nmien
	credits_wait
	jmp splash_done
splash_already_shown
	lda #0
@	cmp vcount
	bne @-
	mva #$c0 nmien		;switch on NMI+DLI again
	
splash_done
	
	ift CHANGES		;if label CHANGES defined

_lp	
	lda trig0		; FIRE #0
	beq stop

	lda trig1		; FIRE #1
	beq stop

	lda consol		; START
	and #1
	beq stop

	joy_control
	poll_training_buttons
	
	;lda skctl
	;and #$04
	;bne _lp			;wait to press any key; here you can put any own routine

	els

null	jmp DLI.dli1		;CPU is busy here, so no more routines allowed

	eif

	jmp _lp
stop
	mva #$00 pmcntl		;PMG disabled
	tax
	sta:rne hposp0,x+

	;mva #$ff portb		;ROM switch on
	;mva #$40 nmien		;only NMI interrupts, DLI disabled
	;cli			;IRQ enabled

	rts			;return to ... DOS




; ---	DLI PROGRAM

.local	DLI

	?old_dli = *

	ift !CHANGES

dli1	lda trig0		; FIRE #0
	beq stop
	
	lda trig1		; FIRE #1
	beq stop

	lda consol		; START
	and #1
	beq stop

	lda skctl
	and #$04
	beq stop

	lda vcount
	cmp #$02
	bne dli1

	:3 sta wsync

	DLINEW dli6

	eif

dli_start

dli6
	sta regA
	stx regX

	lda #$11
	sta wsync		;line=24
	sta gtictl
	sta wsync		;line=25
	sta wsync		;line=26
	sta wsync		;line=27
c8	lda #$A8
	sta wsync		;line=28
	sta color0
c9	lda #$96
	sta wsync		;line=29
	sta color0
c10	lda #$A8
c11	ldx #$A4
	sta wsync		;line=30
	sta color0
	stx color3
	sta wsync		;line=31
c12	lda #$BA
	sta wsync		;line=32
	sta color0
c13	lda #$A8
	sta wsync		;line=33
	sta color0
c14	lda #$BA
c15	ldx #$B6
	sta wsync		;line=34
	sta color0
	stx color3
	DLINEW dli7 1 1 0

dli7
	sta regA
	stx regX

c16	lda #$C8
c17	ldx #$C4
	sta wsync		;line=48
	sta color0
	stx color3
c18	lda #$BA
	sta wsync		;line=49
	sta color0
c19	lda #$C8
	sta wsync		;line=50
	sta color0
	sta wsync		;line=51
c20	lda #$D6
c21	ldx #$D2
	sta wsync		;line=52
	sta color0
	stx color3
c22	lda #$C8
	sta wsync		;line=53
	sta color0
c23	lda #$D6
	sta wsync		;line=54
	sta color0
	sta wsync		;line=55
c24	lda #$08
c25	ldx #$04
	sta wsync		;line=56
	sta color0
	stx color3
	DLINEW DLI.dli2 1 1 0

dli2
	sta regA
	stx regX
	sty regY
	lda >fnt+$400*$01
	sta wsync		;line=72
	sta chbase
	sta wsync		;line=73
	sta wsync		;line=74
	sta wsync		;line=75
x5	lda #$84
x6	ldx #$8C
c26	ldy #$E8
	sta wsync		;line=76
	sta hposp1
	stx hposp2
	sty colpm1
	sty colpm2
	DLINEW dli8 1 1 1

dli8
	sta regA
	stx regX
	sty regY

	sta wsync		;line=80
	sta wsync		;line=81
	sta wsync		;line=82
	sta wsync		;line=83
	sta wsync		;line=84
x7	lda #$6C
x8	ldx #$74
c27	ldy #$0C
	sta wsync		;line=85
	sta hposp1
	stx hposp2
	sty colpm1
	sty colpm2
	DLINEW dli3 1 1 1

dli3
	sta regA
	lda >fnt+$400*$00
	sta wsync		;line=88
	sta chbase
	mva joy_control.selector+1 hposp0
	;add #20
	;sta hposp1
	sta wsync
	mva #3 sizep0
	sta hposm0
	sta sizep1
	sta sizep2
	mva #$00 colpm2
	sta colpm1
	mva #$d4 hposp2
	mva #$0c hposp1
	DLINEW dli9 1 0 0

dli9 ;text part
	sta regA
	sta wsync		
	lda >textfnt	
	sta chbase
c50	mva #$6c colpm3
	mva #$2c hposp3
	mva #$d2 hposm3
	mva #$01 $d01b ;prior
	
	.rept 6,#
	sta wsync
c3:1	mva #$60+:1*2 colbak
	.endr	
	sta wsync
	mva #$00 colbak

	mva #$0e color1
c36	mva #$e2 color2
	
	DLINEW dli10 1 0 0

;easy normal hard	
dli10	sta regA
	sta wsync	
	;mva #$0e color1
	mva #$00 color2
	sta wsync
c37	mva #$34 colpm0
	;sta colpm1
:4	sta wsync
	mva cl0:#$36 colpm0
	;sta colpm1
:7	sta wsync
c38	mva #$34 colpm0
	;sta colpm1
	DLINEW dli11 1 0 0 

dli11	sta regA
	sta wsync	
	;mva #$0f color1
c39	mva #$e2 color2
	mva joy_control.selector+2 hposp0
	mva trainsize:#$03 sizep0
	DLINEW dli_stage_set 1 0 0 

dli_stage_set
	sta regA
	sta wsync	
	;mva #$0c color1
	mva #$00 color2
	sta wsync
c40	mva #$34 colpm0
	;sta colpm1
:4	sta wsync
	mva cl1:#$36 colpm0
	;sta colpm1
:7	sta wsync
c41	mva #$34 colpm0
	;sta colpm1
	;mva #$0e color1
c42	mva #$e2 color2
	DLINEW dli12 1 0 0 

dli12	sta regA
	sta wsync	
	mva #$08 color1
	mva #$00 color2
	ift integrated==1
	;player.play_frame
	eif
	DLINEW dli13 1 0 0  

	
dli13	sta regA
	sta wsync
	;mva #$08 color1
	;mva #$00 color2
	DLINEW dli14 1 0 0 

dli14	
	sta regA
	stx regX
	sty regY
	.rept 6,#,#+3
	sta wsync
c4:2	mva #$60+10-:1*2 colbak
	.endr
	sta wsync
	mva #0 colbak
	ift integrated==1
	;player.play_frame
	eif
	lda regA
	ldx regX
	ldy regY
	rti

.endl

; ---

SCHR	= 127

; ---

.proc	NMI

	bit nmist
	bpl VBL

	jmp DLI.dli_start
dliv	equ *-2

VBL
	phr
	sta nmist		;reset NMI flag

	;ift integrated==1
	lda credits_active
	beq use_title_dl
	mwa #credits_ant dlptr
	jmp dl_set
use_title_dl
	;eif
	mwa #ant dlptr		;ANTIC address program
	;ift integrated==1
dl_set
	;eif

	;mva #@dmactl(standard|dma|lineX1|players|missiles) dmactl	;set new screen width
	
	mva #scr40 dmactl 
	inc cloc		;little timer
	
	lda ntsc
	bne playpal
	inc ntsctimer
	lda ntsctimer
	a_ge #6 deadtick
playpal	inc 20		;world timer
	;mva #$0f colbak
	ift integrated==1
	player.sfx_step		;effect values for this frame (both updates use them)
	player.play_frame
	eif
	;mva #$00 colbak
	jmp cont
deadtick	mva #255 ntsctimer
cont
; Initial values

	lda credits_active
	jeq title_vbi
	
	;credits vbi
	lda >gamefont
	sta chbase
	lda crcol:#$e4 
	getcolor
	sta color0
	lda #$38
	sta color2
	lda #$e4
	getcolor
	sta color1
	mva #0 gtictl	;prior
	sta colbak
	mva #34 dmactl
	lda #0
:8	sta hposp0+#
	
	;fade in
	lda crcol
	cmp #$ec
	beq @+
	inc crcol
@	jmp quit
	
title_vbi	lda >fnt+$400*$00
	sta chbase
c0	lda #$00
	sta colbak
	lda #$02
	sta chrctl
	lda #$04
	sta gtictl
c1	lda #$96
	sta color0
c2	lda #$E4
	sta color1
c3	lda #$E6
	sta color2
c4	lda #$92
	sta color3
s0	lda #$00
	sta sizep0
x0	lda #$7C
	sta hposp0
	sta hposm0
c5	lda #$E2
	sta colpm0
s1	lda #$00
	sta sizep1
	sta sizep2
	sta sizep3
x1	lda #$6C
	sta hposp1
x2	lda #$74
	sta hposp2
x3	lda #$6C
	sta hposp3
c6	lda #$0C
	sta colpm1
	sta colpm2
c7	lda #$EE
	sta colpm3
x4	lda #$00
	sta hposm1
	sta hposm2
	sta hposm3
	sta sizem

	mwa #DLI.dli_start dliv	;set the first address of DLI interrupt
;this area is for yours routines
	lda 20
	and #$06
	eor #$36
	add #2
	getcolor
	ldx joy_control.line
	cpx #2
	beq @+
	;line1 
	sta DLI.cl0
	jmp quit
	
@	;line2
	sta DLI.cl1
	jmp quit

quit

	
	
	lda ntsc
	bne @+
	
	lda ntsctimer
	a_ge #6 skipplay2
@	;mva #$0f colbak
	ift integrated==1
:200	nop	
	player.play_frame
	eif
	;mva #$00 colbak
	
skipplay2	
	plr
	rti

.endp

; ---	
.proc	joy_control
	lda porta
	and #$0f
	cmp #$0f
	beq x0
	lsr @
	bcs @+
	mva #1 line
	jmp set_active
@	lsr @
	bcs @+
	mva #2 line
	jmp set_active

@	lsr @
	bcc left
	lsr @
	jcc right
x0	mva #0 trchanges	;disables high speed training level change
	mva #10 trdel
	rts
	
set_active 
	lda #$36
	getcolor
	sta DLI.cl0
	sta DLI.cl1

	lda line
	cmp #1
	beq @+
	lda training_mode
	bne active_done
	
	mva item+2 item
	mva selector+2 selector
active_done
	rts
@	
	mva item+1 item
	mva selector+1 selector
	rts
	
left	lda training_mode
	beq left_menu
	lda line
	cmp #2
	beq training_decrement
left_menu
	lda item
	cmp #2 ;last item
	beq pmleft
	cmp #1
	beq pmleft
	rts

pmleft	ldy #5
@	lda selector
	sub moves,y
	sta selector
	ldx line
	sta selector,x
	pause 0
	dey
	bpl @-
	dec item
	mva item item,x
	scoreboard.calc_offsets
	scoreboard.render
	jsr delay
	rts

training_decrement
	lda training_stage+2
	bne training_dec_ones
	lda training_stage+1
	bne training_dec_tens
	lda training_stage
	jeq training_stage_unchanged
	dec training_stage
	mva #9 training_stage+1
	mva #9 training_stage+2
	jmp training_stage_changed
training_dec_tens
	dec training_stage+1
	mva #9 training_stage+2
	jmp training_stage_changed
training_dec_ones
	dec training_stage+2
	jmp training_stage_changed
	
right	lda training_mode
	beq right_menu
	lda line
	cmp #2
	beq training_increment
right_menu
	lda item
	beq pmright ;first item
	cmp #1
	beq pmright
	rts
	
pmright	ldy #5
@	lda moves,y
	add:sta selector
	ldx line
	mva selector selector,x
	pause 0
	dey
	bpl @-
	inc item
	mva item item,x
	scoreboard.calc_offsets
	scoreboard.render
	jsr delay
	rts

training_increment
	lda training_stage
	cmp #2
	bne training_inc_digits
	lda training_stage+1
	cmp #9
	bne training_inc_digits
	lda training_stage+2
	cmp #9
	beq training_stage_unchanged
training_inc_digits
	inc training_stage+2
	lda training_stage+2
	cmp #10
	bne training_stage_changed
	mva #0 training_stage+2
	inc training_stage+1
	lda training_stage+1
	cmp #10
	bne training_stage_changed
	mva #0 training_stage+1
	inc training_stage
	jmp training_stage_changed

training_stage_changed
	training_render_stage
	jsr delay2
	inc trchanges
	lda trchanges
	a_lt #10 @+
	mva #10 trchanges
	mva #1 trdel	;high speed
@	rts
training_stage_unchanged
	jsr delay
	rts
	
delay	pause 5 
	rts
	
delay2	lda 20
	clc
	adc trdel:#10
@	cmp 20
	bne @-
	rts
trchanges	dta 0	
selector	dta $3a,$3a,$3a
item	dta 0,0,0
line	dta 1
step	dta 0
moves	dta 1,4,8,16,20,3
mlef	dta 0
mrig	dta 0,14,13,13,0
rpt	dta 0
training_mode	dta 0
training_stage	dta 0,0,0
training_saved_selector	dta 0

select_prev	dta 0
option_prev	dta 0
.endp

.proc	poll_training_buttons
	lda consol
	and #4
	bne option_released
	lda joy_control.option_prev
	bne select_check
	mva #1 joy_control.option_prev
	ift integrated==1
	lda joy_control.training_mode
	bne option_leave_training
	credits_page
	jmp select_check
option_leave_training
	eif
	leave_training
	jmp select_check
option_released
	mva #0 joy_control.option_prev

select_check
	lda consol
	and #2
	bne select_released
	lda joy_control.select_prev
	bne buttons_done
	mva #1 joy_control.select_prev
	enter_training
	jmp buttons_done
select_released
	mva #0 joy_control.select_prev
buttons_done
	rts
.endp

	;ift integrated==1
.proc	credits_page
	credits_prepare
	credits_wait
	rts
.endp

.proc	credits_prepare
	lda #0
	ldx #0
@	sta vram,x
	;sta vram+$100,x
	;sta vram+$200,x
	;sta vram+$300,x
	inx
	bne @-

	ldx #200
@	mva credits_text,x vram,x
	mva credits_text+200,x vram+200,x
	dex
	bne @-

	mva #$e4 NMI.crcol	;reset fade in
	mva #1 credits_active
	rts
.endp

.proc	credits_wait
reset	ldx 20
	dex
	stx endwait
	
credits_wait_option_release
	lda consol
	and #4
	beq credits_wait_option_release
credits_wait
	lda trig0
	beq credits_close
	lda trig1
	beq credits_close
	lda consol
	and #4
	beq credits_close
	lda consol
	and #5
	cmp #5
	bne credits_close
	ift integrated == 1
	getkeypressed
	cmp #"v"
	beq show_git
	cmp #$ff
	bne credits_close
	eif
	lda 20
	cmp endwait:#$ff
	beq credits_close
	jmp credits_wait
	
show_git	mva #$04 gitver
	jmp reset

credits_close
credits_wait_release
	lda trig0
	beq credits_wait_release
	lda trig1
	beq credits_wait_release
	lda consol
	and #5
	cmp #5
	bne credits_wait_release
	mva #0 credits_active
	rts
.endp

credits_text
	ins "..\credits.dat",0,240
	dta 0
	icl "..\..\version.asm"
	ins "..\credits.dat",240,80
	dta 0,0
	;eif

.proc	enter_training
	lda joy_control.training_mode
	bne enter_training_done
	ldx #2
;training_set_3digits
@	lda joy_control.training_stage,x
	ora #$20
	sta texts2026+40*8+22,x
	dex
	bpl @-
;training_set_lms
	mwa #texts2026+40*8 stageptr+1 ;training line

	mva joy_control.selector+2 joy_control.training_saved_selector
	mva #1 joy_control.training_mode
	mva #1 DLI.trainsize
	mva #$87 joy_control.selector+2 ;corrected value
	training_render_stage
	mva #0 joy_control.trchanges ;no stage change yet
enter_training_done
	rts
.endp

.proc	leave_training
	lda joy_control.training_mode
	beq leave_training_done
	mva #0 joy_control.training_mode
	ldx #2
;training_restore_lms
	mwa #texts2026+40*3 stageptr+1 ;stage options line
	mva #$03 DLI.trainsize
	mva joy_control.training_saved_selector joy_control.selector+2
leave_training_done
	rts
.endp

.proc	training_render_stage
	ldx #2
@	lda joy_control.training_stage,x
	ora #$20
	sta texts2026+40*8+22,x
	dex
	bpl @-
	rts
.endp

;X param: 0=left title(last), 1=right title(high)
.proc	write_stage
	cpx #0
	beq @+
	ldx #33-7	;shift to the right number
@	
	ldy #2
@	lda stageno,y
	add #$40
	sta texts2026+40*8+7,x
	dey
	bpl @-
	rts
stageno 	dta 2,2,2
.endp

; ---

.local	scoreboard

;takes score_new&mxstage_new and store to appropriate *_last
;performs comparison against high and update if last >= high
.proc	update
	calc_offsets
	;update last score:
	ldx #0
	ldy score_offset
@	mva score_new,x score_last,y
	iny
	inx
	cpx #6
	bne @-
	;update last stage:
	ldx #0
	ldy mxstage_offset
@	mva mxstage_new,x mxstage_last,y
	iny
	inx
	cpx #3
	bne @-
	
	;compare the scores
	ldx #0
	ldy score_offset
@	lda score_high,y
	a_lt score_last,y do_update
	bne noupdate
	;equals -> next
	iny
	inx
	cpx #6
	bne @-
	;if score is the same, we dont update mxstage number
noupdate	rts

do_update
	;store last to high:
	ldx #0
	ldy score_offset
@	mva score_last,y score_high,y
	iny
	inx
	cpx #6
	bne @-
	ldx #0
	ldy mxstage_offset
@	mva mxstage_last,y mxstage_high,y
	iny
	inx
	cpx #3
	bne @-
	rts
.endp

.proc	calc_offsets
	;records are grouped by set, with three difficulties per set
	lda joy_control.item+2 ;set
	asl @
	add joy_control.item+2
	add joy_control.item+1 ;difficulty
	sta set_offset
	 asl @
	sta score_offset
	 asl @
	add score_offset
	sta score_offset
	lda set_offset
	asl @
	add set_offset
	sta mxstage_offset
	rts
.endp

set_offset 	dta 0
score_offset	dta 0
mxstage_offset	dta 0

;renders last score/stage and high score/stage on the title screen
.proc	render
	;last score
	mwa #texts2026+5*40+1 w1	;target score
	ldx score_offset
	mva #4 count
	ldy #0
@	lda score_last+1,x
	render_digit
	inx
	dec count
	bpl @-
	
	;high score
	ldx score_offset
	mva #4 count
	ldy #28
@	lda score_high+1,x
	render_digit
	inx
	dec count
	bpl @-
	
	;mxstage last
	ldx mxstage_offset
	ldy #0
@	lda mxstage_last,x
	ora #$20
	sta texts2026+7*40+7,y
	inx
	iny
	cpy #3
	bne @-
	
	;mxstage high
	ldx mxstage_offset
	ldy #0
@	lda mxstage_high,x
	ora #$20
	sta texts2026+7*40+35,y
	inx
	iny
	cpy #3
	bne @-
	
	rts
count	dta 0
.endp

.proc	render_digit
	asl @
	add #10
	sta (w1),y
	iny
	add #1
	sta (w1),y
	sty ytmp
	add #31
	sta char
	tya
	add #39
	tay
	lda char
	sta (w1),y
	iny
	add #1
	sta (w1),y
	ldy ytmp
	iny	;w1+y points to the next digit
	rts
char	dta 0
ytmp	dta 0
.endp

score_new
	dta 0,0,0,0,0,0
mxstage_new
	dta 0,0,0

;blast: easy,normal,hard
;chaos: easy,normal,hard
;order: easy,normal,hard
score_last
:9	dta 0,0,0,0,0,0
score_high	
:9	dta 0,0,0,0,0,0

mxstage_high
:9	dta #/3,0,0

mxstage_last
:9	dta #/3,0,0
.endl

	ift integrated == 0
.proc	getcolor
	rts
.endp
	run main
	eif

	opt l-

.MACRO	SPRITES
missiles

	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 02
	.he 00 02 02 00 02 00 02 00 00 00 00 00 00 00 00 00

.rept 11
	dta %00110000
.endr
.rept 100
	dta $ff
.endr
.rept 256-6*16-11-100-10
	dta %00110000
.endr

.rept 10
	dta 0
.endr

player0
;.rept 256
;	dta $ff
;.endr

	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
	.he 00 00 00 00 00 00 00 00 00 00 00 40 00 01 0A 20
	.he 80 18 20 08 30 00 18 28 10 38 00 18 20 18 08 30
	.he 08 10 30 08 30 08 00 00 00 40 10 04 01 00 00 00
	.he 00 00 00 00 00 00 00 00 00 00 00 00 00
	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 00 ff ff
	.he ff ff ff ff ff ff ff 00 00 00 00 00 00 00 00 00
	.he 00 00 00 00 00 00 00 00 00 00 ff ff ff ff ff ff
	.he ff ff ff 00 00 00 00 00 00 00 00 00 00 00 00 00
	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
	.he 00 00 00 
player1
	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
	.he 00 00 02 00 04 00 08 08 08 00 10 10 20 58 00 00
	.he 00 80 20 00 00 01 0E F0 00 00 00 00 00 00 00 00
	.he 00 00
.rept 256-16*6-2
	dta 255
.endr

player2
	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
	.he 00 80 40 00 00 00 20 00 00 00 00 00 20 70 20 50
	.he 20 00 00 00 30 C0 00 00 00 00 00 00 00 00 00 00
	.he 00 00
.rept 256-16*6-2
	dta 255
.endr
player3
	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
	.he 00 00 00 00 00 00 00 00 00 00 00 00 00 20 70 70
	.he 70 20 00 00 00 00 00 00 00 00 00 00 00 00 00 00
	
.rept 11
	dta 0
.endr
.rept 100
	dta $c0
.endr
.rept 256-6*16-11-100
	dta 0
.endr

.ENDM

.MACRO	DLINEW
	mva <:1 NMI.dliv
	ift [>?old_dli]<>[>:1]
	mva >:1 NMI.dliv+1
	eif

	ift :2
	lda regA
	eif

	ift :3
	ldx regX
	eif

	ift :4
	ldy regY
	eif

	rti

	.def ?old_dli = *
.ENDM


