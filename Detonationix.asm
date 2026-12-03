;DETONATIONIX created for Abbuc SWC 2020
;             fixed and enhanced in 2021
;use MADS to compile the code:
;mads.exe Detonationix.asm -o:Detonationix.xex
;this project is written using PSPad with tabsize=10 
;-----------------------------------------------------------

hposp0	equ $d000
hposm0	equ $d004
sizep0	equ $d008
sizem	equ $d00c
trig0	equ $d010
colpm0	equ $d012
colpf0	equ $d016
colbk	equ $d01a
prior	equ $d01b
vdelay	equ $d01c ;shift PM by 1 scanline, first missiles,then players(bits)
gractl	equ $d01d ;BIT1-ACTIV.PMG
consol	equ $d01f
audf1	equ $d200
audc1	equ $d201
kbcode	equ $d209
random	equ $d20a
skctl	equ $d20f
porta	equ $d300 ;stick 0,1
portb	equ $d301
dmactl	equ $d400
dlistl	equ $d402
hscrol	equ $d404
pmbase	equ $d407
chbase	equ $d409
wsync	equ $d40a
vcount	equ $d40b
nmien	equ $d40e
nmist	equ $d40f

	icl "matosimi_macros.asx"
keytable		equ $0500	;length $80 keyboard table
vramtop		equ $0f00	;contains 2 top lines of vram
vram		equ $1000
vram2		equ $1400

;flood fill buffers
w1lbuf		equ $1800
w1hbuf		equ $1900
xbuf		equ $1a00
ybuf		equ $1b00
bomb_buffer	equ $1c00	;L0200
blast_size_buffer	equ $1e00	;L0200
code		equ $2000
.local	msx
buffers	equ $ad00	;lzss buffers till $c000 L1300
.endl
tenstage		equ $c000	;10*22*10 => L898
mypmbase		equ $cc00

;variables
vbi_ptr	equ $a0
dli_ptr	equ $a2
w1	equ $a4 ;2bytes
w2	equ $a6 ;2bytes
ntsc	equ $a8 ;0=pal,1=ntsc
ntsctimer	equ $a9 ;6th frame counter
stereo	equ $aa ;0=stereo detected
xpos	equ $ab ;x position of tile
ypos	equ $ac ;y position of tile
;ctype	equ $ad ;current tile type
crotation	equ $ae ;current tile rotation
stick	equ $af ;porta cut to 1 player
ztmp	equ $b0 ;zero page temp
speed	equ $b1 ;controls speed 
speed_anc	equ $b2 ;speed anchor
gravtick	equ $b3 ;gravity speed (level)
keystat	equ $b4 ;keyboard status
keypres	equ $b5 ;pressed key
tag	equ $b6 ;used for floodfill
tagcount	equ $b7 ;number of tagged
tagcount2	equ $b8 ;number of tagged in single direction
fftmp	equ $b9 ;floodfill temp
gover	equ $ba ;1=game is over
gcounter	equ $bb ;gravity counter (vbi)
ccounter	equ $bc ;controls counter (vbi)
leveldone	equ $bd ;0 if level is done
gwin	equ $be ;1=player is the winner
fftmp_seg	equ $bf ;floodfill temp for segments
stageno	equ $c0 ;c0,c1,c2: 3bytes current stage
unzx7.token	equ $c3
unzx7.lenL	equ $c4
PHASE = 0
NCH = 18 + PHASE

	org $50
.local 	player
bptr		.ds 2		;LZSS history pointer (zero page)
chn_copy    .ds NCH
chn_pos     .ds NCH
skip_flag   .ds NCH
cur_pos     .ds 1
bit_data    .ds 1
upd_cnt     .ds 1
hbyte       .ds 1
bitcount    .ds 1
hch         .ds 1
sfx_pos		.ds 1
silent_init	.ds 1
.endl

.print "zp_end:",*

C_CHARBRICK	equ 't'*
C_CHAREMPTY	equ " "
C_CHARBOMB	equ 'u'
C_CHARDETONATION	equ $4b
C_CHARGROUNDED	equ $ff
C_CHARFULLLINE	equ $f6
C_CHARFULLLINEBMB	equ $77
C_CHARBOMBMARK	equ $78	;bomb marked to detonate
C_CHARMEGA	equ $5c
C_CHARFULLINEMEGA	equ $58
C_CHARMEGAMARK	equ $54
C_LINES		equ 23		;zero based (24 together)
C_TOP_LINE	equ 5		;top-left corner of playfield
C_BOTTOM_LINE	equ C_LINES*32+5	;bottom-left corner of playfield

;Gravity tuning: start interval, decrease per stage interval, and floor.
C_GRAVITY_STAGE_INTERVAL	equ 10
C_GRAVITY_EASY_START	equ 50
C_GRAVITY_EASY_STEP	equ 2
C_GRAVITY_EASY_FLOOR	equ 30
C_GRAVITY_NORMAL_START	equ 45
C_GRAVITY_NORMAL_STEP	equ 3
C_GRAVITY_NORMAL_FLOOR	equ 22
C_GRAVITY_HARD_START	equ 40
C_GRAVITY_HARD_STEP	equ 4
C_GRAVITY_HARD_FLOOR	equ 15

debug_max_blast_size	equ 0
debug_no_music	equ 0
debug_no_sfx	equ 0
debug_winner	equ 0	;1=show the winner animation when a game starts
debug_skip_title	equ 0
debug_vram_flicker	equ 0
debug_gravity	equ 0
debug_tiledemo	equ 0
debug_start_stage	equ 0	;0=off, 1-99 within selected stage set

	org code
/*@	lda consol
	cmp #6
	bne @-*/
.local	init
	 
	detect_video_system
	detect_stereo
	cli
	mva #$e4 $2c6
	lda ntsc
	bne pal
	;use ntsc colors
	ldx #8
@	mva icolors_ntsc,x $2c0,x
	dex
	bpl @- 
	jmp ntsc_cont
pal	ldx #8
@	mva icolors,x $2c0,x
	dex
	bpl @-
	
ntsc_cont	mwa #idl $230
	mva >initfnt $2f4	;chbase
	mva #$80 $26f	;grprior gr.10
	mva #33 $22f	;sdmctl dma+narrow
	pause 0
	mva #$ff portb ;turn on osrom a load next block
	rts
	
icolors	dta $00,$e4,$e2,$e6,$08,$0c,$04,$ee,$e8
icolors_ntsc
	dta $00,$f4,$f2,$f6,$08,$0c,$04,$fe,$f8
idl	
:9	dta $70
	dta $42,a(dtnx4bpp)
:9	dta 2
	dta $41,a(idl)
	
.proc	detect_video_system
	mva #0 ntsc
	sta ntsctimer
	ldx 20
	inx
	inx
x1	lda vcount
	a_lt ntsc x2
	sta ntsc
x2	cpx 20
	bne x1
	lda ntsc
	a_lt #140 sys_ntsc
	mva #1 ntsc
	rts
sys_ntsc	mva #0 ntsc
	rts
.endp

.proc	detect_stereo
	; By Draco
	; http://drac030.krap.pl/en-si-info.php
	sei
	mvx #0 SKCTL
	stx SKCTL+$10
	mvy #3 SKCTL+$10
	:2 sta WSYNC
	lda RANDOM
detect_loop
	and RANDOM
	inx
	bne detect_loop
	sty SKCTL
	cmp #$FF
	beq stereo_detected
	mva #1 stereo
	cli
	rts
stereo_detected
	mva #0 stereo
	cli
	rts
.endp
	
.endl

	ini code ;init
	org code+$400-.FileSize("title_new\4bpp\4bpp.scr") 
dtnx4bpp	ins "title_new\4bpp\4bpp.scr"
initfnt	ins "title_new\4bpp\4bpp.fnt",0,120*8	;120 chars used of 128

game


	org game
.local	relocation
	mpages = (d0-d1)/256 + 1
	target = $d800
	.print "pages: ",mpages
	pause 0
	sei
	mva #0 nmien
	mva #$fe portb	;turn off osrom
	ldx #mpages
	ldy #0
@	lda source,y
ptr1	equ *-1
	sta target,y
ptr2	equ *-1
	dey
	bne @-
	inc ptr1
	inc ptr2
	dex
	bne @-
	mva #$ff portb	;load next part
	mva #$40 nmien
	cli
	rts
.endl
source
	org $d800,*
d1
;stagedata
.rept 10,#
szx7_0:1	ins 'stages\tenstages00:1.dat.zx7'
.endr
.rept 10,#
szx7_1:1	ins 'stages\tenstages10:1.dat.zx7'
.endr
.rept 10,#
szx7_2:1	ins 'stages\tenstages20:1.dat.zx7'
.endr

pmgtemplate
:38	dta $ff
:218-33	dta $f0
:9	dta $ff
:33-9	dta $00

:38	dta $ff
:218-33	dta $00
:9	dta $ff
:33-9	dta $00

:38+10	dta $ff
:9*8-1	dta $f0
:1	dta $ff
:11*8-1	dta $f0
:24	dta $ff
:24+1	dta $00

:38+10	dta $ff
:9*8-1	dta $0f
:1	dta $ff
:11*8-1	dta $0f
:24	dta $ff
:24+1	dta $00

d0
	
.print "stage zx7 data: ",d1,"-",pmgtemplate
.print "reloc.end: ",*
	ini relocation
	
	org game
	ntsc_recolor
	
	;copy keycodes	
	ldy #$7f
@        	lda ($79),y ; pointer to keytable in osrom
        	sta keytable,y
        	dey
        	bpl @-
	
	;update stereo status in the credits
	lda stereo
	beq skip_stereo_credits_rewrite
	ldx #39
@	mva title_g2f.credits_text+280,x title_g2f.credits_text+80,x
	dex
	bpl @-
skip_stereo_credits_rewrite	
	
.local	game_cycle
	;lda #1
	;player.set_silent_init
	player.init
	
	
title	mva #debug_no_music player.msx_enabled
	pause 2
	jsr title_g2f.main
	
	player.silence
	game_init
	
	draw_background
	convert_tiles
	
	draw_stats
	draw_playfield
	
	reset_stage
	configure_tile_pool
	configure_gravity
	write_stage
	reset_score
	reset_gscore

	mva #1 load_stage.noanim
	load_stage
	mva #0 load_stage.noanim
	
	;turn on the screen
	vcount_wait_for_0
	mva #$c0 nmien 
	mva #0 player.next_song
	pause 0
	mva #0 player.song_finished
	mva #32+1+12+16 dmactl
	
	init_tile_buffer
	
	jsr next_tile.first
	form_megabomb
	pause 10
	next_tile
	
	mva #0 gover
	sta gwin
	;sta gcounter
	;sta ccounter

	mva #1 controls.trigger_prev	;initialize fire button debounce
	mva #$0f controls.stick_prev	;initialize stick state (all released)
	lda consol
	and #2
	beq game_select_held
	mva #0 controls.select_prev
	jmp game_select_ready
game_select_held
	mva #1 controls.select_prev
game_select_ready
	mva #5 speed	;controls responsiveness
	sta leveldone
	ift debug_winner == 1
	mva #2 stageno
	mva #9 stageno+1
	mva #9 stageno+2
	mva #0 leveldone
	eif
	
	;mva #4+4 xpos
	;mva #0 ypos 

	ift debug_tiledemo==1
	tiledemo
	eif
	
	
	;mva ctype draw_tile.type
loop	lda gover
	beq x1
	;game over sequence
	game_over
	lda gover
	beq x1
	pause 0
	mva #0 dmactl
	pause 0
	jmp title
x1	lda leveldone
	bne x2
	;next stage sequence
XXXX	next_stage
	inc leveldone
	lda gwin ;win
	jeq x2
	pause 0
	mva #0 dmactl
	pause 0
	jmp title
	
x2	
	mva #1 controls.handled
cloop	controls
	gravity
	;debug:
	;lda consol
	;cmp #6
	;beq XXXX
	lda ccounter
	a_lt speed cloop
	
	mva #0 ccounter
	jmp loop
.endl


.proc	animate_next_tile
	wait_vcount_lt #$4d ;start after the animated rows have been scanned
	clear_next_window
	copy_vram
	mva #0 step
	mva #1 save.clip
	
	;make fullbomb if less than 10 blocks on the field
	count_if_more_than_10_blocks
	beq no_make_fullbomb
	ldx tile.top_index
	lda tile.next,x
	tay
	lda tile.buffptr,y
	tay
	ldx #24
@	lda tile.buffer,y
	beq @+
	mva #C_CHARBOMB tile.buffer,y
@	dey
	dex
	bpl @-1 
;test end
no_make_fullbomb
loop	ldx tile.top_index
	lda tile.next,x
	load_tile_to_current
	ldx step
	mva xpath,x xpos
	mva ypath,x ypos
	;mva #$0f colpf0+4
	draw_current_tile	;draw next tile

	ldx step
	lda ypath2,x
	bmi go_delete

	sta ypos
	mva #22 xpos
	ldx tile.top_index
	lda tile.next,x
	tax
	lda tile.next,x
	load_tile_to_current
	draw_current_tile	;draw next-next tile

go_delete
	wait_vcount_ge #$4d
	wait_vcount_lt #$4d ;keep the tile visible through its next scan
	;mva #$02 colpf0+4
	ldx tile.top_index
	lda tile.next,x
	load_tile_to_current
	ldx step
	mva xpath,x xpos
	mva ypath,x ypos
	delete_current_tile	;delete next tile

	ldx step
	lda ypath2,x
	bmi go_next_frame	;skip delete if not drawn
	lda ypath2+1,x	;keep tile if not drawn on next frame
	bmi go_next_frame

	mva ypath2,x ypos
	mva #22 xpos
	ldx tile.top_index
	lda tile.next,x
	tax
	lda tile.next,x
	load_tile_to_current
	delete_current_tile	;delete next-next tile

go_next_frame
	inc step
	ldx step
	cpx #C_LENGTH
	jne loop

	mva #0 save.clip
	rts
;(22,6) -> (8,0)
step	dta 0
xpath	dta 21,20,19,18,17,16,15,14,13,12,11,10, 9, 8
ypath	dta  6, 5, 5, 4, 4, 3, 3, 2, 2, 1, 1, 0, 0, 0
C_LENGTH	equ ypath-xpath
ypath2	dta -1,-1,-1,-1, 9, 8, 7, 6,-1,-1,-1,-1,-1,-1,-1
.endp

.proc	place_tile
	mva #0 controls.ground_sfx_played
	ldx tile.type
	inc tile.placed_count,x
	draw_current_tile
	mva #0 detonate_bombs.consequent_detonation	;chain depth for this placement
linesloop
	count_full_lines
	lda bomb_buffer_index2
	beq x1
	add_score
	animate_full_lines
	copy_bomb_buffer
	detonate_bombs
	segmentation
gravloop
	ift debug_gravity == 1
	wait_for_start
	eif
	pause 1
	sticky_gravity
	cmp #0 ;nothing fell
	bne gravloop
	check_level_done
	jmp linesloop
	

	
x1	lda leveldone
	beq x0
	form_megabomb
	next_tile
	validate_current_tile
	jeq ok
	mva #1 gover ;game over
ok	draw_current_tile
x0	rts
.endp
	
.proc	count_full_lines
	mva #0 count
	sta bomb_buffer_index2
	
	ldx #23*2
x2	mwa lines,x w1
	ldy #5
x1	lda (w1),y
	cmp #C_CHAREMPTY
	beq nextline
x3	iny
	cpy #15
	bne x1
	inc count
	addbombs
	ldy count
	dey
	txa
	sta flbuffer,y	;store which line is full to buffer	
nextline	dex
	dex
	cpx #4
	bne x2
	rts
count	dta 0
flbuffer		;buffer of lines indexes
:C_LINES	dta 0
.endp

.proc	animate_full_lines
	mva #$ff first_full_line
	mva #0 counter
	lda count_full_lines.count
	jeq x0
	tay
	dey
	copy_vram
x1	lda count_full_lines.flbuffer,y
	tax
	mwa lines,x w1
	sty tmpy
	
	;fill full line with the fullline chars
	ldy #14
x2	lda (w1),y
	cmp #C_CHARBRICK
	bne @+
	mva #C_CHARFULLLINE (w1),y
@	cmp #C_CHARBOMBMARK
	bne @+
	mva #C_CHARFULLLINEBMB (w1),y
@	a_out2 #C_CHARMEGAMARK #C_CHARMEGAMARK+3 @+
	add #$04
	sta (w1),y
@	dey
	cpy #5
	bpl x2
	inc counter
	lda first_full_line
	bmi @+
	ldy #9
	mva undernumber (w2),y	;remove old number
	
@	lda first_full_line
	bpl @+
	mwa lines,x w2
@	inc first_full_line
	ldy #9
	mva (w2),y undernumber
	ldx counter
	lda fullline_numbers,x
	sta (w2),y	;write number of full lines on top line to the left
	
	lda counter
	add #5
	tax
	player.sfx_start
	pause 5

	ldy tmpy
	dey
	jpl x1
	
	pause 30
	copy_vram2
x0	rts

tmpy		dta 0
first_full_line	dta 0
counter		dta 0
undernumber	dta 0

.endp
fullline_numbers
	dta 2,3,7,8,9,10,11,12,14,15

;adds bombs in the current line to bomb buffer
.proc	addbombs	
	stx ztmp
	dey
x2	lda (w1),y
	cmp #C_CHARBOMB
	beq x1
	a_in #C_CHARMEGA #C_CHARMEGA+3 megabomb
x3	dey
	cpy #4
	bne x2
	
	ldx ztmp
	rts

x1	mva #C_CHARBOMBMARK (w1),y	;mark bomb that is detonating
	add_bomb_to_buffer
	jmp x3
	
megabomb	mark_megabomb
	jmp x3	

.endp

;marks megabomb and adds to buffer
.proc	mark_megabomb	;determine top left char position of megabomb
	mwx w1 w1tmp
	sty ytmp
	sta atmp
	sub #C_CHARMEGA
	a_lt #2 @+	;bottom line
	sub16 #32 w1
@	lda atmp ;fix for blast (searching from left to right)
	and #$01
	beq @+
	dew w1 ;dey ;when called from draw_blast y can be 0, hence dew w1	
	;(w1),y contains top left char pos.
@	add_megabomb_to_buffer
	
	mva #C_CHARMEGAMARK (w1),y
	iny
	mva #C_CHARMEGAMARK+1 (w1),y
	tya
	add #31
	tay
	mva #C_CHARMEGAMARK+2 (w1),y
	iny
	mva #C_CHARMEGAMARK+3 (w1),y	
	mwa w1tmp w1
	ldy ytmp	
	rts
w1tmp	dta 0,0
ytmp	dta 0
atmp	dta 0
.endp

;mega bomb
.proc	add_megabomb_to_buffer
	mva #$80 add_some_bomb_to_buffer.type 
	mva #2 add_some_bomb_to_buffer.size
	iny ;mega blast needs +1 because of even size
	add_some_bomb_to_buffer
	dey
	rts
.endp

;normal bomb
.proc	add_bomb_to_buffer
	mva #$00 add_some_bomb_to_buffer.type 
	mva #1 add_some_bomb_to_buffer.size
	add_some_bomb_to_buffer 
	rts
.endp

;generic type
.proc	add_some_bomb_to_buffer
	ldx bomb_buffer_index2
	tya
	add w1
	sta bomb_buffer+$100,x
	lda #0	
type	equ *-1
	adc w1+1
	sta bomb_buffer+$100+1,x
	lda #1
size	equ *-1
	sta blast_size_buffer+$100,x	;set initial blast width to 1
	sta blast_size_buffer+$100+1,x	;set initial blast height to 1
	inc bomb_buffer_index2
	inc bomb_buffer_index2
	rts
.endp

;copies buffer1 -> buffer2 and resets buffer1
.proc	copy_bomb_buffer
	ldx #0
@	mva bomb_buffer+$100,x bomb_buffer,x
	mva blast_size_buffer+$100,x blast_size_buffer,x
	inx
	bne @-
	mva bomb_buffer_index2 bomb_buffer_index
	mva #0 bomb_buffer_index2
	rts
.endp

bomb_buffer_index	dta 0
bomb_buffer_index2	dta 0
	
.proc	detonate_bombs
;bomb explosion propagation
;clear should be executed after each bombbuffer is blown
;important: do not extend bombbuffer with new bombs, rather store it elsewhere
;and detonate after clear
	ldy bomb_buffer_index
	jeq x0	;nothing to detonate
	lda count_full_lines.count
	add consequent_detonation
	a_ge #10 blast_size_max
	sub #1
	tax
	jmp blast_size_ready
blast_size_max
	ldx #9
blast_size_ready
	mva blast_width,x wblast 
	mva blast_height,x hblast
	ift debug_max_blast_size == 1
	mva #15 wblast
	sta hblast
	eif
loop3	copy_vram
	ldx #0
	player.sfx_start
loop2	mva #0 change	;reset change
	mva bomb_buffer_index bomb_buffer_iterator
	pause 0
loop	ldy bomb_buffer_iterator
	jeq x00
	dey
	dey
	sty bomb_buffer_iterator
	mva bomb_buffer,y w1
	lda bomb_buffer+1,y
	bpl @+
	jsr megabomb
	jmp megabomb_continue
@	sta w1+1
	
	lda blast_size_buffer,y
	a_ge wblast loop	;width is dominant so if blast width == wblast
			;then it is final for this one
	;grow blast width
	add #2
	sta blast_size_buffer,y
	inc change
			
@	lda blast_size_buffer+1,y
	a_ge hblast @+
	;grow blast height
	add #2
	sta blast_size_buffer+1,y
	inc change

megabomb_continue
@	lda blast_size_buffer,y
	tax
	lda blast_size_buffer+1,y
	tay
	draw_blast
	jmp loop

x00	pause 1
	lda change
	jne loop2
	pause 10
	/*ldy bstor	;bomb_buffer_top_index
	beq x0
	mva #0 bstor
	sty bomb_buffer_index
	mva #C_CHAREMPTY draw_detonation.ptr1
	jmp x1 */
	
	;clean up detonations
	ldx #21	;vram lines
	mwa #vram w1
	mwa #vram2 w2
	pause 0
;copy whole 2 top lines
	ldy #31+32+5
@	mva (w2),y (w1),y
	dey
	bpl @-
	
	add16 #64+5 w1
	add16 #64+5 w2

clear_loop	;clear playfield after detonations
	ldy #31
@	mva (w2),y (w1),y
	dey
	cpy #9
	bne @-
	
@	lda (w1),y
	/*cmp #C_CHARBOMB
	beq @+
	cmp #C_CHARBRICK
	beq @+
	cmp #C_CHARBOMBMARK
	beq @+
	a_in #C_CHARMEGAMARK #C_CHARMEGAMARK+3 @+
	a_in #C_CHARMEGA #C_CHARMEGA+3 @+ */
	a_in #$40 #$42 clear	;flat blast chars
	a_in #$47 #$4f clear	;rectangular blast chars
	jmp @+
clear	mva #C_CHAREMPTY (w1),y
@	dey
	bpl @-1
	add16 #32 w1
	add16 #32 w2
	dex
	bpl clear_loop
	
	;copy whole 2 bottom lines
	ldy #31+32-5
@	mva (w2),y (w1),y
	dey
	bpl @-

	pause 10
	
	copy_bomb_buffer
	lda bomb_buffer_index
	jne loop3
	lda consequent_detonation
	a_ge #9 x0
	inc consequent_detonation
x0	rts

;code fork for megabomb that has 10x8 blast
megabomb
	and #$7f	;remove $80 megabomb flag
	sta w1+1
	
	lda blast_size_buffer,y
	ift debug_max_blast_size == 1
	a_ge #15 x0
	els
	a_ge #10 x0	;width is dominant so if blast width == 10 (megablast)
	eif
			;then it is final for this one
	;grow blast width
	add #2
	sta blast_size_buffer,y
	inc change
			
@	lda blast_size_buffer+1,y
	ift debug_max_blast_size == 1
	a_ge #15 x0
	els
	a_ge #8 x0
	eif
	;grow blast height
	add #2
	sta blast_size_buffer+1,y
	inc change
	rts
	
	
ybt	dta 0,1,2,3
xbt	dta 3,4,5,6
ylines	dta 0,32,64,96
wbt	dta 6,8,10,12	;width of the blast
hbt	dta 1,3,5,7	;height of the blast
xblast	dta 0
yblast	dta 0
wblast	dta 0
hblast	dta 0
ylinesup	dta 0

change	dta 0	;>1 some change to blast has been made
bomb_buffer_iterator	dta 0

blast_width
	dta 7,7,7,7,8,11,12,13,13,15

blast_height
	dta 1,3,5,7,9,11,11,13,15,15
consequent_detonation	dta 0
.endp

;check if megabomb should be formed and if so do it
.proc	form_megabomb
	mwa #vram+C_TOP_LINE w1
	mva #C_LINES lines
x2	ldy #0
x1	lda (w1),y
	iny
	cmp #C_CHARBOMB
	bne @+
	jsr check2x2
	ldy tmpy
@	cpy #10
	bne x1
	add16 #32 w1
	dec lines
	bne x2
x0	rts
	
check2x2	sty tmpy
	lda (w1),y
 	cmp #C_CHARBOMB
 	bne x0
	tya
	add #32
	tay
	lda (w1),y
 	cmp #C_CHARBOMB
 	bne x0
	dey
	lda (w1),y
 	cmp #C_CHARBOMB
 	bne x0
	;form it
	ldx #5
	player.sfx_start
	mva #C_CHARMEGA+2 (w1),y
	pause 5
	iny
	mva #C_CHARMEGA+3 (w1),y
	pause 5
	ldy tmpy
	mva #C_CHARMEGA+1 (w1),y
	pause 5
	dey
	mva #C_CHARMEGA (w1),y
	pause 5
	add_score_megabomb
	rts
	
	
lines	dta 0
tmpy	dta 0
.endp

.proc	draw_detonation
	ldx detonate_bombs.hblast
x2	ldy detonate_bombs.wblast
x1	lda (w1),y
	cmp #C_CHAREMPTY
	beq x3
	cmp #C_CHARBRICK
	beq x3
	cmp #C_CHARBOMB
	beq x5 ;propagate blast
	cmp #C_CHARDETONATION
	beq x3
	jmp x4 ;do not draw blast outside playfield
x3	lda #C_CHARDETONATION
ptr1	equ *-1
	sta (w1),y
x4	dey
	bpl x1
	add16 #32 w1
	dex
	bne x2
	rts
	
x5	;add to bomb buffer
	mwa w1 w2
	stx xstor
	sty ystor
	;check_if_bomb_in_buffer_already
	;jne x6
	add_bomb_to_buffer
	;trigger_push_release ;debug
x6	mwa w2 w1
	ldx xstor
	ldy ystor
	jmp x3
xstor	dta 0
ystor	dta 0
.endp

;draws rectangular blast and adds blast-reached bombs to bomb buffer
;w1=contains center, x,y=width,height
.proc	draw_blast
	stx width
	mwa w1 center_ptr
	lda w1
	and #$1f
	sta center_x
	mva #0 clip_left
	txa
	lsr @
	sta subx
	lda center_x
	a_ge subx blast_left_inside
	lda subx
	sub center_x
	sta clip_amount
	lda width
	sub clip_amount
	sta draw_width
	mwa center_ptr w1
	sub16 center_x w1
	mva #0 left_x
	mva #1 clip_left
	jmp blast_clip_right
blast_left_inside
	lda center_x
	sub subx
	sta left_x
	mva width draw_width
	sub16 subx w1 ;subtract half of the width -> set left edge
blast_clip_right
	lda left_x
	add draw_width
	a_ge #32 blast_clip_right_edge
	jmp blast_width_ready
blast_clip_right_edge
	sub #32
	sta clip_amount
	lda draw_width
	sub clip_amount
	sta draw_width
blast_width_ready
	cpy #1
	jeq flat_blast
;rectangular blast
	dey
	tya
	lsr @
	sta suby
	;draw middle line
	ldx #$4a
	jsr set_blast_line_type
	jsr draw_blast_line	
	mwa w1 w1tmp
	mva #1 repeat

@	sub16 #32 w1	;line up
	lda w1+1
	a_lt >vram x00	;clip to beginning of vram
	lda repeat
	cmp suby
	beq x1
	jsr draw_blast_line ;inside line
	inc repeat
	jmp @-

	;draw top line
x1	ldx #$47	
	jsr set_blast_line_type
	jsr draw_blast_line
	
	;top part of blast is drawn, now to the bottom
x00
	lda width	;if width is even=>megabomb vertical blastsize fix 
	and #$01
	bne @+
	inc suby ;megabomb blastsize fix
	
@	ldx #$4a	;set middle line type again
	jsr set_blast_line_type
	mwa w1tmp w1
	mva #1 repeat
	
@	add16 #32 w1	;line down
	lda w1+1
	a_ge >vram2 x0	;clip to end of vram
	lda repeat
	cmp suby
	beq x2
	jsr draw_blast_line ;inside line
	inc repeat
	jmp @-
	
	;draw bottom line
x2	ldx #$4d	
	jsr set_blast_line_type
	jsr draw_blast_line
x0	rts

flat_blast
	ldx #$40
	jsr set_blast_line_type
	
draw_blast_line	
	lda w1+1
	a_lt >vram blast_line_done
	a_ge >vram2 blast_line_done
	ldy draw_width
	dey
	lda (w1),y
	cmp #C_CHARBOMB
	bne @+
	add_bomb_to_buffer
	jmp @+1
@	a_out2 #C_CHARMEGA #C_CHARMEGA+3 @+
	mark_megabomb
@	lda #$42 ;right piece
ptr3	equ *-1
	sta (w1),y 
	
	dey
midloop	lda (w1),y
	cmp #C_CHARBOMB
	bne @+
	add_bomb_to_buffer
	jmp @+1
@	a_out2 #C_CHARMEGA #C_CHARMEGA+3 @+
	mark_megabomb
@	lda #$41 ;middle piece
ptr2	equ *-1
	sta (w1),y

	dey
	bne midloop
	
	lda (w1),y
	cmp #C_CHARBOMB
	bne @+
	add_bomb_to_buffer
	jmp @+1
@	a_out2 #C_CHARMEGA #C_CHARMEGA+3 @+
	mark_megabomb
@	lda clip_left
	beq @+
	lda ptr2
	sta ptr1
@	lda #$40 ;left piece
ptr1	equ *-1
	sta (w1),y 
	rts

blast_line_done
	rts
	
subx	dta 0
suby	dta 0
width	dta 0
draw_width	dta 0
center_ptr	dta 0,0
center_x	dta 0
left_x	dta 0
clip_amount	dta 0
clip_left	dta 0
w1tmp	dta 0,0
repeat	dta 0

set_blast_line_type
	stx ptr1
	inx
	stx ptr2
	inx
	stx ptr3
	rts
.endp
	
.proc	gravity
	lda gcounter
	a_lt gravtick x0
	
	pause 0	;removes flicker
	delete_current_tile
	mva #0 gcounter	;reset gravity counter
	inc ypos
	validate_current_tile
	jeq ok
	dec ypos
	lda controls.ground_sfx_played
	bne ground_sound_done
	mva #1 controls.ground_sfx_played
	ldx #2
	player.sfx_start
ground_sound_done
	place_tile
	rts
ok	mva #0 controls.ground_sfx_played
	draw_current_tile
x0	rts
grav_anc	dta 0
.endp	
	
.proc	controls
	lda handled
	jeq x0

	;read ALL inputs first
	ldx:cpx:req 20	;removes flicker
	lda porta
	and #$0f
	sta stick_current
	
	getkeypressed
	sta controls.key_event
	cmp #' '
	bne @+
	pause_game
@
	lda controls.key_event
	cmp #27 ;esc
	bne @+
	mva #1 gover	;set game over
	jmp move_done
@	
	lda consol
	and #2
	beq select_pressed
	mva #0 controls.select_prev
	jmp select_checked
select_pressed
	lda controls.select_prev
	bne select_checked
	mva #1 controls.select_prev
	lda player.game_music_enabled
	eor #1
	sta player.game_music_enabled
	lda player.current_song
	beq select_apply_music_setting
	cmp #5
	bne select_checked
select_apply_music_setting
	lda player.game_music_enabled
	bne select_enable_music
	mva #1 player.msx_enabled
	player.silence
	jmp select_checked
select_enable_music
	mva #debug_no_music player.msx_enabled
select_checked
	;read joystick for movement (simultaneous directions allowed)
	;save horizontal bits for left/right direction comparison next frame
	lda stick_current
	and #$0c		;only horizontal bits
	sta stick_prev

	;check all directions independently (simultaneous movement allowed)
	;bit 0 = up, bit 1 = down, bit 2 = left, bit 3 = right
	;0 = pressed, 1 = released

	;check up (bit 0)
	lda stick_current
	and #1
	bne skip_up	;not pressed
	jsr move_up
skip_up

	;check down (bit 1) independently with its own delay counter
	lda stick_current
	and #2
	beq down_pressed_now	;bit clear = pressed
	;down NOT pressed now
	mva #0 down_delay_counter	;reset for next press
	jmp after_down_check
down_pressed_now
	;down IS pressed now
	lda down_delay_counter
	bne @+
	;timer at 0, allow move
	jsr move_down
	jmp after_down_check
@	;timer still counting, decrement it
	dec down_delay_counter

after_down_check

	;check left (bit 2)
	lda stick_current
	and #4
	beq left_pressed_now	;bit clear = pressed
	;left NOT pressed now - reset for next press
	mva #0 left_delay_counter
	mva #0 left_wall_sfx_played
	mva #1 left_first_repeat	;restore flag so next press has 10-frame delay
	jmp after_left_check
left_pressed_now
	;left IS pressed - check timer
	lda left_delay_counter
	bne @+
	;timer at 0, allow move
	jsr move_left
	jmp after_left_check
@	;timer still counting, decrement it
	dec left_delay_counter

after_left_check

	;check right (bit 3)
	lda stick_current
	and #8
	beq right_pressed_now	;bit clear = pressed
	;right NOT pressed now - reset for next press
	mva #0 right_delay_counter
	mva #0 right_wall_sfx_played
	mva #1 right_first_repeat	;restore flag so next press has 10-frame delay
	jmp after_right_check
right_pressed_now
	;right IS pressed - check timer
	lda right_delay_counter
	bne @+
	;timer at 0, allow move
	jsr move_right
	jmp after_right_check
@	;timer still counting, decrement it
	dec right_delay_counter

after_right_check

fire_check
	;handle rotation independently - after all directions checked
	lda trig0
	jeq rotate_check
	mva #1 trigger_prev	;button released, mark for next press

move_done
x0	rts

rotate_check
	lda trigger_prev
	beq move_done	;button held, don't rotate - just exit
	mva #0 trigger_prev	;mark that we've processed this press

rotate_back
	store_current
	delete_current_tile
:3	rotate_tile
	validate_current_tile
	jeq rotate_ok
	restore_current
	draw_current_tile	;redraw piece if rotation failed
	jmp check_move

check_move
	;after rotation, allow movement to continue on same frame
	lda stick_current
	cmp #$0f
	beq move_done	;no stick input

	;re-check down only after rotation (most important for tetris)
	lda stick_current
	and #2
	bne skip_down_after_rotate
	;down is still pressed, continue movement processing
	lda down_delay_counter
	bne skip_down_after_rotate
	;timer at 0, allow move
	jsr move_down
skip_down_after_rotate
	jmp move_done

rotate_ok
	ldx #4
	player.sfx_start
	draw_current_tile
	jmp check_move	;still process directional input after successful rotation

;movement with auto-repeat timing
.proc	move_left
	jsr do_move_left
	;after move, check if first repeat or subsequent
	lda left_first_repeat
	beq @+
	;first repeat: set up 10-frame delay before repeating
	mva #0 left_first_repeat	;mark as no longer first repeat
	mva #10 left_delay_counter	;wait 10 frames before first repeat
	rts
@	;subsequent repeats: faster, every 2 frames
	mva #2 left_delay_counter	;repeat every 2 frames
	rts
.endp

.proc	move_right
	jsr do_move_right
	;after move, check if first repeat or subsequent
	lda right_first_repeat
	beq @+
	;first repeat: set up 10-frame delay before repeating
	mva #0 right_first_repeat	;mark as no longer first repeat
	mva #10 right_delay_counter	;wait 10 frames before first repeat
	rts
@	;subsequent repeats: faster, every 2 frames
	mva #2 right_delay_counter	;repeat every 2 frames
	rts
.endp

.proc	move_down
	jsr do_move_down
	;down repeats very fast - every frame
	mva #1 down_delay_counter	;repeat every frame (fastest repeat)
	rts
.endp

.proc	move_up
	;up usually not used in tetris
	rts
.endp

.proc	do_move_left
	delete_current_tile
	dec xpos
	validate_current_tile
	jeq @+
	inc xpos	;revert
	jmp move_failed
@	draw_current_tile
	rts
move_failed
	lda controls.left_wall_sfx_played
	bne left_wall_sound_done
	lda #5
	piece_touches_edge
	bcc left_wall_sound_done
	mva #1 controls.left_wall_sfx_played
	ldx #3
	player.sfx_start
left_wall_sound_done
	draw_current_tile
	rts
.endp

.proc	do_move_right
	delete_current_tile
	inc xpos
	validate_current_tile
	jeq @+
	dec xpos	;revert
	jmp move_failed
@	draw_current_tile
	rts
move_failed
	lda controls.right_wall_sfx_played
	bne right_wall_sound_done
	lda #14
	piece_touches_edge
	bcc right_wall_sound_done
	mva #1 controls.right_wall_sfx_played
	ldx #3
	player.sfx_start
right_wall_sound_done
	draw_current_tile
	rts
.endp

.proc	piece_touches_edge
	sta edge_target
	lda edge_target
	sub xpos
	bcc edge_not_found
	sta edge_column
	ldx tile.type
	lda tile.sizes,x
	sta edge_width
	lda edge_column
	cmp edge_width
	bcs edge_not_found
	ldx edge_column
	ldy edge_width
edge_scan
	lda current,x
	cmp #C_CHAREMPTY
	bne edge_found
	txa
	add edge_width
	tax
	dey
	bne edge_scan
edge_not_found
	clc
	rts
edge_found
	sec
	rts
edge_target	dta 0
edge_column	dta 0
edge_width	dta 0
.endp

.proc	do_move_down
	delete_current_tile
	inc ypos
	validate_current_tile
	jeq @+
	dec ypos	;revert
	jmp move_failed
@	mva #0 controls.ground_sfx_played
	mva #0 gcounter	;reset gravity when forced move down
	ldx speed
	dex
	stx ccounter	;makes falling faster than other controls
	draw_current_tile
	rts
move_failed
	lda controls.ground_sfx_played
	bne down_sound_done
	mva #1 controls.ground_sfx_played
	ldx #2
	player.sfx_start
down_sound_done
	draw_current_tile
	rts
.endp

handled	dta 0
trigger_prev	dta 0	;debounce for fire button
stick_prev	dta $0f	;previous joystick state (all released)
stick_current	dta $0f	;current joystick state

left_delay_counter	dta 0	;countdown timer for left repeat delay
right_delay_counter	dta 0	;countdown timer for right repeat delay
left_wall_sfx_played	dta 0
right_wall_sfx_played	dta 0
ground_sfx_played	dta 0
down_delay_counter	dta 0	;countdown timer for down repeat delay
key_event	dta 0
select_prev	dta 0

left_first_repeat	dta 0	;flag: 1 if first repeat pending, 0 if subsequent
right_first_repeat	dta 0	;flag: 1 if first repeat pending, 0 if subsequent

.endp

.proc	pause_game
	copy_vram
	mwa #vram+5 w1
	ldx #24
pause_clear_row
	lda #0
	ldy #9
@	sta (w1),y
	dey
	bpl @-
	add16 #32 w1
	dex
	bne pause_clear_row

	ldx #4
@	mva ptx,x vram+8+13*32,x
	dex
	bpl @-

pause_wait
	getkeypressed
	cmp #' '
	bne pause_wait

	copy_vram2
	rts
ptx	dta d'PAUSE'
.endp

;fills buffer with tiles
.proc	init_tile_buffer
	mva #0 tile.top_index
	mva #tile.C_BUFFSIZE-1 tile.bottom_index
	mva #tile.C_BUFFSIZE-1 repeat
	mva #-1 tile.fullbomb_counter
	mva #0 tile.history_count
	sta tile.opening_pending
	ldx #4
@	sta tile.history,x
	dex
	bpl @-

	mva #3 tile.opening_pending

@	add_new_tile_to_buffer
	dec repeat
	bpl @-
	
	ldx #1
	lda tile.buffptr,x
	tay
	ldx #24
	lda #0
@	sta tile.buffer,y
	dey
	dex
	bpl @-
	
	mva #0 tile.top_index
	mva #tile.C_BUFFSIZE-1 tile.bottom_index
	rts
repeat	dta 6
.endp

.proc	next_tile
	dec_score
first
	animate_next_tile
	add_new_tile_to_buffer
	;load tile from buffer top+1
	ldx tile.top_index
	lda tile.next,x	
	load_tile_to_current
	
	;draw it in next area
/*	mva #22 xpos
	mva #6 ypos
	draw_current_tile
*/	
	;load tile from buffer top
	lda tile.top_index
	load_tile_to_current
	
	mva #4+4 xpos
	mva #0 ypos
	sta controls.handled
	sta gcounter
	sta ccounter
	mva #1 controls.trigger_prev	;start with button released

	;reset movement timers for new tile
	mva #0 controls.left_delay_counter	;no delay initially
	mva #0 controls.right_delay_counter	;no delay initially
	mva #0 controls.down_delay_counter	;no delay initially
	mva #1 controls.left_first_repeat	;mark first repeat pending
	mva #1 controls.right_first_repeat	;mark first repeat pending
	mva #$0c controls.stick_prev	;reset horizontal state (center, both released)

	;note: move_left/move_right will set timers to:
	; - 10 frames delay before first repeat
	; - 2 frames repeat thereafter (30 moves/sec at 60 FPS, very responsive)
	;release detection resets timers for instant next tap

	rts
.endp

.proc	make_fullbomb
	ldx tile.type
	lda tile.dsizes,x
	tay
@	lda current,y
	cmp #C_CHARBRICK
	bne @+
	mva #C_CHARBOMB current,y	
@	dey
	bpl @-1
	rts
.endp

.proc	add_bomb_to_tile
	;add single bomb
	ldx tile.type
	lda tile.dsizes,x
	sta dsize
	
@	lda random
	and #%00001111	;biggest size
	a_ge dsize @-
	tay
	lda current,y
	cmp #C_CHARBRICK
	bne @-	;if empty find another brick	
	mva #C_CHARBOMB current,y
	rts
	
dsize	dta 0
.endp
	
.proc	draw_background
	ldx #0
x1	
:4	mva data+$100*:1+32*4,x vram+$100*:1,x

	inx
	bne x1
	
	;fill vramtop (covers top 2 lines of playfield)
	ldx #63
@	mva data+32*4,x vramtop,x
	dex
	bpl @-
	
	;draw pmg overlay
	;copy ingame pmg from the template
	ldx #0
@
:4	mva pmgtemplate+:1*$100,x mypmbase+:1*$100,x
	dex 
	bne @-
	
	rts
;playfield background - vanishing tetris pieces
data	ins 'bg2_narr/bg2_narrow.scr'
.endp

.proc	clear_next_window
	ldx #4
	lda #C_CHAREMPTY
x1
:5	sta vram+32*(6+:1)+22,x
	dex
	bpl x1
	rts
.endp
	
.proc	draw_stats
	mwa #stats w1
	mwa #vram+32*3+20 w2
	ldx #19
x2	ldy #7
x1	mva (w1),y (w2),y
	dey
	bpl x1
	
	add16 #8 w1
	add16 #32 w2
	
	dex
	bpl x2
	rts
	
stats	dta d'yqqqqqqz'
	dta d'p NEXT p'
:6	dta d'p      p'
	dta d'rqqqqqqs'
	dta d'yqqqqqqz'
	dta d'pSCORE p'
	dta d'p      p'
	dta d'p      p'
	dta d'pSTAGE p'
	dta d'p      p'
	dta d'p      p'
	dta d'pGRAND p'
	dta d'pSCORE p'
	dta d'p      p'
	dta d'%$$$$$$&'
.endp
	
.proc	draw_playfield
	
	mwa #playfield w1
	mwa #vram+4 w2
	ldx #23
x2	ldy #11
x1	mva (w1),y (w2),y
	dey
	bpl x1
	add16 #32 w2
	
	dex
	bpl x2

	;bottom part
	add16 #12 w1
	ldy #11
@	mva (w1),y (w2),y
	dey
	bpl @-
	rts
.endp

.proc	delete_current_tile
	inc save.delete
	draw_current_tile
	dec save.delete
	rts
.endp

;try drawing, if possible it is valid
.proc	validate_current_tile
	inc save.validate
	mva #0 save.valid	;reset validation result
	draw_current_tile
	dec save.validate
	lda save.valid
	rts
.endp

.proc	store_current
	ldx #24
@	mva current,x store,x
	dex
	bpl @-
	rts
store	
:25	dta 0
.endp

.proc	restore_current
	ldx #24
@	mva store_current.store,x current,x
	dex
	bpl @-
	rts
.endp

;prepares tile into "current"
;containing hflip and bomb(s)
.proc	prepare_tile
	lda tile.type
	asl @
	tax
	lda tile.addresses,x
	sta w1
	lda tile.addresses+1,x
	sta w1+1
	
	ldx tile.type
	lda tile.dsizes,x
	tay
	dey
	sty dsize

	;copy tile teplate to current
@	lda (w1),y 
	sta current,y
	dey
	bpl @-
	
	lda tile.fullbomb_counter
	beq @+
	add_bomb_to_tile
@
	ldy dsize
x1	lda current,y 
	cmp #"X"	;replace with charbrick
	bne @+
	mva #C_CHARBRICK current,y
@	dey
	bpl x1
	
	lda tile.fullbomb_counter
	bne x2
	
	;full bomb
	ldy dsize
@	lda current,y
	cmp #C_CHARBRICK
	bne @+
	mva #C_CHARBOMB current,y	
@	dey
	bpl @-1

x2	lda hflip
	bne x0
	
	;horizontal flip
	lda dsize
	cmp #24
	jeq x6
	cmp #8 
	beq x4
	cmp #3
	beq x5
	ldy #15

;4x4 flip
	ldy #7
@	lda flipdata4,y
	tax
	mva current,x tmp
	stx tmpx
	lda flipdata4+8,y
	tax
	lda current,x
	sta tmp+1
	mva tmp current,x
	ldx tmpx
	mva tmp+1 current,x
	dey
	bpl @-		
x0	rts

;3x3 flip
x4	ldy #2
@	lda flipdata3,y
	tax
	mva current,x tmp
	stx tmpx
	lda flipdata3+3,y
	tax
	lda current,x
	sta tmp+1
	mva tmp current,x
	ldx tmpx
	mva tmp+1 current,x
	dey
	bpl @-
	rts
	
;2x2 flip
x5	mva current tmp
	mva current+1 current
	mva tmp current+1
		
	mva current+2 tmp
	mva current+3 current+2
	mva tmp current+3
	rts

;5x5 flip
x6	ldx #0
flip5_row
	lda current,x
	sta tmp
	lda current+4,x
	sta current,x
	lda tmp
	sta current+4,x
	lda current+1,x
	sta tmp
	lda current+3,x
	sta current+1,x
	lda tmp
	sta current+3,x
	txa
	add #5
	tax
	cpx #25
	bne flip5_row
	rts
	
tmp	dta 0,0
tmpx	dta 0
dsize	dta 0
hflip	dta 0
;0,1,2,3
;4,5,6,7
;8,9,a,b
;c,d,e,f
flipdata4 dta 0,4,8,$c,1,5,9,$d
	dta 3,7,$b,$f,2,6,$a,$e
	
;0,1,2
;3,4,5
;6,7,8
flipdata3	dta 0,3,6
	dta 2,5,8
.endp

.proc	rotate_tile
	ldx tile.type
	lda tile.sizes,x
	cmp #5
	jeq rotate5
	cmp #3
	jeq rotate3
	cmp #2
	jeq rotate2

rotate4
; 0123
; 4567
; 89ab
; cdef

	ldx #15
@	lda matches,x
	tay
	mva current,y robuff,x
	dex
	bpl @-
	
	ldx #15
@	mva robuff,x current,x
	dex
	bpl @-
	
	rts

rotate5
	ldx #24
rotate5_copy
	lda matches5,x
	tay
	mva current,y robuff5,x
	dex
	bpl rotate5_copy
	ldx #24
rotate5_restore
	mva robuff5,x current,x
	dex
	bpl rotate5_restore
	rts

matches5	dta 4,9,14,19,24
	dta 3,8,13,18,23
	dta 2,7,12,17,22
	dta 1,6,11,16,21
	dta 0,5,10,15,20
robuff5
:25	dta 0

matches	dta 3,7,$b,$f
	dta 2,6,$a,$e
	dta 1,5,9,$d
	dta 0,4,8,$c
robuff	
:16	dta 0
tmp	dta 0

; 01
; 23	
rotate2
	mva current tmp
	mva current+1 current
	mva current+3 current+1
	mva current+2 current+3
	mva tmp current+2
	rts

rotate3
; 012
; 345
; 678	
	;diagonals
	mva current tmp
	mva current+2 current
	mva current+8 current+2
	mva current+6 current+8
	mva tmp current+6
	
	;orthogonals
	mva current+1 tmp
	mva current+5 current+1
	mva current+7 current+5
	mva current+3 current+7
	mva tmp current+3 
	
	;4 is not moving at all
	rts
.endp

;tile has to be prepared first!
.proc	draw_current_tile
	lda ypos
	asl @
	tax
	
	lda lines,x
	add xpos
	sta save.ptr1
	mva lines+1,x save.ptr1+1

	ldx tile.type
	lda tile.sizes,x
	cmp #5
	beq draw5
	cmp #3
	beq draw3
	cmp #2
	beq draw2
	
draw4
	ldy #15
@	lda dr4table,y
	tax
	lda current,y
	cmp #C_CHAREMPTY
	beq draw4_next
	save
draw4_next dey
	bpl @-
	rts

draw5
	ldy #24
draw5_loop
	lda dr5table,y
	tax
	lda current,y
	cmp #C_CHAREMPTY
	beq draw5_next
	save
draw5_next dey
	bpl draw5_loop
	rts

dr5table
:5	dta 0+:1*32, 1+:1*32, 2+:1*32, 3+:1*32, 4+:1*32

dr4table
:4	dta 0+:1*32, 1+:1*32, 2+:1*32, 3+:1*32

draw3
	
	ldy #8
@	lda dr3table,y
	tax
	lda current,y
	cmp #C_CHAREMPTY
	beq draw3_next
	save
draw3_next dey
	bpl @-
		rts

dr3table
:3	dta 0+:1*32, 1+:1*32, 2+:1*32
	
draw2
	lda current
	ldx #32
	save
	lda current+1
	inx
	save
	lda current+2
	ldx #64
	save
	lda current+3
	inx
	save
	rts
.endp

;saves (draws) single character to ptr1,x position
;does not change X,Y	
.proc	save
	cmp #C_CHAREMPTY
	beq x0	;draw only those that are not empty
	sta ztmp
	lda clip
	bne x5	;clipping branch
	lda delete
	beq x1
	;delete branch
	lda #C_CHAREMPTY
	jmp x2
x1	lda validate
	beq x3
	;validate branch
	mwa ptr1 ptr2
	lda $ffff,x
ptr2	equ *-2
	cmp #C_CHAREMPTY
	bne x4 ;invalid
	rts
	
x3	lda ztmp
x2	sta $ffff,x
ptr1	equ *-2
x0	rts
x4	inc valid
	rts
;clipping branch	
x5	lda delete
	bne x6 ;delete clip branch
	mwa ptr1 ptr3
	lda $ffff,x
ptr3	equ *-2
	cmp #C_CHAREMPTY
	beq x3
	rts
;delete clip branch - needs vram copy!!!	
x6	mva ptr1 ptr4
	lda ptr1+1
	add #>vram2->vram
	sta ptr4+1	;vram2 address
	lda $ffff,x
ptr4	equ *-2
	jmp x2
	
delete	dta 0	;1 = delete tile
validate	dta 0	;1 = validate tile
valid	dta 0	;>0 - invalid
clip	dta 0	;1 = use clipping (draw only on empty chars)
.endp

.proc	add_new_tile_to_buffer	
	dec tile.fullbomb_counter
	bpl x2
	
	lda title_g2f.joy_control.item+1
	cmp #2
	beq hard_fullbomb
	cmp #1
	beq normal_fullbomb

	;Keep the existing Easy-mode cadence.
	lda stage
	a_ge #4 easy_fullbomb_8
	ldx #16
	jmp set_fullbomb_counter
easy_fullbomb_8
	ldx #8
	jmp set_fullbomb_counter

normal_fullbomb
	lda tile.stage_level
	a_ge #70 normal_fullbomb_17
	a_ge #50 normal_fullbomb_12
	a_ge #20 normal_fullbomb_9
	ldx #7	;8 pieces
	jmp set_fullbomb_counter
normal_fullbomb_9
	ldx #8	;9 pieces
	jmp set_fullbomb_counter
normal_fullbomb_12
	ldx #11	;12 pieces
	jmp set_fullbomb_counter
normal_fullbomb_17
	ldx #15	;17 pieces
	jmp set_fullbomb_counter

hard_fullbomb
	lda tile.stage_level
	a_ge #70 hard_fullbomb_21
	a_ge #50 hard_fullbomb_15
	a_ge #20 hard_fullbomb_10
	ldx #7	;8 pieces
	jmp set_fullbomb_counter
hard_fullbomb_10
	ldx #9	;10 pieces
	jmp set_fullbomb_counter
hard_fullbomb_15
	ldx #14	;15 pieces
	jmp set_fullbomb_counter
hard_fullbomb_21
	ldx #20	;21 pieces

set_fullbomb_counter
	stx tile.fullbomb_counter
		
x2	jsr choose_tile_type
	sta tile.type
	lda random
	and #$08
	sta prepare_tile.hflip
	prepare_tile	;prepares tile to current
	
	add_current_to_tile_buffer_bottom
	rts

.proc	choose_tile_type
	lda tile.opening_pending
	beq regular_pick
	jsr choose_safe_type
	dec tile.opening_pending
	bcc regular_pick
	sta tile.candidate
	jsr remember_tile_type
	lda tile.candidate
	rts

regular_pick
	lda tile.maxtype
	cmp #1
	bne @+
	mva #0 tile.candidate
	jsr remember_tile_type
	lda tile.candidate
	rts
@
	mva #0 tile.reroll_count
candidate_roll
	lda random
	and #tile.C_TYPE_CAPACITY-1
	a_ge tile.maxtype candidate_roll
	tax
	lda tile.type_pool,x
	sta tile.candidate
	jsr candidate_is_blocked
	bcc accept_candidate
	lda tile.reroll_count
	cmp #4
	beq accept_candidate
	inc tile.reroll_count
	jmp candidate_roll

accept_candidate
	jsr remember_tile_type
	lda tile.candidate
	rts

.proc	choose_safe_type
	mva #0 tile.safe_count
	mva #0 tile.safe_cursor
	mva #tile.C_SAFE_COUNT tile.safe_pool_limit
	lda tile.opening_pending
	beq scan_safe_count
	mva #tile.C_COMPACT_COUNT tile.safe_pool_limit
scan_safe_count
	ldx tile.safe_cursor
	lda tile.safe_pool,x
	sta tile.candidate
	jsr candidate_is_active
	bcs safe_count_next
	jsr candidate_is_blocked
	bcs safe_count_next
	inc tile.safe_count
safe_count_next
	inc tile.safe_cursor
	lda tile.safe_cursor
	cmp tile.safe_pool_limit
	bne scan_safe_count
	lda tile.safe_count
	bne safe_count_ready
	lda tile.safe_pool_limit
	cmp #tile.C_SAFE_COUNT
	beq no_safe_type
	mva #tile.C_SAFE_COUNT tile.safe_pool_limit
	mva #0 tile.safe_cursor
	jmp scan_safe_count
safe_count_ready
safe_roll
	lda random
	and #$0f
	a_ge tile.safe_count safe_roll
	sta tile.safe_index
	mva #0 tile.safe_cursor
scan_safe_selection
	ldx tile.safe_cursor
	lda tile.safe_pool,x
	sta tile.candidate
	jsr candidate_is_active
	bcs safe_selection_next
	jsr candidate_is_blocked
	bcs safe_selection_next
	lda tile.safe_index
	beq safe_type_found
	dec tile.safe_index
safe_selection_next
	inc tile.safe_cursor
	lda tile.safe_cursor
	cmp tile.safe_pool_limit
	bne scan_safe_selection
	clc
	rts
safe_type_found
	lda tile.candidate
	sec
	rts
no_safe_type
	clc
	rts
.endp

.proc	candidate_is_active
	ldx #0
active_scan
	x_ge tile.maxtype inactive_type
	lda tile.type_pool,x
	cmp tile.candidate
	beq active_type
	inx
	jmp active_scan
active_type
	clc
	rts
inactive_type
	sec
	rts
.endp

.proc	candidate_is_blocked
	lda tile.history_count
	beq no_history
	sta tile.check_count
	ldx #0
history_scan
	cpx tile.check_count
	bcs history_allowed
	lda tile.candidate
	cmp tile.history,x
	beq blocked
	inx
	jmp history_scan
history_allowed
	clc
	rts
blocked
	sec
	rts
no_history
	clc
	rts
.endp

.proc	remember_tile_type
	ldx #4
@	lda tile.history-1,x
	sta tile.history,x
	dex
	bne @-
	lda tile.candidate
	sta tile.history
	lda tile.history_count
	cmp #5
	beq history_count_ready
	inc tile.history_count
history_count_ready
	rts
.endp

.endp

;moves buffer pointers and adds current tile to the bottom of buffer
.proc	add_current_to_tile_buffer_bottom
	ldx tile.top_index
	lda tile.next,x
	sta tile.top_index
	
	ldx tile.bottom_index
	lda tile.next,x
	sta tile.bottom_index
	tay
	
	;copy
	ldx #24	;max tile size
	lda tile.buffptr,y
	tay
@	mva current,x tile.buffer,y
	dey
	dex
	bpl @-
	
	;store type of this tile
	lda tile.type
	ldy tile.bottom_index
	sta tile.typebuff,y
	rts
.endp	
.endp



;A - index in the buffer
.proc	load_tile_to_current
	pha
	ldx #24
	tay
	lda tile.buffptr,y
	tay
@	mva tile.buffer,y current,x
	dey
	dex
	bpl @-
	
	;load type
	pla
	tay
	lda tile.typebuff,y
	sta tile.type
	rts	
.endp

.local	tile
C_BUFFSIZE	equ 6	;size of buffer
C_TYPE_CAPACITY	equ 32	;candidate RNG supports up to 32 selectable types
C_TILE_TYPE_COUNT	equ 20
addresses
:20		dta a(tile:1)
sizes		dta 3,3,3,3,2,2,2,4
		dta 3,3	;normal
		dta 4,4,4,3,5,3,3,3,3,3	;hard
dsizes		dta 9,9,9,9,4,4,4,16
		dta 9,9	;normal
		dta 16,16,16,9,25,9,9,9,9,9
type		dta 1
placed_count
:C_TILE_TYPE_COUNT	dta 0
buffer
:25*C_BUFFSIZE	dta " "
typebuff	
:C_BUFFSIZE	dta 1
temp	
:25		dta " "
maxtype		dta 8	;number of active types
top_index		dta 0
bottom_index	dta C_BUFFSIZE-1
fullbomb_counter	dta 0
C_SAFE_COUNT	equ 7
C_COMPACT_COUNT	equ 3
safe_pool	dta 4,5,6,3,1,2,0
opening_pending	dta 0
history_count	dta 0
check_count	dta 0
candidate	dta 0
reroll_count	dta 0
safe_count	dta 0
safe_index	dta 0
safe_cursor	dta 0
safe_pool_limit	dta 0
stage_level	dta 0
stage_tens	dta 0
type_pool
:C_TYPE_CAPACITY	dta 0
history
:5	dta 0
next	;next index - helps to cycle the buffer
:C_BUFFSIZE-1	dta :1+1
		dta 0
buffptr
:C_BUFFSIZE	dta 25*:1+24	;buffer pointer of endbyte of each tile
.endl

current	
:25	dta " "


lines
:25	dta a(vram+32*:1)

gamedli	pha
	txa
	pha
	ldx vcount
.rept 7	
	sta wsync
	lda pcolors,x 
:4	sta colpm0+:1
	inx
.endr
	pla
	tax
	pla
	rti

gamevbi	phr
	mva #$0f colpf0+4
	sta wsync
	
	lda ntsc
	bne playpal
	inc ntsctimer
	lda ntsctimer
	a_ge #6 deadtick
playpal	inc 20
	inc gcounter
	inc ccounter
	jmp cont		
deadtick	mva #255 ntsctimer

cont
	
	mva >gamefont chbase
c60	mva #$ec colpf0
c61	mva #$e4 colpf0+1
c62	mva #$38 colpf0+2
c63	mva #$76 colpf0+3
	mva #$00 colpf0+4
:4	sta colpm0+:1

	ift debug_vram_flicker == 1
	switch_vram
	eif

	ift debug_no_music == 0
	lda ntsc
	bne @+
	lda ntsctimer
	a_ge #6 skipplay
@	player.sfx_step		;effect values for this frame (both updates use them)
	player.play_frame
;:2000	nop
	;mva #$0f colpf0+4
	player.play_frame
	;mva #$00 colpf0+4
	eif

skipplay
	
	plr
	rti	
	
playfield
	dta d'p',d'          ',d'p'*
	dta d'%$$$$$$$$$$&'		


;# = regular brick which can be bomb
;X = regular brick which cannot be bomb
;3x3
tile0	dta "   "
	dta " ##"
	dta "## "
	
tile1	dta "   "
	dta "#X#"
	dta " # "
	
tile2	dta "   "
	dta "#X#"
	dta "  #"

tile3	dta "   "
	dta "#X#"
	dta "   "
	
;2x2	
tile4	dta "##"
	dta "##"
	
tile5	dta "##"
	dta "# "
	
tile6	dta "  "
	dta "##"

;4x4	
tile7	dta "    "
	dta "#XX#"
	dta "    "
	dta "    "
	
;additional tiles in normal mode after stage 25
;3x3
tile8	dta " # "
	dta "#X#"
	dta " # "

tile9	dta "  #"
	dta "#XX"
	dta "  #"
	
;additional tiles in HARD mode after some stages are done:
;stage 10
;4x4
tile10	dta "    "
	dta "  ##"
	dta "#X# "
	dta "    "

tile11	dta "    "
	dta "#XX#"
	dta "  # "
	dta "    "
;stage20
tile12	dta "    "
	dta "#XX#"
	dta "#   "
	dta "    "

tile13	dta "#X#"
	dta "## "
	dta "   "
;5x5
tile14	dta "     "
	dta "     "
	dta "#XXX#"
	dta "     "
	dta "     "

;stage25
;3x3
tile15	dta "#X#"
	dta "X  "
	dta "#  "
;stage40
;3x3
tile16	dta "  #"
	dta " ##"
	dta "## "
;also tile8,9 are here from stage 40	

tile17	dta "# #"
	dta "#X#"
	dta "   "
	
tile18	dta "#  "
	dta "#X#"
	dta "  #"

tile19	dta "#  "
	dta "#X#"
	dta " # "
	
	dta $ff
	
;switches # -> charbrick
.proc	convert_tiles
	ldx #0
x1	lda tile0,x
	cmp #$ff
	beq x0
	cmp #"#"
	bne @+
	lda #C_CHARBRICK
	sta tile0,x
@	inx
	bne x1
x0	rts
.endp
	
.proc 	game_init
	mva #0 nmien		
	sta dmactl
	ldx #tile.C_TILE_TYPE_COUNT-1
	lda #0
@ 	sta tile.placed_count,x
	dex
	bpl @-
	mva #$fe portb	;osrom off, basicrom off
	mwa #NMI $fffa

	mwa #gamedl dlistl
	mwa #gamedli dli_ptr
	mwa #gamevbi vbi_ptr
	
	mva #$03 gractl
	mva >mypmbase pmbase
	mva #4 prior
	mva #8 consol
	
:4	mva #64+32*:1 hposp0+:1
:4	mva #0 hposm0+:1
	lda #$18
	getcolor
:4	sta colpm0+:1
:4	mva #3 sizep0+:1

	rts
.endp
	
NMI	bit nmist
	bpl nmi_vbi	;vbi
	jmp (dli_ptr)	;dli
nmi_vbi	jmp (vbi_ptr)
	

	
	.align $400
gamefont	ins 'deto.fnt'
;titlefont	ins 'title\detx_title.fnt'
gamedl	dta $70,$70+$80
	dta $44+$80
	dta a(vramtop),$84
	dta $44+$80
gdvrptr	dta a(vram+64)
:23	dta 4+$80
	dta $41,a(gamedl)
	
/*
titledl	
:7	dta $70
	dta $42,a(titvram)
:7	dta 2
	dta $F0,$44,a(texts)
	dta $70,$70,4,$70,$70,4
	dta $41,a(titledl)
*/

;wait for push and release of trigger
.proc	trigger_push_release
x1	getkeypressed
	cmp #27 ;esc
	beq x0
	lda trig0
	bne x1
x2	lda trig0
	beq x2
x0	rts
.endp


.local	title_g2f
	integrated = 1
	icl "title_new\logo\dtnx_pg_adjusted.asm"
.endl
/*	
titvram	ins 'title\detx_title.scr'

texts	dta "   CREATED BY MARTIN SIMECEK    "
	
	dta "   HTTP://MATOSIMI.ATARI.ORG    "	
	
	dta "  ABBUC SOFTWARE CONTEST 2020   "

*/

score	equ vram+32*14+21 ;leftmost char
gscore 	equ vram+32*21+21 ;leftmost char
stage	equ vram+32*17+26 ;last char

.proc	reset_score
	mva #"1"* score+3
	mva #"0"* score+4
	sta score+5
	rts
.endp

.proc	reset_stage
	lda title_g2f.joy_control.training_mode
	beq reset_stage_from_set
	mva title_g2f.joy_control.training_stage stageno
	mva title_g2f.joy_control.training_stage+1 stageno+1
	mva title_g2f.joy_control.training_stage+2 stageno+2
	mva #1 load_stage.force_unpack
	rts
reset_stage_from_set
	mva #0 stageno+2
	sta stageno+1
	mva title_g2f.joy_control.item+2 stageno	;hundreds based on the set selected
	ift debug_start_stage > 0
	mva #debug_start_stage/10 stageno+1
	mva #debug_start_stage%10 stageno+2
	mva #1 load_stage.force_unpack
	eif
	rts
.endp

.proc	write_stage
	ldy #2
@	lda stageno,y
	add #"0"*
	sta stage-2,y
	dey
	bpl @-
	rts
.endp

.proc	save_title_score
	ldx #5
@	lda gscore,x
	and #$0f
	sta title_g2f.scoreboard.score_new,x
	dex
	bpl @-
	ldx #2
@	lda stageno,x
	sta title_g2f.scoreboard.mxstage_new,x
	dex
	bpl @-
	rts
.endp

.proc	save_training_stage
	mva stageno title_g2f.joy_control.training_stage
	mva stageno+1 title_g2f.joy_control.training_stage+1
	mva stageno+2 title_g2f.joy_control.training_stage+2
	lda title_g2f.joy_control.training_mode
	beq training_stage_saved
	title_g2f.training_render_stage
training_stage_saved
	rts
.endp


.proc	reset_gscore
	lda #"0"* 
	sta gscore+5
	rts
.endp

.proc	inc_stage
	inc stageno+2	;number form
	lda stageno+2
	cmp #10
	bne stage_increment_done
	mva #0 stageno+2
	inc stageno+1
	lda stageno+1
	cmp #10
	bne stage_increment_done
	mva #0 stageno+1
	inc stageno

stage_increment_done
	;write on screen
	lda #0
	write_stage
	rts
.endp

.proc	configure_tile_pool
	lda stageno+1
	asl @
	sta tile.stage_tens
	asl @
	asl @
	add tile.stage_tens
	add stageno+2
	sta tile.stage_level

	ldx #0
base_pool
	txa
	sta tile.type_pool,x
	inx
	cpx #8
	bne base_pool
	stx tile.maxtype

	lda title_g2f.joy_control.item+1
	cmp #1
	beq normal_mode
	cmp #2
	beq hard_mode
	rts

normal_mode
	ldx tile.maxtype
	mva #8 tile.type_pool,x
	inx
	mva #9 tile.type_pool,x
	inx
	stx tile.maxtype
	rts

hard_mode
	lda tile.stage_level
	a_lt #10 hard_stage20
	ldx tile.maxtype
	mva #10 tile.type_pool,x
	inx
	mva #11 tile.type_pool,x
	inx
	stx tile.maxtype

hard_stage20
	lda tile.stage_level
	a_lt #20 hard_stage25
	ldx tile.maxtype
	mva #12 tile.type_pool,x
	inx
	mva #13 tile.type_pool,x
	inx
	mva #14 tile.type_pool,x
	inx
	stx tile.maxtype

hard_stage25
	lda tile.stage_level
	a_lt #25 hard_stage40
	ldx tile.maxtype
	mva #15 tile.type_pool,x
	inx
	stx tile.maxtype

hard_stage40
	lda tile.stage_level
	a_lt #40 pool_ready
	ldx tile.maxtype
	mva #16 tile.type_pool,x
	inx
	mva #17 tile.type_pool,x
	inx
	mva #18 tile.type_pool,x
	inx
	mva #19 tile.type_pool,x
	inx
	mva #8 tile.type_pool,x
	inx
	mva #9 tile.type_pool,x
	inx
	stx tile.maxtype

pool_ready
	rts
.endp

.proc	configure_gravity
	lda title_g2f.joy_control.item+1
	cmp #1
	beq gravity_normal
	cmp #2
	beq gravity_hard
	mva #C_GRAVITY_EASY_START gravtick
	mva #C_GRAVITY_EASY_STEP gravity_step
	mva #C_GRAVITY_EASY_FLOOR gravity_floor
	jmp gravity_count_stages

gravity_normal
	mva #C_GRAVITY_NORMAL_START gravtick
	mva #C_GRAVITY_NORMAL_STEP gravity_step
	mva #C_GRAVITY_NORMAL_FLOOR gravity_floor
	jmp gravity_count_stages

gravity_hard
	mva #C_GRAVITY_HARD_START gravtick
	mva #C_GRAVITY_HARD_STEP gravity_step
	mva #C_GRAVITY_HARD_FLOOR gravity_floor

gravity_count_stages
	lda tile.stage_level
	ldx #0
gravity_count_loop
	a_lt #C_GRAVITY_STAGE_INTERVAL gravity_apply
	sub #C_GRAVITY_STAGE_INTERVAL
	inx
	jmp gravity_count_loop

gravity_apply
	cpx #0
	beq gravity_done
gravity_ramp_loop
	lda gravity_floor
	add gravity_step
	sta gravity_limit
	lda gravtick
	a_lt gravity_limit gravity_clamp
	sub gravity_step
	sta gravtick
	jmp gravity_next_step
gravity_clamp
	mva gravity_floor gravtick
gravity_next_step
	dex
	bne gravity_ramp_loop
gravity_done
	rts

gravity_step	dta 0
gravity_floor	dta 0
gravity_limit	dta 0
.endp

.macro	add_score_megabomb ;just +1
	inc add_score.megabomb
	add_score	
.endm

;uses A,X
.proc	add_score
	lda #0
	ldx #5
@	sta bonus,x
	dex
	bpl @-
	
	lda megabomb
	beq @+
	mva #1 bonus+5	;1 (for megabomb masked as -1)
	mva #0 megabomb	;reset megabomb flag
	jmp addition	
@	lda count_full_lines.count
	a_lt #3 x0	;0
	cmp #3
	bne @+
	mva #2 bonus+5	;2
	jmp addition
@	cmp #4
	bne @+
	sta bonus+5	;4
	jmp addition
@	cmp #5
	bne @+
	mva #1 bonus+4 	;10
	jmp addition
@	cmp #6
	bne @+
	mva #4 bonus+4 	;40
	jmp addition
@	a_ge #15 @+
	sub #6
	sta bonus+3	;100 - 900
	jmp addition
@	mva #9 bonus+3	;999
	sta bonus+4
	sta bonus+5
	jmp addition
x0	rts

addition
	ldx #5
@	lda bonus,x
	add score,x
	beq x0	;space+0 = done
	a_ge #"0"* x1	;its a number+number
	ora #$90		;make it number (it was space+number)
x2	sta score,x
	dex
	bpl @- 
	rts
	
x1	a_ge #"9"*+1 @+	;needs shifting
	jmp x2
@	cpx #0
	beq score_max
	inc score-1,x
	sub #10
	a_ge #"9"*+1 @-
	jmp x2

score_max
	ldx #5
	lda #"9"*
@	sta score,x
	dex
	bpl @-
	rts

bonus	dta 0,0,0,0,0,0
megabomb	dta 0
.endp

.proc	dec_score
	ldx #5
	
@	lda score,x
	cmp #"0"*
	bne x1
	dex
	bpl @-
	
x1	cmp #0
	beq gameover
	dec score,x
	lda score,x
	cmp #"0"*
	bne x2 ;fill with 9s to right
	lda score-1,x
	bne x0
	sta score,x
	jmp x2
x0	rts

x2	lda #"9"*
@	inx
	cpx #6
	beq x0
	sta score,x
	bne @- ;jmp @-
	dta 2	;cannot happen
/*	
	
x2	dec score,x
	lda score,x
	a_lt #"0"* x1
	rts
	
x1	dex
	lda score,x
	cmp #"0"*
	beq gameover
	mva #"9"* score+1,x
	dec gravtick ;speed up gravity
	dec gravtick
	dec gravtick
	jmp x2
*/	
gameover	mva #"0"* score+5
	mva #1 gover
	rts	
.endp

.proc	add_gscore
	ldx #5
x4	lda score,x
	cmp #" "*
	bne x5
	lda #0
x5	and #$0f
	add gscore,x
	and #$3f
	a_ge #$1a x1
	ora #$90
	sta gscore,x
	dex
x2	cpx #$ff
	bne x4
	
	;mask leading zeros
x6	inx
	lda gscore,x
	cmp #"0"*
	bne x0
	mva #" "* gscore,x
	jmp x6
	
x0	rts
	
x1	sub #10
	cpx #0
	beq grand_score_max
	ora #$90
	sta gscore,x
	dex
	lda gscore,x
	cmp #" "*
	bne x3
	mva #"0"* gscore,x
x3	inc gscore,x
	jmp x2

grand_score_max
	ldx #5
	lda #"9"*
@	sta gscore,x
	dex
	bpl @-
	rts
.endp

.proc	switch_vram
	lda gdvrptr+1	;gamedl vram pointer - hi
	eor #$04
	sta gdvrptr+1
	rts
.endp

.proc	copy_vram
	ldx #0
@
:4	mva vram+:1*$100,x vram2+:1*$100,x
	inx
	bne @-
	rts
.endp

.proc	copy_vram2
	ldx #0
@
:4	mva vram2+:1*$100,x vram+:1*$100,x
	inx
	bne @-
	rts
.endp

;flood fill
.proc	segmentation
	copy_vram

	;starting point - running on vram copy (vram2)
	ldx #0
	mwa #vram2+C_TOP_LINE w1
	mva #"1" tag
	ldy #0
	;search for first filled byte
x2	ldy #9
x1	lda (w1),y
	cmp #C_CHARBRICK
	beq found
	cmp #C_CHARBOMB
	beq found
	a_in #C_CHARMEGA #C_CHARMEGA+3 found
	dey
	bpl x1
	add16 #32 w1
	inx
	cpx #C_LINES+1
	bne x2
	
	;wait_for_start ;debug
	rts
	
found	stx last_y
	sty last_x
	mwa w1 w1_store
	mva #0 ffindex
	
	;begin tracing
	tag_it
	mva #0 tagcount
traceloop	
	;left
l2	dey
	bmi l1
	tag_it
	cmp tag
	beq l2
		
l1	iny
	;down
d2	add16 #32 w1
	inx
	cpx #C_LINES+1
	beq d1
	tag_it
	cmp tag
	beq d2
		
d1	sub16 #32 w1
	dex
	;right
r2	iny
	y_ge #10 r1
	tag_it
	cmp tag
	beq r2
r1	dey
	;up
u2	sub16 #32 w1
	dex
	bmi u1
	tag_it
	cmp tag
	beq u2	
u1	add16 #32 w1
	inx
	
	;go to previous direction change and continue
	dec ffindex
	lda ffindex
	cmp #$ff
	beq nextsegment
	
	ldx ffindex
	mva w1lbuf,x w1
	mva w1hbuf,x w1+1
	lda ybuf,x
	tay
	lda xbuf,x
	tax
	jmp traceloop
	
nextsegment
	inc tag
	mwa w1_store w1
	ldx last_y
	ldy last_x
	jmp x1

	
.proc	add_to_ffbuffer
	stx fftmp
	
	ldx ffindex
	mva w1 w1lbuf,x
	mva w1+1 w1hbuf,x
	mva fftmp xbuf,x
	tya
	sta ybuf,x
	inc ffindex
	
	ldx fftmp
	rts
.endp
	
;returns A=tag if tagged
.proc	tag_it
	lda (w1),y
	cmp #C_CHAREMPTY
	bne x1
	rts
	
x1	cmp tag
	bne x2
	lda #0
	rts
	
x2	mva tag (w1),y
	inc tagcount
	add_to_ffbuffer
	rts
.endp

last_x	dta 0
last_y	dta 0
w1_store	dta 0,0
/*
w1lbuf	
:256	dta 0
w1hbuf	
:256	dta 0
xbuf	
:256	dta 0
ybuf
:256	dta 0*/
ffindex	dta 0
.endp

.proc	wait_for_start
	lda #6
@	cmp consol
	bne @-
@	cmp consol
	beq @-
	rts
.endp

;return in Z-flag
.proc	count_if_more_than_10_blocks
	mwa #vram+C_BOTTOM_LINE w1
	ldx #0	;number of blocks in playfield
x6	ldy #9
	mva #0 empties
@	lda (w1),y
	cmp #C_CHAREMPTY
	beq x3
	inx
	x_ge #10 x1	;>= 10
	jmp x2
x3	inc empties
x2	dey
	bpl @-
	sub16 #32 w1
	lda empties
	cmp #10
	beq x4		;there is no more blocks above so finish
	jmp x6
	
x1	lda #0
	rts
x4	lda #$ff
	rts
	
empties	dta 0	;how many empty blocks are in the current line
.endp

;moves down each segment that does not touch bottom line
;returns number of bricks that fell in A
.proc	sticky_gravity
	mva #0 ztmp ;counter of falling bricks
	/*
	mwa #vram2+(2+21)*32+5 w2	;bottom line
	ldy #9
x2	lda (w2),y
	cmp #C_CHAREMPTY
	beq x1
	delete_current_segment
x1	dey
	bpl x2*/
	ground_bottom_line
	ground_touching_ground	
	
	;all segments touching bottom line are grounded = $ff
	;only falling segments remained, so move them down	
	mwa #vram2+C_BOTTOM_LINE-32 w2	;bottom line-1
	mwa #vram+C_BOTTOM_LINE-32 w1
	ldx #C_LINES-1	;lines
x5	ldy #9
x4	lda (w2),y
	cmp #C_CHAREMPTY
	beq x3
	cmp #C_CHARGROUNDED
	beq x3
	mva (w1),y fftmp
	mva (w2),y fftmp_seg
	tya
	ora #32
	tay
	mva fftmp (w1),y
	mva fftmp_seg (w2),y
	tya
	and #$0f
	tay
	mva #C_CHAREMPTY (w1),y
	sta (w2),y
	inc ztmp
	
x3	dey
	bpl x4
	sub16 #32 w1
	sub16 #32 w2
	dex
	bpl x5
	lda ztmp	
	rts

;uses A,Y
.proc	ground_touching_ground
	mwa #vram2+C_BOTTOM_LINE-32 ptr1 ;1 above bottom line
	mva #20 lines
x2	ldy #9
x1	jsr load_vram2_y
	cmp #C_CHAREMPTY
	beq @+
	cmp #C_CHARGROUNDED
	beq @+
	sta current_segment
	sty ystore
	tya
	ora #32
	tay
	jsr load_vram2_y
	ldy ystore
	cmp #C_CHARGROUNDED
	bne @+
	
	lda current_segment	;ground current segment if it touches ground
	ground_current_segment
	;ldy ystore ;previous routine does not change Y
	
@	dey
	bpl x1
	sub16 #32 ptr1
	dec lines
	bpl x2
	rts

load_vram2_y
	lda vram2+C_BOTTOM_LINE-32,y
ptr1	equ *-2
	rts

lines	dta 0
ystore	dta 0
current_segment	dta 0
.endp

;uses A,Y
.proc	ground_bottom_line
	ldy #9
x1	lda vram2+C_BOTTOM_LINE,y
	cmp #C_CHAREMPTY
	beq @+
	cmp #C_CHARGROUNDED
	beq @+
	ground_current_segment
@	dey
	bpl x1
	rts
.endp

;uses A,X
.proc	ground_current_segment
	sta tag
	mva #20 lines
	mwa #vram2+C_BOTTOM_LINE ptr1
x2	ldx #9
x1	lda vram2+C_BOTTOM_LINE,x
ptr1	equ *-2
	cmp tag
	bne @+
	mwa ptr1 ptr2
	lda #C_CHARGROUNDED
	sta vram2+C_BOTTOM_LINE,x
ptr2	equ *-2
@	dex
	bpl x1
	sub16 #32 ptr1
	dec lines
	bpl x2
	rts
lines	dta 0
.endp
.endp

.proc	fill_playfield
	mwa #vram+C_TOP_LINE w1
	ldx #C_LINES
x2	ldy #9
	lda #C_CHARBRICK
character	equ *-1	
x1	sta (w1),y
	dey
	bpl x1
	
	pause 2
	
	add16 #32 w1
	dex
	bpl x2
	rts
.endp	

.proc	next_stage
	lda title_g2f.joy_control.training_mode
	beq full_set_limit
	lda stageno
	cmp #2
	bne next_stage_ready
	lda stageno+1
	cmp #9
	bne next_stage_ready
	lda stageno+2
	cmp #9
	beq winner
	jmp next_stage_ready

full_set_limit
	lda stageno+1
	cmp #9
	bne next_stage_ready
	lda stageno+2
	cmp #9
	beq winner

next_stage_ready
	mva #debug_no_music player.msx_enabled
	mva #15 player.next_song	;start level done music
	pause 0
	mva #0 player.song_finished
	mva #":" fill_playfield.character
	fill_playfield
	clear_next_window
	inc_stage
	configure_tile_pool
	configure_gravity
	add_gscore
	reset_score
	;mva #C_CHAREMPTY fill_playfield.character
	;fill_playfield
	load_stage
	init_tile_buffer
	jsr next_tile.first
	mva #0 player.next_song	;restart ingame music
	pause 0
	mva #0 player.song_finished
	form_megabomb
	pause 10
	next_tile
	
	rts
winner	mva #debug_no_music player.msx_enabled
	mva #20 player.next_song
	pause 0
	mva #0 player.song_finished
	mva #C_CHARDETONATION fill_playfield.character
	fill_playfield
	add_gscore
	reset_score
	
	mva #3 lines
	
	mwa #vram+11*32+6 w1
	ldx #7
x4	ldy #7
x3	mva text,x (w1),y
	dex
	dey
	bpl x3
	add16 #32 w1
	txa
	add #8+8
	tax
	dec lines
	bne x4
	
	mva #1 gwin
	ift debug_winner == 0
	save_training_stage
	save_title_score
	eif
	winner_fireworks
	rts
lines	dta 3	
text	dta d"        "
	dta d" WINNER "
	dta d"        "
.endp	

.proc	winner_fireworks
	mva #0 winner_fireworks_exit_flag
winner_fireworks_wait_start_release
	getkeypressed
	cmp #27
	beq winner_fireworks_start_exit
	lda trig0
	beq winner_fireworks_wait_start_release
winner_fireworks_loop
	winner_firework_random
	lda winner_fireworks_exit_flag
	bne winner_fireworks_done
	winner_firework_random
	lda winner_fireworks_exit_flag
	bne winner_fireworks_done
	winner_firework_random
	lda winner_fireworks_exit_flag
	bne winner_fireworks_done
	winner_firework_random
	lda winner_fireworks_exit_flag
	beq winner_fireworks_loop
winner_fireworks_done
	rts
winner_fireworks_start_exit
	lda trig0
	beq winner_fireworks_start_exit
	mva #1 winner_fireworks_exit_flag
	rts
.endp

.proc	winner_firework_random
winner_firework_random_column
	lda random
	and #$07
	a_ge #6 winner_firework_random_column
	sta winner_firework_column

winner_firework_random_row
	lda random
	and #$0f
	a_ge #12 winner_firework_random_row
	a_lt #7 winner_firework_random_top
	sub #7
	add #14
winner_firework_random_top
	sta winner_firework_row

	mwa #vram+C_TOP_LINE w1
	ldx winner_firework_row
	beq winner_firework_random_column_offset
winner_firework_random_row_offset
	add16 #32 w1
	dex
	bne winner_firework_random_row_offset
winner_firework_random_column_offset
	add16 winner_firework_column w1
	winner_firework
	rts

winner_firework_column	dta 0
winner_firework_row	dta 0
.endp

.proc	winner_fireworks_check
	getkeypressed
	cmp #27
	beq winner_fireworks_exit
	lda trig0
	beq winner_fireworks_wait_fire_release
	rts
winner_fireworks_wait_fire_release
	lda trig0
	beq winner_fireworks_wait_fire_release
winner_fireworks_exit
	lda trig0
	beq winner_fireworks_exit
	mva #1 winner_fireworks_exit_flag
	rts
.endp

.proc	winner_firework
	mwa w1 winner_firework_origin

	wait_vcount_lt #$78
	mwa winner_firework_origin w1
	mwa #winner_firework_spark w2
	winner_draw_firework_frame
	mva #3 winner_firework_delay_count
	winner_firework_delay
	lda winner_fireworks_exit_flag
	bne winner_firework_done

	wait_vcount_lt #$78
	mwa winner_firework_origin w1
	mwa #winner_firework_plus w2
	winner_draw_firework_frame
	mva #3 winner_firework_delay_count
	winner_firework_delay
	lda winner_fireworks_exit_flag
	bne winner_firework_done

	wait_vcount_lt #$78
	mwa winner_firework_origin w1
	mwa #winner_firework_burst w2
	winner_draw_firework_frame
	mva #3 winner_firework_delay_count
	winner_firework_delay
	lda winner_fireworks_exit_flag
	bne winner_firework_done

	wait_vcount_lt #$78
	mwa winner_firework_origin w1
	mwa #winner_firework_clear w2
	winner_draw_firework_frame
	mva #2 winner_firework_delay_count
	winner_firework_delay
winner_firework_done
	rts

winner_firework_origin	dta 0,0
.endp

.proc	winner_firework_delay
	lda 20
	sta winner_firework_delay_last_frame
	mva winner_firework_delay_count winner_firework_delay_remaining
winner_firework_delay_loop
	winner_fireworks_check
	lda winner_fireworks_exit_flag
	bne winner_firework_delay_done
	lda 20
	cmp winner_firework_delay_last_frame
	beq winner_firework_delay_loop
	sta winner_firework_delay_last_frame
	dec winner_firework_delay_remaining
	bne winner_firework_delay_loop
	rts
winner_firework_delay_done
	rts
.endp

winner_firework_delay_count	dta 0
winner_firework_delay_remaining	dta 0
winner_firework_delay_last_frame	dta 0
winner_fireworks_exit_flag	dta 0

.proc	winner_draw_firework_frame
	ldx #5
firework_frame_row
	ldy #0
firework_frame_column
	lda (w2),y
	beq firework_frame_column_clear
	sta (w1),y
	jmp firework_frame_column_next
firework_frame_column_clear
	mva #C_CHARDETONATION (w1),y
firework_frame_column_next
	iny
	cpy #5
	bne firework_frame_column
	add16 #5 w2
	add16 #32 w1
	dex
	bne firework_frame_row
	rts
.endp

winner_firework_spark
	dta d"     "
	dta d"     "
	dta d"  [  "
	dta d"     "
	dta d"     "
winner_firework_plus
	dta d"  ]  "
	dta d" ][] "
	dta d"][][]"
	dta d" ][] "
	dta d"  ]  "
winner_firework_burst
	dta d"] ] ]"
	dta d" ]]] "
	dta d"]][]]"
	dta d" ]]] "
	dta d"] ] ]"
winner_firework_clear
	dta d"     "
	dta d"     "
	dta d"     "
	dta d"     "
	dta d"     "

;load stage based on stageno
.proc	load_stage
	lda stageno+2
	beq load_ten_stages
	lda force_unpack
	beq justpick

load_ten_stages
	mva #0 force_unpack
	;do the actual loading
	lda stageno
	asl @
	sta dble
	asl @
	asl @
	add dble:#$00
	add stageno+1
	asl @
	tax
	mwa stagetenpointers,x unzx7.ZX7_INPUT
	mwa #tenstage unzx7.ZX7_OUTPUT
	unzx7
	;10 stages unpacked
justpick		
	lda stageno+2
	asl @
	tax
	mwa #vram+C_TOP_LINE w1
	mwa stages,x w2
	
	ldx #2	;empty first two lines (above stage data)
@	ldy #9
	lda #C_CHAREMPTY
@	sta (w1),y
	dey
	bpl @-
	add16 #32 w1
	dex
	bne @-1
		
	ldx #22	;lines of stage data
x2	ldy #9
	
x1	lda (w2),y
	;beq x4	;mask #0 as #C_CHAREMPTY
x5	sta (w1),y
	dey
	bpl x1
	
	add16 #32 w1
	add16 #10 w2
	
	lda noanim	;do not animate if noanim set
	bne x3
	
	pause 2
	
x3	dex
	bne x2
	rts
	
;x4	lda #C_CHAREMPTY
;	jmp x5
	
noanim	dta 0
force_unpack	dta 0
stages	
:10	dta a(tenstage+:1*220)
.endp
	
.proc	game_over
	;set tune
	mva #debug_no_music player.msx_enabled
	mva #20 player.next_song
	pause 0
	mva #0 player.song_finished

	mva #C_CHARBRICK fill_playfield.character
	fill_playfield
	
	mva #4 lines
	
	mwa #vram+11*32+7 w1
	ldx #5
x4	ldy #5
x3	mva text,x (w1),y
	dex
	dey
	bpl x3
	add16 #32 w1
	txa
	add #6+6
	tax
	dec lines
	bne x4

	ldx #9
game_over_continue_text
	lda continue_text,x
	sta vram+32*17+5,x
	lda #$00
	sta vram+32*16+5,x
	sta vram+32*18+5,x
	sta vram+32*19+5,x
	dex
	bpl game_over_continue_text
	mva #9 seconds_left
	mva #0 frame_count
	sta countdown_stopped
	lda porta
	and #$0f
	sta game_over_stick_prev

game_over_wait_release
	lda trig0
	beq game_over_wait_release
	lda 20
	sta last_frame

game_over_wait
	lda trig0
	bne game_over_check_input
	lda countdown_stopped
	jne game_over_expired
	jmp game_over_continue
game_over_check_input
	getkeypressed
	cmp #27
	beq game_over_escape
	cmp #$ff
	beq game_over_stick_check
	lda countdown_stopped
	bne game_over_stick_check
	jsr game_over_decrement
	jcs game_over_expired

game_over_stick_check
	lda porta
	and #$0f
	cmp game_over_stick_prev
	beq game_over_time_check
	sta game_over_stick_prev
	cmp #$0f
	beq game_over_time_check
	lda countdown_stopped
	bne game_over_time_check
	jsr game_over_decrement
	jcs game_over_expired

game_over_time_check
	lda countdown_stopped
	bne game_over_wait
	lda 20
	cmp last_frame
	beq game_over_wait
	sta last_frame
	inc frame_count
	lda ntsc
	beq game_over_pal
	lda frame_count
	cmp #60
	bne game_over_wait
	jmp game_over_second
game_over_pal
	lda frame_count
	cmp #50
	bne game_over_wait

game_over_second
	mva #0 frame_count
	jsr game_over_decrement
	jcs game_over_expired
	jmp game_over_wait

game_over_escape
	lda countdown_stopped
	jne game_over_expired
	mva #1 countdown_stopped
	mva #0 seconds_left
	jmp game_over_expired

game_over_decrement
	dec seconds_left
	lda seconds_left
	bmi game_over_count_expired
	add #1
	adc #"0"*
	sta vram+32*18+9
	clc
	rts
game_over_count_expired
	sec
	rts

game_over_expired
	jsr game_over_hide_continue
	save_training_stage
	save_title_score
	trigger_push_release
	rts

game_over_hide_continue
	ldx #9
@	lda #C_CHARBRICK
:5	sta vram+32*15+5+#*32,x
	dex
	bpl @-
	rts

game_over_continue
	lda trig0
	beq game_over_continue
	subtract_continue_penalty
	reset_score
	ldx #9
@
	lda m100,x
	sta vram+32*18+5,x
	lda #$00
	sta vram+32*17+5,x
	dex
	bpl @-
	pause 20
	
	mva #debug_no_music player.msx_enabled
	mva #0 player.next_song	;restart ingame music
	pause 0
	mva #0 player.song_finished
	
	mva #0 load_stage.noanim ;do the animation
	load_stage
	init_tile_buffer
	jsr next_tile.first
	
	form_megabomb
	pause 10
	next_tile
	mva #0 gover
	mva #1 leveldone
	rts

lines	dta 4	
text	dta d"      "
	dta d" GAME "
	dta d" OVER "
	dta d"      "
continue_text	dta d"CONTINUE ?"
m100		dta d"   -100   "
seconds_left	dta 0
frame_count	dta 0
last_frame	dta 0
countdown_stopped	dta 0
game_over_stick_prev	dta $0f
.endp

.proc	subtract_continue_penalty
	lda gscore
	and #$0f
	bne subtract_hundreds
	lda gscore+1
	and #$0f
	bne subtract_hundreds
	lda gscore+2
	and #$0f
	bne subtract_hundreds
	lda gscore+3
	and #$0f
	a_ge #1 subtract_hundreds

	ldx #5
	lda #"0"*
subtract_clear_score
	sta gscore,x
	dex
	bpl subtract_clear_score
	jmp subtract_penalty_done

subtract_hundreds
	lda gscore+3
	and #$0f
	a_ge #1 subtract_without_borrow
	sub #1
	add #10
	ora #$90
	sta gscore+3
	ldx #2
subtract_borrow
	lda gscore,x
	and #$0f
	beq subtract_borrow_zero
	sub #1
	ora #$90
	sta gscore,x
	jmp subtract_penalty_done
subtract_borrow_zero
	mva #"9"* gscore,x
	dex
	bpl subtract_borrow
	jmp subtract_penalty_done

subtract_without_borrow
	sub #1
	ora #$90
	sta gscore+3

subtract_penalty_done
	rewrite_grand_score
	rts
.endp

.proc	rewrite_grand_score
	mva #0 started
	ldx #0
rewrite_score_digit
	lda gscore,x
	and #$0f
	sta digit
	bne write_score_digit
	lda started
	bne write_score_digit
	cpx #5
	beq write_score_digit
	mva #" "* gscore,x
	jmp next_score_digit
write_score_digit
	mva #1 started
	lda digit
	ora #$90
	sta gscore,x
next_score_digit
	inx
	cpx #6
	bne rewrite_score_digit
	rts
started	dta 0
digit	dta 0
.endp

;sets leveldone=0 if level is done (bottom line empty)
.proc	check_level_done
	ldx #9
x1	lda vram+C_BOTTOM_LINE,x
	cmp #C_CHAREMPTY
	bne x0
	dex
	bpl x1
	lda #0
x0	sta leveldone
	rts
.endp


stagetenpointers
:10	dta a(szx7_0:1)
:10	dta a(szx7_1:1)
:10	dta a(szx7_2:1)

;***********************************
;****    lzss player routine    ****
;***********************************
; 18-stream LZSS player (stereo, two POKEYs). Decoder and output from
; cmc2lzss players/lz16/player18.asm:
;   streams 0..8   -> POKEY 1 ($D200..$D208)
;   streams 9..17  -> POKEY 2 ($D210..$D218)
;   stream 18      -> STIMER reset of both POKEYs (PHASE = 1)
;
; Songs come from the songs table: start, end and next-song index (5 bytes per entry).
; Each song is a 3-byte skip header, followed by
; the initial values and the LZSS stream (starts at song+3).
; msx.buffers = 256*NCH bytes, page aligned.
.local	player
; UPD = updates per VBI: 2 for double-mode CMS (default), 1 for one row per frame.
UPD = 2

; Sound effects (cmc2lzss players/lz16/sfx.asm): one effect at a time on channel SFX_CH of the
; POKEYs in SFX_POKEY. sfx_step (once per frame, before the first update) takes the next AUDF/AUDC
; of the effect; output_regs puts them in place of the music values of that channel just before
; the write (saved in sfx_sv and put back after it), so each register is written once per update.
;   sfx_start  X = effect number (index into sfxs). Replaces an effect that is playing.
;   sfx_stop   stops the effect; the music gets the channel back.
; Data: msx.sfxf / msx.sfxc (one value per frame, each effect ends with $ff), offsets in sfxs.
SFX_CH    = 4		;channel 1..4 used by the effects
SFX_POKEY = 3		;1 = base POKEY, 2 = stereo POKEY, 3 = both
SFX_REG   = (SFX_CH-1)*2	;register index of the channel's AUDF (AUDC = SFX_REG+1)

; decoder state (per stream arrays are NCH bytes, kept out of zero page)
/*chn_copy	.ds NCH
chn_pos		.ds NCH
skip_flag	.ds NCH
stereobuf	.ds NCH		;values written to the POKEY registers, index = register offset
cur_pos		.ds 1
bit_data	.ds 1
upd_cnt		.ds 1
hbyte		.ds 1
bitcount	.ds 1
hch		.ds 1
sfx_pos		.ds 1
*/
stereobuf	.ds NCH

POKEY = $D200
.proc	init
	mva #$03 skctl
	sta skctl+$10
	player.sfx_stop
	player.silence
	rts
.endp

sfx_enabled	dta debug_no_sfx ;0	;flag that is actually controlling the lzss playback
msx_enabled	dta debug_no_music ;nonzero pauses music decoding/output
game_music_enabled	dta 1-debug_no_music ;SELECT setting; retained between games
current_song	dta 0

;A != 0 defers the initial POKEY write until the first play_frame call
/*.proc	set_silent_init
	cmp #0
	bne setbit
	mva #0 silent_init
	mva #{jsr $ffff} init_song.pbitsta	;enable POKEY output at init
	rts	
setbit	mva #1 silent_init
	mva #{bit $ffff} init_song.pbitsta	;disable POKEY output at init (silent)
	rts
.endp*/

.proc	init_song
	; here initializes song pointer: x=song_number*5 (index into songs)
	mwa songs,x get_byte.song_ptr
	mva songs+2,x play_frame.song_end_lo
	mva songs+3,x play_frame.song_end_hi
	mva songs+4,x next_song
	stx current_song
	cpx #0
	beq set_game_music_state
	cpx #5
	beq set_game_music_state
	mva #debug_no_music msx_enabled
	jmp game_music_state_set
set_game_music_state
	lda game_music_enabled
	bne game_music_on
	mva #1 msx_enabled
	player.silence
	jmp game_music_state_set
game_music_on
	mva #debug_no_music msx_enabled
game_music_state_set
	cpx #15
	bne enable_sfx_by_setting
	mva #1 sfx_enabled
	mva #0 sfx_act
	sta sfx_on
	jmp sfx_setting_done
enable_sfx_by_setting
	mva #debug_no_sfx sfx_enabled
sfx_setting_done

	; Skip flags: 3 header bytes (read with get_byte). bit k -> channel NCH-1-k, LSB first
	lda #0
	sta skip_flag		; channel 0 never has a flag
	lda #NCH-1
	sta hch
hdr_byte
	jsr get_byte
	sta hbyte
	lda #8
	sta bitcount
hdr_bit
	lsr hbyte		; C = next flag
	lda #0
	adc #0			; A = C
	ldx hch
	sta skip_flag,x
	dec hch
	beq hdr_done		; channel 0 never has a flag
	dec bitcount
	bne hdr_bit
	jmp hdr_byte
hdr_done

	; Initial values, channels NCH-1..0. Each one goes to stereobuf and to history slot 255
	lda #0
	sta bptr
	lda #>msx.buffers
	sta bptr+1
	ldx #NCH-1
init_ch
	jsr get_byte
	sta stereobuf,x
	ldy #255
	sta (bptr),y
	lda #0
	sta chn_copy,x
	sta chn_pos,x
	inc bptr+1
	dex
	bpl init_ch

	lda #0
	sta cur_pos
	lda #1
	sta bit_data		;super important init value

pbitsta	jsr output_regs		;set_silent_init patches this opcode (jsr / bit)
	mva #1 song_finished
	rts
.endp

.proc	silence
	ldx #8
	lda #0
@	sta audf1,x
	sta audf1+$10,x	;stereo
	dex
	bpl @-
	rts
.endp

	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	; Write stereobuf to the two POKEYs. While an effect plays, its AUDF/AUDC replace the music
	; values of channel SFX_CH first (saved, and put back after the write).
	;
.proc	output_regs
	lda msx_enabled
	bne or_sfx_only
	lda sfx_on
	beq or_write
	.if SFX_POKEY & 1
	mva stereobuf+SFX_REG sfx_sv
	mva stereobuf+SFX_REG+1 sfx_sv+1
	mva sfx_f stereobuf+SFX_REG
	mva sfx_c stereobuf+SFX_REG+1
	.endif
	.if SFX_POKEY & 2
	mva stereobuf+9+SFX_REG sfx_sv+2
	mva stereobuf+9+SFX_REG+1 sfx_sv+3
	mva sfx_f stereobuf+9+SFX_REG
	mva sfx_c stereobuf+9+SFX_REG+1
	.endif
or_write
	ldx #8
@	mva stereobuf,x audf1,x		;$D200..$D208
	mva stereobuf+9,x audf1+$10,x		;$D210..$D218
	dex
	bpl @-

	lda sfx_on
	beq or_music
	.if SFX_POKEY & 1
	mva sfx_sv stereobuf+SFX_REG
	mva sfx_sv+1 stereobuf+SFX_REG+1
	.endif
	.if SFX_POKEY & 2
	mva sfx_sv+2 stereobuf+9+SFX_REG
	mva sfx_sv+3 stereobuf+9+SFX_REG+1
	.endif
or_music

	.if PHASE
	; STIMER reset of both chips, back to back: both dividers restart in phase
	lda stereobuf+18
	beq no_reset
	sta audf1+9
	sta audf1+$19
no_reset
	.endif
	rts
or_sfx_only
	output_sfx_only
	rts
.endp

.proc	output_sfx_only
	lda sfx_on
	beq sfx_silence
	.if SFX_POKEY & 1
	mva sfx_f audf1+SFX_REG
	mva sfx_c audf1+SFX_REG+1
	.endif
	.if SFX_POKEY & 2
	mva sfx_f audf1+$10+SFX_REG
	mva sfx_c audf1+$10+SFX_REG+1
	.endif
	rts
sfx_silence
	.if SFX_POKEY & 1
	mva #0 audf1+SFX_REG+1
	.endif
	.if SFX_POKEY & 2
	mva #0 audf1+$10+SFX_REG+1
	.endif
	rts
.endp

	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	; Decode one row of all streams and write the POKEYs
	;
song_finished	dta 0
next_song		dta 0

.proc	decode_update
	
	lda song_finished
	bne @+
	ldx next_song         ; part ended: start the next one (may be itself)
	jmp init_song	;JMP (no decoding)
@

	lda #>msx.buffers
	sta bptr+1
	ldx #NCH-1

chn_loop
	lda skip_flag,x
	bne skip_chn		; constant stream: stereobuf keeps its value

	lda chn_copy,x
	bne do_copy_byte	; still copying a match

	; Decode a new literal/match
	lsr bit_data		; next flag bit
	bne got_bit
	jsr get_byte		; flag byte exhausted, refill
	ror			; carry (sentinel) in, flag bit out
	sta bit_data
got_bit
	jsr get_byte		; literal value, or match offset
	bcs store		; C=1: literal

	sta chn_pos,x		; match offset
	jsr get_byte
	sta chn_copy,x		; match length (1..256, 0 = 256)

do_copy_byte
	dec chn_copy,x
	inc chn_pos,x
	ldy chn_pos,x
	lda (bptr),y		; copy from history

store
	ldy cur_pos
	sta stereobuf,x
	sta (bptr),y

skip_chn
	inc bptr+1
	dex
	bpl chn_loop

	inc cur_pos
	jsr output_regs
	rts
.endp

	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	; Play one frame of the song
	;
.proc	play_frame
	
	; Keep SFX active while the in-game tune is paused.
	lda msx_enabled
	beq decode_row
	output_sfx_only
	rts
		
decode_row
	jsr decode_update	;one row per call: call play_frame from one DLI per update

	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	; Check the end after each decoded row, as in player18.
	;
	lda get_byte.song_ptr+1
	cmp song_end_hi:#$00
	bne song_continues
	lda get_byte.song_ptr
	cmp song_end_lo:#$00
	bne song_continues
	mva #0 song_finished

song_continues

	rts
.endp


	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	; Sound effects (sfx_pos is in zero page)
	;
sfx_act		dta 0		;1 = an effect is playing
sfx_on		dta 0		;1 = sfx_f/sfx_c are the values for this frame
sfx_f		dta 0		;AUDF of the effect for this frame
sfx_c		dta 0		;AUDC of the effect for this frame
sfx_sv		dta 0,0,0,0	;music AUDF/AUDC replaced during a write (base, stereo)

;X = effect number. Starts it (an effect that is playing is replaced).
.proc	sfx_start
	lda sfxs,x
	sta sfx_pos
	lda #1
	sta sfx_act
	rts
.endp

;Stops the effect; the music gets the channel back.
.proc	sfx_stop
	lda #0
	sta sfx_act
	rts
.endp

;Once per frame, before the first update: next AUDF/AUDC of the effect -> sfx_f, sfx_c, sfx_on.
.proc	sfx_step
	lda sfx_enabled
	bne sfx_off
	lda sfx_act
	beq sfx_off
	ldx sfx_pos
	lda msx.sfxf,x
	cmp #$ff
	beq sfx_done		;end of the effect
	sta sfx_f
	lda msx.sfxc,x
	sta sfx_c
	inc sfx_pos
	lda #1
	sta sfx_on
	rts
sfx_done
	lda #0
	sta sfx_act
sfx_off
	lda #0
	sta sfx_on
	rts
.endp

.proc	get_byte
	lda song_ptr:$ffff
	inc song_ptr
	bne @+
	inc song_ptr+1	
@	rts
.endp

;start address, end address, next song index * 5
songs	dta a(msx.ingame,msx.ingame2),5
	dta a(msx.ingame2,msx.title),5
	dta a(msx.title,msx.leveldone),10
	dta a(msx.leveldone,msx.ko),15
	dta a(msx.ko,msx._end),20
	
sfxs	dta b(-msx.sfxf+msx.boom)		;0 - boom
	dta b(-msx.sfxf+msx.silence)		;1 - silence
	dta b(-msx.sfxf+msx.hitgr)		;2 - hit ground
	dta b(-msx.sfxf+msx.hitw)		;3 - hit wall
	dta b(-msx.sfxf+msx.rota)		;4 - rotation
	dta b(-msx.sfxf+msx.mbomb)		;5 - megbomb creation
	dta b(-msx.sfxf+msx.lin1)		;6 - fullline1
.rept 9,#+2
	dta b(-msx.sfxf+msx.lin:1)
.endr
	
.endl
.local 	msx
ingame	ins 'msx\FIN_s2_0_18.lz16'
ingame2	ins 'msx\FIN_s2_1_18.lz16'
title	ins 'msx\FIN_s1_0_18.lz16'
leveldone	ins 'msx\FIN_s3_0_18.lz16'
ko	ins 'msx\FIN_s0_0_18.lz16'

_end	

sfxf
boom	dta /*$4D,$4D,$4D,$4D,$4D,$4D,$4D,*/$4D,$F0,$F8,$F0,$F0,$F0,$F0,$F0,$F0
	dta $00,$00,$00,$08,$3C,$08,$08,$00,$00,$60,$60,$60,$60,$60,$60,$60
	dta $60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60
	dta $60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60
	dta $60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60,$60
	dta $60,$60,$60,$60,$60,$60,$60
silence	dta $ff
hitgr	dta $F0,$08,$40,$00,$00,$00,$00,$00,$ff
hitw	dta $F0,$08,$10,$00,$00,$00,$00,$00,$ff
rota	dta $5F,$98,$98,$5F,$60,$ff
mbomb	dta $5F,$1B,$21,$60,$ff
	
lin1	dta $BF,$bf,$ff
lin2	dta $AA,$aa,$ff
lin3	dta $98,$98,$ff
lin4	dta $8F,$8f,$ff
lin5 	dta $80,$80,$ff
lin6	dta $71,$71,$ff
lin7	dta $65,$65,$ff
lin8	dta $5F,$5f,$ff
lin9	dta $56,$56,$ff
lin10	dta $4D,$4d,$ff

sfxc	dta /*$C1,$C1,$C1,$C1,$C1,$C1,$C1,*/$C1,$AC,$0B,$AB,$0C,$8C,$8C,$0D,$8D
	dta $0D,$8E,$0E,$8E,$0E,$8E,$8C,$0B,$0A,$09,$08,$08,$08,$08,$07,$06
	dta $05,$05,$05,$05,$05,$05,$04,$04,$04,$04,$04,$04,$04,$04,$04,$04
	dta $04,$04,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$02,$02
	dta $02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$01,$01,$01,$01,$01,$01
;:80	dta $a2	
	dta $01,$01,$01,$01,$01,$01,$00
	dta $ff
	dta $AC,$09,$CD,$85,$84,$02,$01,$00,$ff
	dta $AC,$09,$CD,$85,$84,$02,$01,$00,$ff
	dta $A2,$C4,$C3,$A5,$00,$ff
	dta $AB,$A7,$A3,$00,$ff

:10	dta $Cf,$cf,$ff
.endl



	
	

pcolors	
;:32	dta 0
C_LUM	equ $8
.rept 14,#
	dta :1*$10+C_LUM
	dta [:1+1]*$10+C_LUM
	dta :1*$10+C_LUM
:6	dta [:1+1]*$10+C_LUM
.endr
pcolors_end

	ift debug_tiledemo==1
.proc	tiledemo
	mva #0 prepare_tile.hflip
x2	mva #7 tp
	
	lda #0
	ldx #0
@
:4	sta vram+:1*$100,x
	dex
	bne @-
	
x1	mva tp tile.type
	asl @
	asl @
	sta xpos
	mva #0 ypos
	
	prepare_tile
	;rotate_tile
	draw_current_tile
	dec tp
	bpl x1
	
	pause 25
	
	lda prepare_tile.hflip
	eor #$01
	sta prepare_tile.hflip
	jmp x2
	rts
tp	dta 0
.endp	
	eif
	
	
;Converts a PAL color value in A to its NTSC equivalent.
.proc	getcolor 
pptr	lsr @
	stx ntsccolor
	tax
	lda ntsccolors128,x
	ldx ntsccolor
	rts

.proc	setpal
	mva #{rts} pptr
	rts
.endp
.endp

ntsccolor	dta 0

.proc	ntsc_recolor
	lda ntsc
	beq @+
	getcolor.setpal
	rts
@	ldx #(colorptrtable_end-colorptrtable)/2-1
colorloop	txa
	asl @
	tay
	mwa colorptrtable,y w1
	ldy #1
	lda (w1),y
	getcolor
	sta (w1),y
	dex
	bpl colorloop
	;rainbow colors
	ldy #(pcolors_end-pcolors)-1
@	lda pcolors,y
	getcolor
	sta pcolors,y
	dey
	bne @-
	rts

colorptrtable
:8	dta a(title_g2f.NMI.c:1)
	dta a(title_g2f.DLI.c8),a(title_g2f.DLI.c9)
	
:10	dta a(title_g2f.DLI.c1:1)
:8	dta a(title_g2f.DLI.c2:1)
:10	dta a(title_g2f.DLI.c3:1)
:9	dta a(title_g2f.DLI.c4:1)
	dta a(title_g2f.DLI.cl0-1)
	dta a(title_g2f.DLI.cl1-1)
	dta a(title_g2f.DLI.c50)
:4	dta a(c6:1)
colorptrtable_end

.endp

ntsccolors128	
:8	dta #*2
:8	dta #*2+$20
:8	dta #*2+$30
:8	dta #*2+$40
:8	dta #*2+$50
:8	dta #*2+$60
:8	dta #*2+$70
:8	dta #*2+$80
:8	dta #*2+$90
:8	dta #*2+$a0
:8	dta #*2+$b0
:5	dta #*2+$d0+2
:3	dta #*2+$d0+$a
:4	dta #*2+$e0+2
:4	dta #*2+$e0+8
:4	dta #*2+$12
	dta $e8,$1a,$1c,$1e
:8	dta #*2+$f0
:8	dta #*2+$20

;compressor: https://github.com/antoniovillena/zx7mini
;http://xxl.atari.pl/zx7-decompressor/
.proc	unzx7
	lda #$80
	sta token
copyby	jsr GET_BYTE
	jsr PUT_BYTE
mainlo	jsr getbits
	bcc copyby
	lda #$01
	sta lenL
lenval	jsr getbits
	rol lenL
	bcs _ret	; koniec
	jsr getbits
	bcc lenval
	jsr GET_BYTE
	sta offsL
	lda ZX7_OUTPUT
	clc ; !!!! C=0
	sbc offsL:#$ff
	sta copysrc
	lda ZX7_OUTPUT+1
	sbc #$00
	sta copysrc+1
cop0	lda copysrc:$ffff
	inw copysrc
	jsr PUT_BYTE
	dec lenL
	bne cop0
	jmp mainlo

getbits	asl token	; bez c
	bne _ret
	jsr GET_BYTE
	rol @	; c
	sta token
_ret	rts

;token	dta 0	;moved to zero page
;lenL	dta 0

GET_BYTE	lda ZX7_INPUT:$ffff
	inw ZX7_INPUT
	rts

PUT_BYTE	sta ZX7_OUTPUT:$ffff
	inw ZX7_OUTPUT
	rts
.print "unzx7 length: ",*-unzx7
.endp	

;returns pressed key (code)
.proc	getkeypressed
	ldx #0
	lda #8
	bit skctl
	beq @+
	inx
@	stx shift	
	lsr @
	bit skctl
	bne keynotpressed
keypressed
	lda keystat
	beq readkey
	lda kbcode
	and #$3f	;ignore ctrl+shift
	cmp prevkey
	bne readkey
	lda mode
	beq stillpressed
	bne readkey
	
keynotpressed
	mva #0 keystat
	
stillpressed
	lda #255
	rts
	
readkey	lda #1
	sta keystat
	lda kbcode
	and #$3f	;ignore ctrl+shift
	sta prevkey
	tax
	;stx titlergb.enterpwd_handler.pwdline
	lda keytable,x
	sta keypres
	rts

prevkey	dta 0
mode	dta 0	;0=menu mode (no debounce, no repeat), 1=game mode
shift	dta 0	;0=shift pressed
.endp

.print "code ends at: ",*

	run game

.macro	vcount_wait_for_0
	lda #0
@	cmp vcount
	bne @-
.endm

.macro	wait_vcount_out ' '
	lda vcount
	a_out :1 :2 
	a_lt :1 :3
	cmp :2
	beq _
	jcs :3
_
.endm

.macro	wait_vcount_lt ' '
_	lda vcount
	a_lt :1 _
.endm

.macro	wait_vcount_ge ' '
_	lda vcount
	a_ge :1 _
.endm

.macro	vcount_lt_a ' '
	cmp vcount
	jcc :1
.endm


