; SUPER MARIO ENGINE - NASM, 16-bit real mode .COM   build: nasm -f bin mario.asm -o MARIO.COM
; Run in DOSBox 0.74-3+ (cycles=max). Left/Right move, L-Shift run, Space jump, P pause, Esc title/exit, Up/Down+Enter menu
; Debug keys: F1 time=5, F2 coins=99, F3 Super Mario
; Memory: code+data+stack in one 64KB segment; the 64000-byte frame buffer is a 2nd segment (INT 21h AH=4Ah shrink, AH=48h alloc)
; Fixed point: positions 24-bit (lo word, hi word; whole = hi<<8 | lo>>8), velocities signed 8.8
%macro PSH 1-*
%rep %0
	push %1
%rotate 1
%endrep
%endmacro
%macro CALLP 2-*
%define %%fn %1
%rotate 1
%rep %0-1
	push %1
%rotate 1
%endrep
	call %%fn
%endmacro
%macro POPS 1-*
%rep %0
	pop %1
%rotate 1
%endrep
%endmacro
	cpu 286
	bits 16
	org 100h
SCR_W equ 320
SCR_H equ 200
TILE equ 16
MAP_W equ 60
MAP_H equ 12
MAP_SIZE equ MAP_W*MAP_H
LEVEL_PX equ MAP_W*16
CAM_MAX equ LEVEL_PX-SCR_W
HALF_SCR equ 160
START_X equ 32
GROUND_Y equ 160
POLE_COL equ 55
POLE_X equ POLE_COL*16
POLE_BASE_Y equ 144
MAXX equ LEVEL_PX-16
C_BLACK equ 0
C_SKY equ 1
C_WHITE equ 2
C_RED equ 3
C_DKBROWN equ 4
C_SKIN equ 5
C_BLUE equ 6
C_BRICK equ 7
C_BRICKD equ 8
C_GRASS equ 9
C_DIRT equ 10
C_GOLD equ 11
C_PIPE equ 12
C_PIPEL equ 13
C_PIPED equ 14
C_YELLOW equ 15
C_GREY equ 16
C_QORANGE equ 17
C_TAN equ 18
C_GBROWN equ 19
C_CREAM equ 20
C_SOLIDK equ 21
C_UBROWN equ 22
C_NAVY equ 23
C_ORANGE equ 24
C_DKGREY equ 25
C_CYAN equ 26
C_LTGREEN equ 27
NUM_COLORS equ 28
T_SKY equ 0
T_GROUND equ 1
T_BRICK equ 2
T_QCOIN equ 3
T_QMUSH equ 4
T_EMPTY equ 5
T_PIPETL equ 6
T_PIPETR equ 7
T_PIPEBL equ 8
T_PIPEBR equ 9
T_STAIR equ 10
T_COIN equ 11
T_POLE equ 12
T_POLETOP equ 13
T_CASTLE equ 14
T_BATT equ 15
T_DOOR equ 16
T_DOORB equ 17
K_ESC equ 01h
K_P equ 19h
K_ENTER equ 1Ch
K_LSHIFT equ 2Ah
K_SPACE equ 39h
K_CTRL equ 1Dh
K_Z equ 2Ch
K_X equ 2Dh
K_UP equ 48h
K_LEFT equ 4Bh
K_RIGHT equ 4Dh
K_DOWN equ 50h
K_F1 equ 3Bh
K_F2 equ 3Ch
K_F3 equ 3Dh
ST_TITLE equ 0
ST_PLAYING equ 1
ST_PAUSED equ 2
ST_DYING equ 3
ST_LIFELOST equ 4
ST_WIN equ 5
ST_COMPLETE equ 6
ST_GAMEOVER equ 7
ST_EXIT equ 8
E_TYPE equ 0
E_STATE equ 1
E_XL equ 2
E_XH equ 4
E_YL equ 6
E_YH equ 8
E_VX equ 10
E_TIMER equ 12
E_VY equ 14
E_SIZE equ 16
E_COUNT equ 10
ET_NONE equ 0
ET_GOOMBA equ 1
ET_KOOPA equ 2
ET_MUSH equ 3
ES_IDLE equ 0
ES_WALK equ 1
ES_FLAT equ 2
ES_SHELL equ 3
ES_SLIDE equ 4
ACCEL equ 0030h
FRICTION equ 0020h
MAXWALK equ 0260h
MAXRUN equ 0400h
GRAVITY equ 0040h
JUMPV equ 0FA00h
CUTOFF equ 0FE00h
MAXFALL equ 0400h
BOUNCE equ 0FD00h
BOUNCE_HI equ 0FB80h
DEATHHOP equ 0FB00h
GOOMBA_V equ 0080h
KOOPA_V equ 00C0h
SHELL_V equ 0300h
MUSH_V equ 0100h
INVULN_TIME equ 60
FLAT_TIME equ 30
KICK_GRACE equ 8
LEVEL_TIME equ 300
SEC_STEP equ 100
SEC_LIMIT equ 3034
; ---- PROGRAM ENTRY ----
start:
	cld
	mov [psp_seg],cs
	mov bx,1000h
	mov ah,4Ah
	int 21h
	jc .nomem
	mov bx,0FA0h
	mov ah,48h
	int 21h
	jc .nomem
	mov [fbseg],ax
	jmp short .memok
.nomem:
	mov dx,msg_nomem
	mov ah,9
	int 21h
	mov ax,4C01h
	int 21h
.memok:
	mov ax,0013h
	int 10h
	PSH bp, es
	mov ax,1130h
	mov bh,3
	int 10h
	mov ax,es
	mov bx,bp
	POPS es, bp
	mov [fontseg],ax
	mov [fontoff],bx
	push cs
	pop es
	mov ax,1012h
	xor bx,bx
	mov cx,NUM_COLORS
	mov dx,palette
	int 10h
	call InitCharTab
	call InitMap
	mov byte [state],ST_TITLE
	mov byte [menuidx],0
	mov word [score],0
	mov word [score+2],0
	call ClearKeys
	mov ax,3509h
	int 21h
	mov [oldint09],bx
	mov [oldint09+2],es
	mov ax,3508h
	int 21h
	mov [oldint08],bx
	mov [oldint08+2],es
	push cs
	pop es
	cli
	mov ax,2509h
	mov dx,Int09Handler
	int 21h
	mov ax,2508h
	mov dx,Int08Handler
	int 21h
	mov al,36h
	out 43h,al
	mov al,(39321 & 0FFh)
	out 40h,al
	mov al,(39321 >> 8)
	out 40h,al
	sti
	mov ax,[ticks]
	mov [lastticks],ax
; ------------------------------ main loop ------------------------------------
MainLoop:
.wait:
	mov ax,[ticks]
	cmp ax,[lastticks]
	jne .go
	hlt
	jmp .wait
.go:
	mov [lastticks],ax
	cmp byte [state],ST_EXIT
	je QuitGame
	xor bh,bh
	mov bl,[state]
	shl bx,1
	call word [statetab+bx]
	cmp byte [state],ST_EXIT
	je QuitGame
	jmp MainLoop
; ----------------------------- clean exit ------------------------------------
QuitGame:
	cli
	mov al,36h
	out 43h,al
	xor al,al
	out 40h,al
	out 40h,al
	push ds
	mov dx,[oldint08]
	mov ax,[oldint08+2]
	mov ds,ax
	mov ax,2508h
	int 21h
	pop ds
	push ds
	mov dx,[oldint09]
	mov ax,[oldint09+2]
	mov ds,ax
	mov ax,2509h
	int 21h
	pop ds
	sti
	mov ax,0003h
	int 10h
	mov ax,[fbseg]
	mov es,ax
	mov ah,49h
	int 21h
	push cs
	pop es
	mov dx,msg_bye
	mov ah,9
	int 21h
	mov ax,4C00h
	int 21h
; ---- INTERRUPT HANDLERS ----
Int08Handler:
	PSH ax, ds, cs
	pop ds
	inc word [ticks]
	mov al,[chainacc]
	add al,3
	cmp al,5
	jb .nochain
	sub al,5
	mov [chainacc],al
	POPS ds, ax
	jmp far [cs:oldint08]
.nochain:
	mov [chainacc],al
	mov al,20h
	out 20h,al
	POPS ds, ax
	iret
; Int09Handler : own keyboard handler. Reads port 60h, keeps a 128-byte key-state
Int09Handler:
	PSH ax, bx, ds, cs
	pop ds
	in al,60h
	cmp al,0E0h
	je .prefix
	cmp al,0E1h
	je .prefix
	mov ah,[e0flag]
	mov byte [e0flag],0
	mov bl,al
	and bl,7Fh
	test ah,ah
	jz .real
	cmp bl,2Ah
	je .done
	cmp bl,36h
	je .done
.real:
	xor bh,bh
	test al,80h
	jnz .release
	cmp byte [keys+bx],0
	jne .held
	mov byte [keyp+bx],1
.held:
	mov byte [keys+bx],1
	jmp short .done
.release:
	mov byte [keys+bx],0
	jmp short .done
.prefix:
	mov byte [e0flag],1
.done:
	mov al,20h
	out 20h,al
	POPS ds, bx, ax
	iret
; ClearKeys : clears key state and pressed tables.  Changes: none
ClearKeys:
	PSH ax, cx, di, es, cs
	pop es
	cld
	mov di,keys
	mov cx,128
	xor ax,ax
	rep stosw
	POPS es, di, cx, ax
	ret
; ClearPressed : clears only the "pressed" edge table.  Changes: none
ClearPressed:
	PSH ax, cx, di, es, cs
	pop es
	cld
	mov di,keyp
	mov cx,64
	xor ax,ax
	rep stosw
	POPS es, di, cx, ax
	ret
; InitCharTab : builds the 128-entry sprite-character -> palette-index table.
InitCharTab:
	PSH ax, bx, cx, di, si, es, cs
	pop es
	cld
	mov di,ctab
	mov cx,64
	xor ax,ax
	rep stosw
	mov si,charmap
.l:
	mov al,[si]
	test al,al
	jz .d
	xor bh,bh
	mov bl,al
	mov al,[si+1]
	mov [ctab+bx],al
	add si,2
	jmp .l
.d:
	POPS es, si, di, cx, bx, ax
	ret
; InitMap : translates levelsrc (characters) into tile codes in omap, using
InitMap:
	PSH ax, bx, cx, di, si, es, cs
	pop es
	cld
	mov si,levelsrc
	push dx
	mov bx,omap
	mov dx,MAP_SIZE
.l:
	lodsb
	mov di,tilechars
	mov cx,TILECHARS_LEN
	repne scasb
	jne .bad
	mov ax,TILECHARS_LEN
	sub ax,cx
	dec ax
	jmp short .st
.bad:
	xor ax,ax
.st:
	mov [bx],al
	inc bx
	dec dx
	jnz .l
	POPS dx, es, si, di, cx, bx, ax
	call ResetMap
	ret
; ResetMap : working map := original map (one REP MOVSW).  Changes: none
ResetMap:
	PSH cx, si, di, es, cs
	pop es
	cld
	mov si,omap
	mov di,wmap
	mov cx,MAP_SIZE/2
	rep movsw
	POPS es, di, si, cx
	ret
; ---- GRAPHICS PRIMITIVES  (frame buffer) ----
ClearFrame:
	PSH ax, cx, di, es
	cld
	mov es,[fbseg]
	xor di,di
	mov ax,(C_SKY<<8)|C_SKY
	mov cx,SCR_W*192/2
	rep stosw
	xor ax,ax
	mov cx,SCR_W*8/2
	rep stosw
	POPS es, di, cx, ax
	ret
; FlipFrame : copies the frame buffer to video memory with one REP MOVSW
FlipFrame:
	PSH ax, cx, si, di, ds, es
	cld
	mov ax,[fbseg]
	mov ds,ax
	mov ax,0A000h
	mov es,ax
	xor si,si
	xor di,di
	mov cx,32000
	rep movsw
	POPS es, ds, di, si, cx, ax
	ret
; PutPixel(x, y, colour)   ret 6
PutPixel:
	push bp
	mov bp,sp
	PSH ax, bx, di, es
	mov ax,[bp+8]
	mov bx,[bp+6]
	cmp ax,SCR_W
	jae .out
	cmp bx,SCR_H
	jae .out
	mov es,[fbseg]
	mov di,bx
	shl di,8
	shl bx,6
	add di,bx
	add di,ax
	mov al,[bp+4]
	mov [es:di],al
.out:
	POPS es, di, bx, ax, bp
	ret 6
; FillRect(x, y, w, h, colour)  - clipped to the screen   ret 10
FillRect:
	push bp
	mov bp,sp
	PSH ax, bx, cx, dx, di, es
	cld
	mov ax,[bp+12]
	mov bx,[bp+10]
	mov cx,[bp+8]
	mov dx,[bp+6]
	cmp ax,0
	jge .x1
	add cx,ax
	xor ax,ax
.x1:
	mov di,ax
	add di,cx
	cmp di,SCR_W
	jle .x2
	mov cx,SCR_W
	sub cx,ax
.x2:
	cmp cx,0
	jle .out
	cmp bx,0
	jge .y1
	add dx,bx
	xor bx,bx
.y1:
	mov di,bx
	add di,dx
	cmp di,SCR_H
	jle .y2
	mov dx,SCR_H
	sub dx,bx
.y2:
	cmp dx,0
	jle .out
	mov di,bx
	shl di,8
	shl bx,6
	add di,bx
	add di,ax
	mov es,[fbseg]
	mov al,[bp+4]
.row:
	PSH cx, di
	rep stosb
	POPS di, cx
	add di,SCR_W
	dec dx
	jnz .row
.out:
	POPS es, di, dx, cx, bx, ax, bp
	ret 10
; DrawSprite(x, y, ptr, flags, height)  ret 10
DrawSprite:
	push bp
	mov bp,sp
	pusha
	push es
	sub sp,8
	cld
	mov es,[fbseg]
	mov ax,[bp+12]
	xor cx,cx
	cmp ax,0
	jge .c0
	mov cx,ax
	neg cx
.c0:
	mov dx,SCR_W
	sub dx,ax
	cmp dx,16
	jle .c1
	mov dx,16
.c1:
	cmp cx,dx
	jl $+5
	jmp .done
	mov [bp-20],cx
	sub dx,cx
	mov [bp-22],dx
	mov bx,[bp+10]
	xor cx,cx
	cmp bx,0
	jge .r0
	mov cx,bx
	neg cx
.r0:
	mov dx,SCR_H
	sub dx,bx
	cmp dx,[bp+4]
	jle .r1
	mov dx,[bp+4]
.r1:
	cmp cx,dx
	jge .done
	sub dx,cx
	mov [bp-24],dx
	mov ax,bx
	add ax,cx
	mov di,ax
	shl di,8
	shl ax,6
	add di,ax
	add di,[bp+12]
	add di,[bp-20]
	mov si,cx
	shl si,4
	add si,[bp+8]
	test word [bp+6],1
	jnz .mir
	add si,[bp-20]
	mov dx,1
	jmp short .go
.mir:
	add si,15
	sub si,[bp-20]
	mov dx,-1
.go:
	mov bx,ctab
.rowl:
	PSH si, di
	mov cx,[bp-22]
.px:
	mov al,[si]
	add si,dx
	xlatb
	test al,al
	jz .skip
	mov [es:di],al
.skip:
	inc di
	loop .px
	POPS di, si
	add si,16
	add di,SCR_W
	dec word [bp-24]
	jnz .rowl
.done:
	add sp,8
	pop es
	popa
	pop bp
	ret 10
; DrawGlyph(x, y, seg, off, colour, scale)  - 8x8 bit-mapped glyph   ret 12
DrawGlyph:
	push bp
	mov bp,sp
	pusha
	push es
	mov es,[bp+10]
	mov si,[bp+8]
	mov di,[bp+12]
	xor dx,dx
.row:
	mov al,[es:si]
	inc si
	mov ah,80h
	mov bx,[bp+14]
	mov cx,8
.col:
	test al,ah
	jz .skip
	CALLP FillRect, bx, di, word [bp+4], word [bp+4], word [bp+6]
.skip:
	add bx,[bp+4]
	shr ah,1
	loop .col
	add di,[bp+4]
	inc dx
	cmp dx,8
	jb .row
	pop es
	popa
	pop bp
	ret 12
; DrawString(x, y, ptr, colour, scale)   zero-terminated, uses the BIOS 8x8 font   ret 10
DrawString:
	push bp
	mov bp,sp
	pusha
	mov si,[bp+8]
	mov bx,[bp+12]
.ch:
	mov al,[si]
	test al,al
	jz .out
	inc si
	xor ah,ah
	shl ax,3
	add ax,[fontoff]
	CALLP DrawGlyph, bx, word [bp+10], word [fontseg], ax, word [bp+6], word [bp+4]
	mov ax,[bp+4]
	shl ax,3
	add bx,ax
	jmp .ch
.out:
	popa
	pop bp
	ret 10
; DrawStringC(y, ptr, colour, scale)  - horizontally centred   ret 8
DrawStringC:
	push bp
	mov bp,sp
	pusha
	mov si,[bp+8]
	xor cx,cx
.len:
	cmp byte [si],0
	je .got
	inc si
	inc cx
	jmp .len
.got:
	mov ax,cx
	shl ax,3
	mov bx,[bp+4]
	mul bx
	mov bx,SCR_W
	sub bx,ax
	shr bx,1
	CALLP DrawString, bx, word [bp+10], word [bp+8], word [bp+6], word [bp+4]
	popa
	pop bp
	ret 8
; DrawNumber(x, y, lo, hi, digits, colour, scale) - zero padded decimal of 32-bit hi:lo
DrawNumber:
	push bp
	mov bp,sp
	pusha
	mov si,[bp+12]
	mov di,[bp+10]
	mov cx,[bp+8]
	mov bx,10
.div:
	mov ax,di
	xor dx,dx
	div bx
	mov di,ax
	mov ax,si
	div bx
	mov si,ax
	push dx
	loop .div
	mov cx,[bp+8]
	mov bx,[bp+16]
.pr:
	pop ax
	add al,'0'
	xor ah,ah
	shl ax,3
	add ax,[fontoff]
	CALLP DrawGlyph, bx, word [bp+14], word [fontseg], ax, word [bp+6], word [bp+4]
	mov ax,[bp+4]
	shl ax,3
	add bx,ax
	loop .pr
	popa
	pop bp
	ret 14
; ---------------------------------------------------------------------------
LoadWhole:
	push dx
	mov ax,[bx]
	mov dx,[bx+2]
	mov al,ah
	mov ah,dl
	pop dx
	ret
; StoreWhole : BX -> pair, AX = whole pixels (fraction cleared).  AX preserved
StoreWhole:
	PSH ax, dx
	mov dx,ax
	mov al,dh
	cbw
	mov [bx+2],ax
	mov ah,dl
	xor al,al
	mov [bx],ax
	POPS dx, ax
	ret
; AddVel : BX -> pair, AX = signed 8.8 velocity ; pair += velocity.  AX preserved
AddVel:
	PSH ax, dx
	cwd
	add [bx],ax
	adc [bx+2],dx
	POPS dx, ax
	ret
; ---- MAP ACCESS AND COLLISION PRIMITIVES ----
GetTile:
	push bp
	mov bp,sp
	PSH bx, dx
	mov ax,[bp+6]
	mov bx,[bp+4]
	cmp ax,0
	jl .solid
	cmp ax,LEVEL_PX
	jge .solid
	cmp bx,0
	jl .sky
	cmp bx,MAP_H*16
	jge .sky
	shr ax,4
	shr bx,4
	mov dx,bx
	shl bx,6
	shl dx,2
	sub bx,dx
	add bx,ax
	mov al,[wmap+bx]
	xor ah,ah
	jmp short .out
.solid:
	mov ax,T_GROUND
	jmp short .out
.sky:
	xor ax,ax
.out:
	POPS dx, bx, bp
	ret 4
; SolidRect(x, y, w, h) : AX = 1 if any solid tile (codes 1..10) intersects the rectangle  ret 8
SolidRect:
	push bp
	mov bp,sp
	PSH bx, cx, dx, si, di
	mov ax,[bp+10]
	sar ax,4
	mov dx,ax
	mov ax,[bp+10]
	add ax,[bp+6]
	dec ax
	sar ax,4
	mov bx,ax
	mov ax,[bp+8]
	sar ax,4
	mov di,ax
	mov ax,[bp+8]
	add ax,[bp+4]
	dec ax
	sar ax,4
	mov cx,ax
.rowl:
	mov si,dx
.coll:
	mov ax,si
	shl ax,4
	push ax
	mov ax,di
	shl ax,4
	CALLP GetTile, ax
	cmp al,T_GROUND
	jb .nx
	cmp al,T_STAIR
	ja .nx
	mov ax,1
	jmp short .out
.nx:
	inc si
	cmp si,bx
	jle .coll
	inc di
	cmp di,cx
	jle .rowl
	xor ax,ax
.out:
	POPS di, si, dx, cx, bx, bp
	ret 8
; Overlap(x1,y1,w1,h1,x2,y2,w2,h2) : AX = 1 if the rectangles overlap   ret 16
Overlap:
	push bp
	mov bp,sp
	mov ax,[bp+18]
	add ax,[bp+14]
	cmp ax,[bp+10]
	jle .no
	mov ax,[bp+10]
	add ax,[bp+6]
	cmp ax,[bp+18]
	jle .no
	mov ax,[bp+16]
	add ax,[bp+12]
	cmp ax,[bp+8]
	jle .no
	mov ax,[bp+8]
	add ax,[bp+4]
	cmp ax,[bp+16]
	jle .no
	mov ax,1
	pop bp
	ret 16
.no:
	xor ax,ax
	pop bp
	ret 16
; BodyMoveX(rec, off, w, h) : x += vx, then tile collision at the new position.
BodyMoveX:
	push bp
	mov bp,sp
	PSH bx, cx, dx, si
	mov si,[bp+10]
	mov ax,[si+E_VX]
	test ax,ax
	jz .none
	mov dx,ax
	lea bx,[si+E_XL]
	call AddVel
	call LoadWhole
	mov cx,ax
	add cx,[bp+8]
	lea bx,[si+E_YL]
	call LoadWhole
	sub ax,[bp+4]
	CALLP SolidRect, cx, ax, word [bp+6], word [bp+4]
	test ax,ax
	jz .none
	test dx,8000h
	jnz .left
	mov ax,cx
	add ax,[bp+6]
	dec ax
	sar ax,4
	shl ax,4
	sub ax,[bp+8]
	sub ax,[bp+6]
	jmp short .store
.left:
	mov ax,cx
	sar ax,4
	inc ax
	shl ax,4
	sub ax,[bp+8]
.store:
	lea bx,[si+E_XL]
	call StoreWhole
	mov word [si+E_VX],0
	mov ax,1
	jmp short .out
.none:
	xor ax,ax
.out:
	POPS si, dx, cx, bx, bp
	ret 8
; BodyMoveY(rec, off, w, h) : y += vy with tile collision.
BodyMoveY:
	push bp
	mov bp,sp
	PSH bx, cx, dx, si
	mov si,[bp+10]
	mov ax,[si+E_VY]
	test ax,ax
	jnz $+5
	jmp .none
	mov dx,ax
	lea bx,[si+E_YL]
	call AddVel
	call LoadWhole
	mov cx,ax
	sub ax,[bp+4]
	push ax
	lea bx,[si+E_XL]
	call LoadWhole
	add ax,[bp+8]
	mov bx,ax
	pop ax
	CALLP SolidRect, bx, ax, word [bp+6], word [bp+4]
	test ax,ax
	jz .none
	test dx,8000h
	jnz .head
	mov ax,cx
	dec ax
	sar ax,4
	shl ax,4
	lea bx,[si+E_YL]
	call StoreWhole
	mov word [si+E_VY],0
	mov ax,1
	jmp short .out
.head:
	mov ax,cx
	sub ax,[bp+4]
	sar ax,4
	mov [hit_row],ax
	push ax
	lea bx,[si+E_XL]
	call LoadWhole
	add ax,[bp+8]
	mov cx,[bp+6]
	shr cx,1
	add ax,cx
	sar ax,4
	mov [hit_col],ax
	pop ax
	inc ax
	shl ax,4
	add ax,[bp+4]
	lea bx,[si+E_YL]
	call StoreWhole
	mov word [si+E_VY],0
	mov ax,2
	jmp short .out
.none:
	xor ax,ax
.out:
	POPS si, dx, cx, bx, bp
	ret 8
; BodyProbe(rec, off, w) : AX = 1 if a solid tile is directly below the feet   ret 6
BodyProbe:
	push bp
	mov bp,sp
	PSH bx, si
	mov si,[bp+8]
	lea bx,[si+E_XL]
	call LoadWhole
	add ax,[bp+6]
	push ax
	lea bx,[si+E_YL]
	call LoadWhole
	CALLP SolidRect, ax, word [bp+4], word 1
	POPS si, bx, bp
	ret 6
; ---- SCORE, COINS, LIVES   (Module 13) ----
AddScore:
	push bp
	mov bp,sp
	push ax
	mov ax,[bp+4]
	add [score],ax
	adc word [score+2],0
	cmp word [score+2],0Fh
	jb .ok
	ja .clamp
	cmp word [score],423Fh
	jbe .ok
.clamp:
	mov word [score+2],0Fh
	mov word [score],423Fh
.ok:
	POPS ax, bp
	ret 2
; AddLife : lives + 1 (max 99)
AddLife:
	cmp byte [lives],99
	jae .o
	inc byte [lives]
.o:
	ret
; AddCoin : coins + 1 ; at 100 coins -> coins = 0 and one extra life
AddCoin:
	inc byte [coins]
	cmp byte [coins],100
	jb .o
	mov byte [coins],0
	call AddLife
.o:
	ret
; MarioH : AX = height of Mario's current form (16 small, 32 super)
MarioH:
	mov ax,16
	cmp byte [hp],2
	jne .o
	mov ax,32
.o:
	ret
; ---- MARIO  (Modules 9, 10, 12) ----
ResetMario:
	PSH ax, bx
	lea bx,[mario+E_XL]
	mov ax,START_X
	call StoreWhole
	lea bx,[mario+E_YL]
	mov ax,GROUND_Y
	call StoreWhole
	mov word [mario+E_VX],0
	mov word [mario+E_VY],0
	mov byte [facing],0
	mov byte [onground],1
	mov byte [hp],1
	mov word [invuln],0
	mov byte [chain],0
	mov byte [pose],0
	mov byte [animc],0
	mov byte [jbuf],0
	POPS bx, ax
	ret
; UpdateMario : horizontal speed, gravity, jump, one-axis-at-a-time tile collision
UpdateMario:
	pusha
	lea bx,[mario+E_YL]
	call LoadWhole
	mov [prevfeet],ax
	mov bx,MAXWALK
	cmp byte [keys+K_LSHIFT],0
	je .m1
	mov bx,MAXRUN
.m1:
	mov dx,[mario+E_VX]
	mov al,[keys+K_RIGHT]
	mov ah,[keys+K_LEFT]
	cmp al,ah
	je .fric
	test al,al
	jz .goleft
	mov byte [facing],0
	cmp dx,0
	jge .ra
	add dx,ACCEL
.ra:
	add dx,ACCEL
	cmp dx,bx
	jle .vxdone
	mov dx,bx
	jmp short .vxdone
.goleft:
	mov byte [facing],1
	cmp dx,0
	jle .la
	sub dx,ACCEL
.la:
	sub dx,ACCEL
	neg bx
	cmp dx,bx
	jge .vxdone
	mov dx,bx
	jmp short .vxdone
.fric:
	cmp dx,0
	je .vxdone
	jl .fneg
	sub dx,FRICTION
	jge .vxdone
	xor dx,dx
	jmp short .vxdone
.fneg:
	add dx,FRICTION
	jle .vxdone
	xor dx,dx
.vxdone:
	mov [mario+E_VX],dx
	mov al,[keyp+K_SPACE]
	or al,[keyp+K_UP]
	or al,[keyp+K_Z]
	or al,[keyp+K_X]
	or al,[keyp+K_CTRL]
	mov byte [keyp+K_SPACE],0
	mov byte [keyp+K_UP],0
	mov byte [keyp+K_Z],0
	mov byte [keyp+K_X],0
	mov byte [keyp+K_CTRL],0
	test al,al
	jz .nobuf
	mov byte [jbuf],6
.nobuf:
	cmp byte [jbuf],0
	je .nojump
	dec byte [jbuf]
	cmp byte [onground],0
	je .nojump
	mov byte [jbuf],0
	mov word [mario+E_VY],JUMPV
	mov byte [onground],0
.nojump:
	mov al,[keys+K_SPACE]
	or al,[keys+K_UP]
	or al,[keys+K_Z]
	or al,[keys+K_X]
	or al,[keys+K_CTRL]
	mov bx,[mario+E_VY]
	cmp bx,0
	jge .nocut
	test al,al
	jnz .nocut
	cmp bx,CUTOFF
	jge .nocut
	mov word [mario+E_VY],CUTOFF
.nocut:
	mov ax,[mario+E_VY]
	add ax,GRAVITY
	cmp ax,MAXFALL
	jle .g1
	mov ax,MAXFALL
.g1:
	mov [mario+E_VY],ax
	call MarioH
	mov si,ax
	CALLP BodyMoveX, word mario, word 2, word 12, si
	lea bx,[mario+E_XL]
	call LoadWhole
	cmp ax,[camx]
	jge .le1
	mov ax,[camx]
	call StoreWhole
	mov word [mario+E_VX],0
.le1:
	cmp ax,MAXX
	jle .le2
	mov ax,MAXX
	call StoreWhole
	mov word [mario+E_VX],0
.le2:
	CALLP BodyMoveY, word mario, word 2, word 12, si
	cmp ax,2
	jne .noblk
	call TriggerBlock
.noblk:
	CALLP BodyProbe, word mario, word 2, word 12
	test ax,ax
	jz .air
	cmp word [mario+E_VY],0
	jl .air
	mov word [mario+E_VY],0
	mov byte [mario+E_YL],0
	mov byte [onground],1
	mov byte [chain],0
	jmp short .pitchk
.air:
	mov byte [onground],0
.pitchk:
	lea bx,[mario+E_YL]
	call LoadWhole
	sub ax,si
	cmp ax,192
	jl .pose
	call KillMarioPit
.pose:
	cmp byte [onground],0
	jne .gr
	mov byte [pose],2
	jmp short .pd
.gr:
	cmp word [mario+E_VX],0
	jne .mv
	mov byte [pose],0
	mov byte [animc],0
	jmp short .pd
.mv:
	inc byte [animc]
	mov al,[animc]
	shr al,2
	and al,1
	mov byte [pose],0
	jz .pd
	mov byte [pose],1
.pd:
	popa
	ret
; UpdateCamera : Section 5.3 rule, once per frame after Mario moved
UpdateCamera:
	pusha
	lea bx,[mario+E_XL]
	call LoadWhole
	mov dx,ax
	sub dx,[camx]
	cmp dx,HALF_SCR
	jle .wall
	mov dx,ax
	sub dx,HALF_SCR
	cmp dx,CAM_MAX
	jle .c1
	mov dx,CAM_MAX
.c1:
	cmp dx,[camx]
	jle .wall
	mov [camx],dx
.wall:
	cmp ax,[camx]
	jge .o
	mov ax,[camx]
	call StoreWhole
	mov word [mario+E_VX],0
.o:
	popa
	ret
; KillMario / KillMarioPit : start the DYING state (hop first, or straight fall for pits)
KillMario:
	cmp byte [state],ST_DYING
	je .o
	mov byte [state],ST_DYING
	mov word [dytimer],0
	mov word [mario+E_VX],0
	mov word [mario+E_VY],DEATHHOP
.o:
	ret
KillMarioPit:
	cmp byte [state],ST_DYING
	je .o
	mov byte [state],ST_DYING
	mov word [dytimer],0
	mov word [mario+E_VX],0
	cmp word [mario+E_VY],0
	jge .o
	mov word [mario+E_VY],0
.o:
	ret
; HurtMario : Section 5.7
HurtMario:
	cmp word [invuln],0
	jne .o
	cmp byte [hp],2
	jne .die
	mov byte [hp],1
	mov word [invuln],INVULN_TIME
	ret
.die:
	call KillMario
.o:
	ret
; ---- BLOCKS, COINS, MUSHROOMS  (Module 12) ----
TriggerBlock:
	pusha
	mov ax,[hit_row]
	cmp ax,1
	jl .o
	cmp ax,MAP_H-1
	jg .o
	mov cx,[hit_col]
	cmp cx,0
	jl .o
	cmp cx,MAP_W-1
	jg .o
	mov bx,ax
	shl ax,6
	shl bx,2
	sub ax,bx
	add ax,cx
	mov bx,ax
	mov al,[wmap+bx]
	cmp al,T_BRICK
	je .brick
	cmp al,T_QCOIN
	je .qcoin
	cmp al,T_QMUSH
	je .qmush
	jmp short .o
.brick:
	cmp byte [hp],2
	jne .o
	mov byte [wmap+bx],T_SKY
	CALLP AddScore, word 50
	jmp short .o
.qcoin:
	mov byte [wmap+bx],T_EMPTY
	CALLP AddScore, word 200
	call AddCoin
	call SpawnCoinFx
	jmp short .o
.qmush:
	mov byte [wmap+bx],T_EMPTY
	call SpawnMushroom
.o:
	popa
	ret
; SpawnCoinFx : coin pop-up effect at [hit_col],[hit_row]
SpawnCoinFx:
	pusha
	mov si,fx
	mov cx,4
.l:
	cmp byte [si],0
	je .f
	add si,8
	loop .l
	jmp short .o
.f:
	mov byte [si],1
	mov ax,[hit_col]
	shl ax,4
	mov [si+2],ax
	mov ax,[hit_row]
	shl ax,4
	mov [si+4],ax
	mov word [si+6],0
.o:
	popa
	ret
; UpdateFx : advance the effects
UpdateFx:
	PSH cx, si
	mov si,fx
	mov cx,4
.l:
	cmp byte [si],0
	je .n
	inc word [si+6]
	cmp word [si+6],30
	jb .n
	mov byte [si],0
.n:
	add si,8
	loop .l
	POPS si, cx
	ret
; SpawnMushroom : mushroom on top of the block at [hit_col],[hit_row]
SpawnMushroom:
	pusha
	mov si,enemies
	mov cx,E_COUNT
.l:
	cmp byte [si+E_TYPE],ET_NONE
	je .f
	add si,E_SIZE
	loop .l
	jmp short .o
.f:
	mov byte [si+E_TYPE],ET_MUSH
	mov byte [si+E_STATE],ES_WALK
	mov ax,[hit_col]
	shl ax,4
	lea bx,[si+E_XL]
	call StoreWhole
	mov ax,[hit_row]
	shl ax,4
	lea bx,[si+E_YL]
	call StoreWhole
	mov word [si+E_VX],MUSH_V
	mov word [si+E_VY],0
	mov word [si+E_TIMER],0
.o:
	popa
	ret
; CollectCoins : map coins (tile 11) overlapping Mario are collected (+200, coins+1)
CollectCoins:
	pusha
	lea bx,[mario+E_XL]
	call LoadWhole
	mov si,ax
	add si,2
	mov ax,si
	add ax,11
	sar ax,4
	mov [t_tx1],ax
	sar si,4
	mov [t_tx0],si
	call MarioH
	mov cx,ax
	lea bx,[mario+E_YL]
	call LoadWhole
	mov dx,ax
	dec dx
	sar dx,4
	mov [t_ty1],dx
	sub ax,cx
	sar ax,4
	mov di,ax
.rowl:
	cmp di,1
	jl .nextrow
	cmp di,MAP_H-1
	jg .nextrow
	mov si,[t_tx0]
.coll:
	cmp si,0
	jl .nextcol
	cmp si,MAP_W-1
	jg .nextcol
	mov ax,di
	mov bx,ax
	shl ax,6
	shl bx,2
	sub ax,bx
	add ax,si
	mov bx,ax
	cmp byte [wmap+bx],T_COIN
	jne .nextcol
	mov byte [wmap+bx],T_SKY
	CALLP AddScore, word 200
	call AddCoin
.nextcol:
	inc si
	cmp si,[t_tx1]
	jle .coll
.nextrow:
	inc di
	cmp di,[t_ty1]
	jle .rowl
	popa
	ret
; ---- ENEMIES AND SHELLS  (Module 11) ----
SetWalkV:
	push ax
	mov al,[si+E_TYPE]
	cmp al,ET_GOOMBA
	jne .k
	mov ax,-GOOMBA_V
	jmp short .s
.k:
	cmp al,ET_KOOPA
	jne .m
	mov ax,-KOOPA_V
	jmp short .s
.m:
	mov ax,MUSH_V
.s:
	mov [si+E_VX],ax
	pop ax
	ret
; EnemyDist : SI = self, DI = other.  AX = 1 if |dx| < 16 and |dy| < 8.  DX = other.x - self.x
EnemyDist:
	PSH bx, cx
	lea bx,[di+E_XL]
	call LoadWhole
	mov cx,ax
	lea bx,[si+E_XL]
	call LoadWhole
	sub cx,ax
	lea bx,[di+E_YL]
	call LoadWhole
	push ax
	lea bx,[si+E_YL]
	call LoadWhole
	pop bx
	sub ax,bx
	mov dx,cx
	test ax,ax
	jns .a
	neg ax
.a:
	cmp ax,8
	jge .no
	mov ax,cx
	test ax,ax
	jns .b
	neg ax
.b:
	cmp ax,16
	jge .no
	mov ax,1
	jmp short .o
.no:
	xor ax,ax
.o:
	POPS cx, bx
	ret
; UpdateEnemies : walks the record table once per frame
UpdateEnemies:
	PSH cx, si
	mov si,enemies
	mov cx,E_COUNT
.l:
	cmp byte [si+E_TYPE],ET_NONE
	je .n
	CALLP UpdateOneEnemy, si
.n:
	add si,E_SIZE
	loop .l
	POPS si, cx
	ret
; UpdateOneEnemy(rec)   ret 2
UpdateOneEnemy:
	push bp
	mov bp,sp
	pusha
	mov si,[bp+4]
	mov al,[si+E_STATE]
	cmp al,ES_IDLE
	jne .active
	lea bx,[si+E_XL]
	call LoadWhole
	mov dx,[camx]
	add dx,336
	cmp ax,dx
	jl $+5
	jmp .ret
	mov byte [si+E_STATE],ES_WALK
	call SetWalkV
	jmp .ret
.active:
	cmp al,ES_FLAT
	jne .nf
	dec word [si+E_TIMER]
	jz $+5
	jmp .ret
	mov byte [si+E_TYPE],ET_NONE
	jmp .ret
.nf:
	cmp word [si+E_TIMER],0
	je .nt
	dec word [si+E_TIMER]
.nt:
	lea bx,[si+E_XL]
	call LoadWhole
	mov dx,[camx]
	sub dx,32
	cmp ax,dx
	jge $+5
	jmp .remove
	mov dx,[si+E_VX]
	test dx,dx
	jz .vert
	CALLP BodyMoveX, si, word 0, word 16, word 16
	test ax,ax
	jz .nohit
	neg dx
	mov [si+E_VX],dx
.nohit:
	cmp byte [si+E_TYPE],ET_KOOPA
	jne .vert
	cmp byte [si+E_STATE],ES_WALK
	jne .vert
	lea bx,[si+E_YL]
	call LoadWhole
	mov di,ax
	lea bx,[si+E_XL]
	call LoadWhole
	CALLP SolidRect, ax, di, word 16, word 1
	test ax,ax
	jz .vert
	lea bx,[si+E_XL]
	call LoadWhole
	cmp word [si+E_VX],0
	jl .lk
	add ax,16
	jmp short .chk
.lk:
	dec ax
.chk:
	CALLP SolidRect, ax, di, word 1, word 1
	test ax,ax
	jnz .vert
	neg word [si+E_VX]
.vert:
	cmp byte [si+E_STATE],ES_WALK
	jne .noturn
	cmp byte [si+E_TYPE],ET_MUSH
	je .noturn
	mov di,enemies
	mov cx,E_COUNT
.bl:
	cmp di,si
	je .bn
	mov al,[di+E_TYPE]
	cmp al,ET_GOOMBA
	je .bt
	cmp al,ET_KOOPA
	jne .bn
.bt:
	mov al,[di+E_STATE]
	cmp al,ES_IDLE
	je .bn
	cmp al,ES_FLAT
	je .bn
	call EnemyDist
	test ax,ax
	jz .bn
	cmp word [si+E_VX],0
	jl .vl
	test dx,dx
	jl .bn
	jmp short .turn
.vl:
	test dx,dx
	jge .bn
.turn:
	neg word [si+E_VX]
	jmp short .noturn
.bn:
	add di,E_SIZE
	loop .bl
.noturn:
	cmp byte [si+E_STATE],ES_SLIDE
	jne .nokill
	mov di,enemies
	mov cx,E_COUNT
.kl:
	cmp di,si
	je .kn
	mov al,[di+E_TYPE]
	cmp al,ET_GOOMBA
	je .kt
	cmp al,ET_KOOPA
	jne .kn
.kt:
	cmp byte [di+E_STATE],ES_IDLE
	je .kn
	call EnemyDist
	test ax,ax
	jz .kn
	mov byte [di+E_TYPE],ET_NONE
	CALLP AddScore, word 500
.kn:
	add di,E_SIZE
	loop .kl
.nokill:
	mov ax,[si+E_VY]
	add ax,GRAVITY
	cmp ax,MAXFALL
	jle .g
	mov ax,MAXFALL
.g:
	mov [si+E_VY],ax
	CALLP BodyMoveY, si, word 0, word 16, word 16
	CALLP BodyProbe, si, word 0, word 16
	test ax,ax
	jz .air
	cmp word [si+E_VY],0
	jl .air
	mov word [si+E_VY],0
	mov byte [si+E_YL],0
.air:
	lea bx,[si+E_YL]
	call LoadWhole
	cmp ax,260
	jle .ret
.remove:
	mov byte [si+E_TYPE],ET_NONE
.ret:
	popa
	pop bp
	ret 2
; ResolveEntities : Mario against enemies, shells and mushrooms (Section 5.6)
ResolveEntities:
	pusha
	mov si,enemies
	mov cx,E_COUNT
.l:
	cmp byte [si+E_TYPE],ET_NONE
	je .n
	mov al,[si+E_STATE]
	cmp al,ES_IDLE
	je .n
	cmp al,ES_FLAT
	je .n
	lea bx,[si+E_XL]
	call LoadWhole
	inc ax
	mov [t_ex],ax
	lea bx,[si+E_YL]
	call LoadWhole
	sub ax,16
	mov [t_ey],ax
	lea bx,[mario+E_XL]
	call LoadWhole
	add ax,2
	mov [t_mx],ax
	call MarioH
	mov [t_mh],ax
	lea bx,[mario+E_YL]
	call LoadWhole
	sub ax,[t_mh]
	mov [t_my],ax
	CALLP Overlap, word [t_mx], word [t_my], word 12, word [t_mh], word [t_ex], word [t_ey], word 14, word 16
	test ax,ax
	jz .n
	call HandleContact
	cmp byte [state],ST_PLAYING
	jne .out
.n:
	add si,E_SIZE
	dec cx
	jnz .l
.out:
	popa
	ret
; IsStomp : AX = 1 if Mario is falling and his previous feet were above the upper half
IsStomp:
	xor ax,ax
	cmp word [mario+E_VY],0
	jle .o
	mov dx,[t_ey]
	add dx,8
	cmp [prevfeet],dx
	jg .o
	mov ax,1
.o:
	ret
; BounceMario : bounce up after a stomp, feet on top of the enemy
BounceMario:
	PSH ax, bx
	mov ax,BOUNCE
	cmp byte [keys+K_SPACE],0
	je .b
	mov ax,BOUNCE_HI
.b:
	mov [mario+E_VY],ax
	lea bx,[mario+E_YL]
	mov ax,[t_ey]
	call StoreWhole
	mov byte [onground],0
	POPS bx, ax
	ret
; AddStomp : score by stomp-chain table, then chain + 1
AddStomp:
	PSH ax, bx
	mov bl,[chain]
	xor bh,bh
	cmp bl,10
	jae .up
	shl bx,1
	CALLP AddScore, word [stomptab+bx]
	jmp short .inc
.up:
	call AddLife
.inc:
	cmp byte [chain],200
	jae .o
	inc byte [chain]
.o:
	POPS bx, ax
	ret
; KickShell : SI -> shell ; slide away from Mario, with a short grace time
KickShell:
	PSH ax, bx, cx
	lea bx,[mario+E_XL]
	call LoadWhole
	mov cx,ax
	lea bx,[si+E_XL]
	call LoadWhole
	mov byte [si+E_STATE],ES_SLIDE
	mov word [si+E_TIMER],KICK_GRACE
	mov word [si+E_VX],SHELL_V
	cmp cx,ax
	jl .o
	mov word [si+E_VX],-SHELL_V
.o:
	POPS cx, bx, ax
	ret
; HandleContact : SI -> enemy overlapping Mario
HandleContact:
	pusha
	cmp byte [si+E_TYPE],ET_MUSH
	jne .enemy
	CALLP AddScore, word 1000
	mov byte [hp],2
	mov byte [si+E_TYPE],ET_NONE
	jmp .out
.enemy:
	cmp byte [si+E_STATE],ES_SHELL
	jne .moving
	cmp word [si+E_TIMER],0
	jne .out
	CALLP AddScore, word 400
	call KickShell
	call IsStomp
	test ax,ax
	jz .out
	call BounceMario
	jmp .out
.moving:
	cmp word [si+E_TIMER],0
	jne .out
	call IsStomp
	test ax,ax
	jz .hurt
	call AddStomp
	cmp byte [si+E_TYPE],ET_GOOMBA
	jne .koopa
	mov byte [si+E_STATE],ES_FLAT
	mov word [si+E_TIMER],FLAT_TIME
	mov word [si+E_VX],0
	jmp short .b
.koopa:
	cmp byte [si+E_STATE],ES_SLIDE
	jne .k2
	mov word [si+E_TIMER],KICK_GRACE
.k2:
	mov byte [si+E_STATE],ES_SHELL
	mov word [si+E_VX],0
.b:
	call BounceMario
	jmp short .out
.hurt:
	call HurtMario
.out:
	popa
	ret
; ---- LEVEL / GAME RESET  (Module 15) ----
ResetLevel:
	PSH ax, cx, si, di, es, cs
	pop es
	cld
	call ResetMap
	mov si,enemies_init
	mov di,enemies
	mov cx,(E_COUNT*E_SIZE)/2
	rep movsw
	mov di,fx
	mov cx,16
	xor ax,ax
	rep stosw
	call ResetMario
	mov word [camx],0
	mov word [time],LEVEL_TIME
	mov word [secacc],0
	mov word [flagy],36
	mov word [winphase],0
	mov word [wintimer],0
	call ClearPressed
	POPS es, di, si, cx, ax
	ret
; NewGame : score 0, coins 0, lives 3, then the level
NewGame:
	mov word [score],0
	mov word [score+2],0
	mov byte [coins],0
	mov byte [lives],3
	call ResetLevel
	mov byte [state],ST_PLAYING
	ret
; ---- STATE HANDLERS  (Module 14) ----
St_Title:
	cmp byte [keyp+K_UP],0
	je .nu
	mov byte [keyp+K_UP],0
	mov byte [menuidx],0
.nu:
	cmp byte [keyp+K_DOWN],0
	je .nd
	mov byte [keyp+K_DOWN],0
	mov byte [menuidx],1
.nd:
	cmp byte [keyp+K_ESC],0
	je .ne
	mov byte [keyp+K_ESC],0
	mov byte [state],ST_EXIT
	ret
.ne:
	cmp byte [keyp+K_ENTER],0
	je .draw
	mov byte [keyp+K_ENTER],0
	cmp byte [menuidx],0
	jne .exit
	call NewGame
	ret
.exit:
	mov byte [state],ST_EXIT
	ret
.draw:
	call DrawTitle
	call FlipFrame
	ret
; ---- PLAYING ----
St_Playing:
	cmp byte [keyp+K_ESC],0
	je .noesc
	mov byte [keyp+K_ESC],0
	mov byte [state],ST_TITLE
	mov byte [menuidx],0
	ret
.noesc:
	cmp byte [keyp+K_P],0
	je .nop
	mov byte [keyp+K_P],0
	mov byte [state],ST_PAUSED
	jmp .draw
.nop:
	cmp byte [keyp+K_F1],0
	je .d1
	mov byte [keyp+K_F1],0
	mov word [time],5
	mov word [secacc],0
.d1:
	cmp byte [keyp+K_F2],0
	je .d2
	mov byte [keyp+K_F2],0
	mov byte [coins],99
.d2:
	cmp byte [keyp+K_F3],0
	je .d3
	mov byte [keyp+K_F3],0
	mov byte [hp],2
.d3:
	call UpdateMario
	call UpdateEnemies
	call ResolveEntities
	call CollectCoins
	cmp byte [state],ST_PLAYING
	je $+5
	jmp .draw
	add word [secacc],SEC_STEP
	cmp word [secacc],SEC_LIMIT
	jb .t1
	sub word [secacc],SEC_LIMIT
	dec word [time]
	jnz .t1
	call KillMario
.t1:
	cmp word [invuln],0
	je .t2
	dec word [invuln]
.t2:
	cmp byte [state],ST_PLAYING
	je $+5
	jmp .draw
	lea bx,[mario+E_XL]
	call LoadWhole
	add ax,14
	cmp ax,POLE_X
	jl .camera
	lea bx,[mario+E_YL]
	call LoadWhole
	dec ax
	sar ax,4
	mov bx,100
	cmp ax,8
	jge .pts
	mov bx,400
	cmp ax,6
	jge .pts
	mov bx,800
	cmp ax,5
	jge .pts
	mov bx,2000
	cmp ax,4
	jge .pts
	mov bx,5000
.pts:
	CALLP AddScore, bx
	mov byte [state],ST_WIN
	mov word [winphase],0
	mov word [wintimer],0
	mov word [invuln],0
	mov word [mario+E_VX],0
	mov word [mario+E_VY],0
	mov byte [facing],0
	mov byte [pose],0
	lea bx,[mario+E_XL]
	mov ax,POLE_X-8
	call StoreWhole
	jmp .draw
.camera:
	call UpdateCamera
	call UpdateFx
.draw:
	call DrawWorld
	cmp byte [state],ST_PAUSED
	jne .fl
	call DrawPauseBox
.fl:
	call FlipFrame
	ret
; ---- PAUSED ----
St_Paused:
	cmp byte [keyp+K_ESC],0
	je .ne
	mov byte [keyp+K_ESC],0
	mov byte [state],ST_TITLE
	mov byte [menuidx],0
	ret
.ne:
	cmp byte [keyp+K_P],0
	je .d
	mov byte [keyp+K_P],0
	mov byte [state],ST_PLAYING
.d:
	call DrawWorld
	cmp byte [state],ST_PAUSED
	jne .f
	call DrawPauseBox
.f:
	call FlipFrame
	ret
; ---- DYING : death animation, no collisions ----
St_Dying:
	inc word [dytimer]
	mov byte [pose],2
	mov ax,[mario+E_VY]
	add ax,GRAVITY
	cmp ax,MAXFALL
	jle .g
	mov ax,MAXFALL
.g:
	mov [mario+E_VY],ax
	lea bx,[mario+E_YL]
	call AddVel
	call UpdateFx
	cmp word [dytimer],30
	jb .draw
	lea bx,[mario+E_YL]
	call LoadWhole
	cmp ax,210
	jl .chk
	jmp short .done
.chk:
	cmp word [dytimer],150
	jb .draw
.done:
	mov word [lltimer],0
	dec byte [lives]
	jnz .ll
	mov byte [state],ST_GAMEOVER
	jmp short .draw
.ll:
	mov byte [state],ST_LIFELOST
.draw:
	cmp byte [state],ST_DYING
	jne .o
	call DrawWorld
	call FlipFrame
.o:
	ret
; ---- LIFE LOST ----
St_LifeLost:
	inc word [lltimer]
	cmp word [lltimer],60
	jb .d
	call ResetLevel
	mov byte [state],ST_PLAYING
	ret
.d:
	call DrawLifeLost
	call FlipFrame
	ret
; ---- WIN SEQUENCE : slide down the pole, walk to the castle ----
St_Win:
	inc word [wintimer]
	cmp word [winphase],0
	jne .p1
	lea bx,[mario+E_YL]
	call LoadWhole
	add ax,3
	cmp ax,POLE_BASE_Y
	jl .s0
	mov ax,POLE_BASE_Y
	mov word [winphase],1
	mov word [wintimer],0
.s0:
	call StoreWhole
	cmp word [flagy],128
	jge .draw
	add word [flagy],3
	jmp .draw
.p1:
	cmp word [winphase],1
	jne .p2
	cmp word [wintimer],12
	jb .draw
	mov word [winphase],2
	lea bx,[mario+E_XL]
	mov ax,POLE_X+16
	call StoreWhole
	lea bx,[mario+E_YL]
	mov ax,GROUND_Y
	call StoreWhole
	jmp .draw
.p2:
	lea bx,[mario+E_XL]
	call LoadWhole
	inc ax
	call StoreWhole
	mov bl,byte [wintimer]
	shr bl,2
	and bl,1
	mov byte [pose],bl
	cmp ax,926
	jl .draw
	mov ax,[score]
	mov [lc_pre],ax
	mov ax,[score+2]
	mov [lc_pre+2],ax
	mov ax,[time]
	mov bx,50
	mul bx
	mov [lc_bonus],ax
	CALLP AddScore, ax
	mov byte [state],ST_COMPLETE
	call ClearPressed
	ret
.draw:
	call DrawWorld
	call FlipFrame
	ret
; ---- LEVEL COMPLETE ----
St_Complete:
	cmp byte [keyp+K_ENTER],0
	je .d
	mov byte [keyp+K_ENTER],0
	mov byte [state],ST_TITLE
	mov byte [menuidx],0
	ret
.d:
	call DrawComplete
	call FlipFrame
	ret
; ---- GAME OVER ----
St_GameOver:
	cmp byte [keyp+K_ENTER],0
	jne .go
	cmp byte [keyp+K_ESC],0
	je .d
.go:
	mov byte [keyp+K_ENTER],0
	mov byte [keyp+K_ESC],0
	mov byte [state],ST_TITLE
	mov byte [menuidx],0
	ret
.d:
	call DrawGameOver
	call FlipFrame
	ret
St_Exit:
	ret
; ---- RENDERING ----
DrawWorld:
	call ClearFrame
	call DrawMap
	call DrawFlag
	call DrawEntities
	call DrawFx
	call DrawMario
	call DrawHUD
	ret
; DrawMap : visible 20 columns + 1 partial column, scrolled by camx mod 16
DrawMap:
	pusha
	mov ax,[camx]
	mov dx,ax
	and dx,15
	mov [t_off],dx
	shr ax,4
	mov si,ax
	xor di,di
.cl:
	cmp si,MAP_W
	jge .done
	mov ax,di
	shl ax,4
	sub ax,[t_off]
	mov dx,ax
	mov cx,1
.rl:
	mov bx,cx
	shl bx,6
	mov ax,cx
	shl ax,2
	sub bx,ax
	add bx,si
	mov al,[wmap+bx]
	test al,al
	jz .nr
	cmp al,T_GROUND
	jne .ns
	cmp cx,11
	jne .ns
	mov al,18
.ns:
	xor ah,ah
	mov bx,ax
	shl bx,1
	mov bx,[tilespr+bx]
	push dx
	mov ax,cx
	shl ax,4
	CALLP DrawSprite, ax, bx, word 0, word 16
.nr:
	inc cx
	cmp cx,MAP_H
	jb .rl
	inc si
	inc di
	cmp di,21
	jb .cl
.done:
	popa
	ret
; DrawFlag : the white flag on the pole
DrawFlag:
	pusha
	mov ax,POLE_X+7
	sub ax,[camx]
	mov si,ax
	cmp si,-20
	jle .o
	cmp si,340
	jge .o
	mov cx,6
	mov di,[flagy]
	mov bx,13
	mov dx,si
	sub dx,14
.l:
	CALLP FillRect, dx, di, bx, word 2, word C_WHITE
	inc dx
	inc dx
	sub bx,2
	add di,2
	loop .l
.o:
	popa
	ret
; DrawEntities : enemies, shells, mushrooms (only those on the screen)
DrawEntities:
	pusha
	mov si,enemies
	mov cx,E_COUNT
.l:
	cmp byte [si+E_TYPE],ET_NONE
	je .n
	lea bx,[si+E_XL]
	call LoadWhole
	sub ax,[camx]
	mov [t_x],ax
	cmp ax,-16
	jle .n
	cmp ax,SCR_W
	jge .n
	lea bx,[si+E_YL]
	call LoadWhole
	sub ax,16
	mov [t_y],ax
	xor dx,dx
	mov al,[si+E_TYPE]
	cmp al,ET_GOOMBA
	je .goomba
	cmp al,ET_KOOPA
	je .koopa
	mov bx,spr_mush
	jmp short .draw
.goomba:
	mov bx,spr_goomba_flat
	cmp byte [si+E_STATE],ES_FLAT
	je .draw
	mov bx,spr_goomba
	mov dx,[ticks]
	shr dx,3
	and dx,1
	jmp short .draw
.koopa:
	mov bx,spr_shell
	cmp byte [si+E_STATE],ES_SHELL
	je .draw
	cmp byte [si+E_STATE],ES_SLIDE
	je .draw
	mov bx,spr_koopa
	cmp word [si+E_VX],0
	jle .draw
	mov dx,1
.draw:
	CALLP DrawSprite, word [t_x], word [t_y], bx, dx, word 16
.n:
	add si,E_SIZE
	dec cx
	jz $+5
	jmp .l
	popa
	ret
; DrawFx : coin pop-ups and the "200" score pop-up
DrawFx:
	pusha
	mov si,fx
	mov cx,4
.l:
	cmp byte [si],0
	je .n
	mov ax,[si+2]
	sub ax,[camx]
	mov dx,[si+4]
	sub dx,16
	mov bx,[si+6]
	cmp bx,12
	jae .txt
	shl bx,2
	sub dx,bx
	CALLP DrawSprite, ax, dx, word spr_coin, word 0, word 16
	jmp short .n
.txt:
	sub dx,48
	CALLP DrawNumber, ax, dx, word 200, word 0, word 3, word C_WHITE, word 1
.n:
	add si,8
	dec cx
	jnz .l
	popa
	ret
; DrawMario : form/pose sprite, mirrored when facing left, blinking while invulnerable
DrawMario:
	pusha
	cmp word [invuln],0
	je .vis
	test word [invuln],1
	jnz .o
.vis:
	lea bx,[mario+E_XL]
	call LoadWhole
	sub ax,[camx]
	mov si,ax
	call MarioH
	mov cx,ax
	lea bx,[mario+E_YL]
	call LoadWhole
	sub ax,cx
	mov di,ax
	xor bh,bh
	mov bl,[pose]
	shl bx,1
	mov dx,[marios+bx]
	cmp cx,32
	jne .sm
	mov dx,[mariob+bx]
.sm:
	xor ax,ax
	cmp byte [facing],0
	je .nf
	mov ax,1
.nf:
	CALLP DrawSprite, si, di, dx, ax, cx
.o:
	popa
	ret
; DrawHUD : SCORE COINS WORLD TIME LIVES HEALTH in the top 16-pixel strip
DrawHUD:
	pusha
	CALLP FillRect, word 0, word 0, word SCR_W, word 16, word C_BLACK
	CALLP DrawString, word 4, word 0, word s_score, word C_YELLOW, word 1
	CALLP DrawNumber, word 4, word 8, word [score], word [score+2], word 6, word C_WHITE, word 1
	CALLP DrawString, word 64, word 0, word s_coins, word C_YELLOW, word 1
	CALLP DrawString, word 64, word 8, word s_x, word C_WHITE, word 1
	mov al,[coins]
	xor ah,ah
	CALLP DrawNumber, word 72, word 8, ax, word 0, word 2, word C_WHITE, word 1
	CALLP DrawString, word 116, word 0, word s_world, word C_YELLOW, word 1
	CALLP DrawString, word 116, word 8, word s_w11, word C_WHITE, word 1
	CALLP DrawString, word 164, word 0, word s_time, word C_YELLOW, word 1
	mov bx,C_WHITE
	cmp word [time],100
	jae .tc
	test word [ticks],8
	jz .tc
	mov bx,C_RED
.tc:
	CALLP DrawNumber, word 164, word 8, word [time], word 0, word 3, bx, word 1
	CALLP DrawString, word 208, word 0, word s_lives, word C_YELLOW, word 1
	CALLP DrawString, word 208, word 8, word s_x, word C_WHITE, word 1
	mov al,[lives]
	xor ah,ah
	CALLP DrawNumber, word 216, word 8, ax, word 0, word 2, word C_WHITE, word 1
	CALLP DrawString, word 264, word 0, word s_health, word C_YELLOW, word 1
	CALLP DrawGlyph, word 268, word 8, cs, word heartbits, word C_RED, word 1
	mov bx,C_RED
	cmp byte [hp],2
	jae .h2
	mov bx,C_DKGREY
.h2:
	CALLP DrawGlyph, word 282, word 8, cs, word heartbits, bx, word 1
	popa
	ret
; DrawBox(x, y, w, h, border, fill)  ret 12
DrawBox:
	push bp
	mov bp,sp
	CALLP FillRect, ax, word [bp+14], word [bp+12], word [bp+10], word [bp+8], word [bp+6]
	mov ax,[bp+14]
	inc ax
	inc ax
	push ax
	mov ax,[bp+12]
	inc ax
	inc ax
	push ax
	mov ax,[bp+10]
	sub ax,4
	push ax
	mov ax,[bp+8]
	sub ax,4
	CALLP FillRect, ax, word [bp+4]
	POPS ax, bp
	ret 12
DrawPauseBox:
	CALLP DrawBox, word 80, word 80, word 160, word 40, word C_WHITE, word C_BLACK
	CALLP DrawStringC, word 86, word s_paused, word C_YELLOW, word 2
	CALLP DrawStringC, word 106, word s_resume, word C_WHITE, word 1
	ret
; ---------------------------------------------------------------------------
DrawTitle:
	call ClearFrame
	xor si,si
.top:
	CALLP DrawSprite, si, word 0, word spr_t_brick, word 0, word 16
	CALLP DrawSprite, si, word 160, word spr_t_ground, word 0, word 16
	CALLP DrawSprite, si, word 176, word spr_t_dirt, word 0, word 16
	add si,16
	cmp si,SCR_W
	jb .top
	mov si,16
.side:
	CALLP DrawSprite, word 0, si, word spr_t_brick, word 0, word 16
	CALLP DrawSprite, word 304, si, word spr_t_brick, word 0, word 16
	add si,16
	cmp si,160
	jb .side
	CALLP DrawString, word 31, word 38, word s_super, word C_BLACK, word 3
	CALLP DrawString, word 28, word 35, word s_super, word C_RED, word 3
	CALLP DrawStringC, word 66, word s_engine, word C_WHITE, word 2
	CALLP DrawBox, word 96, word 98, word 128, word 52, word C_WHITE, word C_BLACK
	mov bx,C_WHITE
	cmp byte [menuidx],0
	jne .m0
	mov bx,C_YELLOW
.m0:
	CALLP DrawString, word 120, word 110, word s_start, bx, word 1
	mov bx,C_WHITE
	cmp byte [menuidx],1
	jne .m1
	mov bx,C_YELLOW
.m1:
	CALLP DrawString, word 120, word 130, word s_exit, bx, word 1
	mov ax,110
	cmp byte [menuidx],0
	je .mk
	mov ax,130
.mk:
	CALLP DrawString, word 106, ax, word s_arrow, word C_YELLOW, word 1
	CALLP DrawSprite, word 24, word 144, word spr_ms_stand, word 0, word 16
	CALLP DrawSprite, word 270, word 144, word spr_goomba, word 0, word 16
	CALLP DrawStringC, word 172, word s_group, word C_WHITE, word 1
	ret
DrawLifeLost:
	CALLP FillRect, word 0, word 0, word SCR_W, word SCR_H, word C_BLACK
	CALLP DrawStringC, word 56, word s_worldline, word C_WHITE, word 2
	CALLP DrawSprite, word 128, word 88, word spr_ms_stand, word 0, word 16
	CALLP DrawString, word 160, word 88, word s_x, word C_WHITE, word 2
	mov al,[lives]
	xor ah,ah
	CALLP DrawNumber, word 184, word 88, ax, word 0, word 2, word C_WHITE, word 2
	ret
DrawGameOver:
	CALLP FillRect, word 0, word 0, word SCR_W, word SCR_H, word C_BLACK
	CALLP DrawBox, word 24, word 24, word 272, word 152, word C_RED, word C_BLACK
	CALLP DrawStringC, word 44, word s_gameover, word C_RED, word 3
	CALLP DrawString, word 88, word 90, word s_final, word C_WHITE, word 1
	CALLP DrawNumber, word 192, word 90, word [score], word [score+2], word 6, word C_WHITE, word 1
	CALLP DrawString, word 88, word 108, word s_coinsc, word C_YELLOW, word 1
	mov al,[coins]
	xor ah,ah
	CALLP DrawNumber, word 160, word 108, ax, word 0, word 2, word C_YELLOW, word 1
	CALLP DrawStringC, word 138, word s_enter, word C_LTGREEN, word 1
	ret
DrawComplete:
	CALLP FillRect, word 0, word 0, word SCR_W, word SCR_H, word C_BLACK
	CALLP DrawBox, word 24, word 24, word 272, word 152, word C_GOLD, word C_NAVY
	CALLP DrawStringC, word 36, word s_complete, word C_GOLD, word 2
	CALLP DrawString, word 64, word 68, word s_scorel, word C_WHITE, word 1
	CALLP DrawNumber, word 176, word 68, word [lc_pre], word [lc_pre+2], word 6, word C_WHITE, word 1
	CALLP DrawString, word 64, word 84, word s_coinsl, word C_WHITE, word 1
	mov al,[coins]
	xor ah,ah
	CALLP DrawNumber, word 176, word 84, ax, word 0, word 2, word C_WHITE, word 1
	CALLP DrawString, word 64, word 100, word s_timel, word C_WHITE, word 1
	CALLP DrawNumber, word 152, word 100, word [time], word 0, word 3, word C_WHITE, word 1
	CALLP DrawString, word 184, word 100, word s_x50, word C_WHITE, word 1
	CALLP DrawString, word 64, word 116, word s_bonus, word C_YELLOW, word 1
	CALLP DrawNumber, word 176, word 116, word [lc_bonus], word 0, word 5, word C_YELLOW, word 1
	CALLP DrawString, word 64, word 132, word s_finall, word C_GOLD, word 1
	CALLP DrawNumber, word 176, word 132, word [score], word [score+2], word 6, word C_GOLD, word 1
	CALLP DrawStringC, word 156, word s_cont, word C_LTGREEN, word 1
	ret
psp_seg dw 0
fbseg dw 0
fontseg dw 0
fontoff dw 0
ticks dw 0
lastticks dw 0
chainacc db 0
e0flag db 0
oldint08 dd 0
oldint09 dd 0
state db 0
menuidx db 0
score dd 0
coins db 0
lives db 3
time dw 300
secacc dw 0
camx dw 0
hp db 1
invuln dw 0
chain db 0
onground db 1
facing db 0
pose db 0
animc db 0
jbuf db 0
prevfeet dw 0
hit_col dw 0
hit_row dw 0
dytimer dw 0
lltimer dw 0
winphase dw 0
wintimer dw 0
flagy dw 36
lc_pre dd 0
lc_bonus dw 0
t_ex dw 0
t_ey dw 0
t_mx dw 0
t_my dw 0
t_mh dw 0
t_x dw 0
t_y dw 0
t_off dw 0
t_tx0 dw 0
t_tx1 dw 0
t_ty1 dw 0
mario times E_SIZE db 0
keys times 128 db 0
keyp times 128 db 0
statetab dw St_Title, St_Playing, St_Paused, St_Dying, St_LifeLost
	dw St_Win, St_Complete, St_GameOver, St_Exit
stomptab dw 100,200,400,500,800,1000,2000,4000,5000,8000
marios dw spr_ms_stand, spr_ms_run, spr_ms_jump
mariob dw spr_mb_stand, spr_mb_run, spr_mb_jump
tilespr dw 0, spr_t_ground, spr_t_brick, spr_t_q, spr_t_q, spr_t_empty
	dw spr_t_pipetl, spr_t_pipetr, spr_t_pipebl, spr_t_pipebr, spr_t_stair
	dw spr_coin, spr_t_pole, spr_t_poletop, spr_t_castle, spr_t_batt
	dw spr_t_door, spr_t_doorb, spr_t_dirt
heartbits db 01100110b,11111111b,11111111b,11111111b,01111110b,00111100b,00011000b,00000000b
tilechars db ".GB?ME()[]So|Fc^Dd"
TILECHARS_LEN equ $-tilechars
charmap db '.',C_BLACK, 'R',C_RED, 'S',C_SKIN, 'N',C_DKBROWN, 'B',C_BLUE
	db 'K',C_SOLIDK, 'Y',C_YELLOW, 'W',C_WHITE, 'G',C_GRASS, 'g',C_PIPED
	db 'L',C_PIPEL, 'D',C_DIRT, 'm',C_BRICKD, 'r',C_BRICK, 'o',C_GOLD
	db 'q',C_QORANGE, 't',C_TAN, 'b',C_GBROWN, 'c',C_CREAM, 'u',C_UBROWN
	db 'P',C_PIPE, 'e',C_GREY
	db 0
palette db  0, 0, 0
	db 23,37,63
	db 63,63,63
	db 54,10, 0
	db 26,12, 0
	db 63,47,44
	db 0,22,62
	db 50,19, 3
	db 28,12, 0
	db 0,42, 0
	db 47,25, 5
	db 63,47, 0
	db 0,42, 0
	db 32,58, 4
	db 0,22, 0
	db 63,63, 0
	db 38,38,38
	db 63,38,14
	db 50,40,24
	db 40,21, 6
	db 63,57,40
	db 0, 0, 0
	db 38,25,10
	db 0, 0,16
	db 63,30, 0
	db 20,20,20
	db 0,50,50
	db 30,63,30
msg_nomem db "Not enough memory.",13,10,"$"
msg_bye db "Thanks for playing SUPER MARIO ENGINE.",13,10,"$"
s_score db "SCORE",0
s_coins db "COINS",0
s_world db "WORLD",0
s_w11 db "1-1",0
s_time db "TIME",0
s_lives db "LIVES",0
s_health db "HEALTH",0
s_x db "x",0
s_paused db "PAUSED",0
s_resume db "Press P to resume",0
s_super db "SUPER MARIO",0
s_engine db "E N G I N E",0
s_start db "START GAME",0
s_exit db "EXIT",0
s_arrow db ">",0
s_group db "Group #01 | Team Super Mario",0
s_worldline db "WORLD 1-1",0
s_gameover db "GAME OVER",0
s_final db "Final Score:",0
s_coinsc db "Coins:",0
s_enter db "Press ENTER for the title",0
s_complete db "LEVEL COMPLETE!",0
s_scorel db "SCORE",0
s_coinsl db "COINS    x",0
s_timel db "TIME LEFT",0
s_x50 db "x 50",0
s_bonus db "BONUS   +",0
s_finall db "FINAL SCORE",0
s_cont db "Press ENTER to continue",0
%macro ENEMY 3
	db %1, ES_IDLE
	dw ((%2)&255)<<8, (%2)>>8
	dw ((%3)&255)<<8, (%3)>>8
	dw 0, 0, 0
%endmacro
enemies_init:
	ENEMY ET_GOOMBA, 14*16, GROUND_Y
	ENEMY ET_GOOMBA, 26*16, GROUND_Y
	ENEMY ET_GOOMBA, 34*16, GROUND_Y
	ENEMY ET_GOOMBA, 48*16, GROUND_Y
	ENEMY ET_KOOPA,  31*16, GROUND_Y
	ENEMY ET_KOOPA,  46*16, GROUND_Y
	times 4*E_SIZE db 0
; ===== generated sprite data: 16 chars per row, '.' = transparent =====
spr_ms_stand:
	db "....RRRRR.......","...RRRRRRRRR....","...NNNSSKS......","..NSNSSSKSSS...."
	db "..NSNNSSSKSSS...","..NNSSSSKKKK....","....SSSSSSS.....","...RRBRRR......."
	db "..RRRBRRBRRR....",".RRRRBBBBRRRR...",".SSRBYBBYBRSS...",".SSSBBBBBBBSS..."
	db ".SSBBBBBBBBBSS..","...BBB..BBB.....","..NNN....NNN....",".NNNN....NNNN..."
spr_ms_run:
	db "......RRRRR.....",".....RRRRRRRRR..",".....NNNSSKS....","....NSNSSSKSSS.."
	db "....NSNNSSSKSSS.","....NNSSSSKKKK..","......SSSSSSS...",".....RRBRRRR...."
	db "....RRRBRRBRR...","...SSRRBBBBR....","..SSSBBBBYBB....","..SSBBBBBBBBB..."
	db "...BBBBBBBBBB...","...BBB..BBBB....","..NNN.....NNN...",".NNNN.....NNNN.."
spr_ms_jump:
	db ".........SS.....","....RRRRRSSS....","...RRRRRRRRRS...","...NNNSSKS.SS..."
	db "..NSNSSSKSSS....","..NSNNSSSKSSS...","..NNSSSSKKKK....","...RSSSSSSS....."
	db "..RRRBRRBR.NN...",".RRRRRBBBBNNN...","SSRRBBYBBBBNN...","SSSBBBBBBBBBB..."
	db ".SSBBBBBBBBBB...","..BBBB..BBBB....",".NNNN....NNN....","NNNNN....NNNN..."
spr_mb_stand:
	db "....RRRRR......."
	times 2 db "...RRRRRRRRR...."
	db "...NNNSSKS......","..NSNSSSKSSS....","..NSNNSSSKSSS...","..NNSSSSKKKK...."
	db "....SSSSSSS.....","...SSSSSSSSS....","..RRRBRRRBRR....",".RRRRBRRRBRRR..."
	db "RRRRRBBBBBRRRR..","SSRRBYBBYBRRSS..","SSSBBBBBBBBSSS..","SSBBBBBBBBBBSS.."
	times 2 db "..BBBBBBBBBB...."
	times 2 db ".BBBBBBBBBBBB..."
	times 2 db ".BBBB....BBBB..."
	times 3 db ".BBB......BBB..."
	db ".NNN......NNN..."
	times 4 db "NNNNN....NNNNN.."
	times 3 db "................"
spr_mb_run:
	db "......RRRRR....."
	times 2 db ".....RRRRRRRRR.."
	db ".....NNNSSKS....","....NSNSSSKSSS..","....NSNNSSSKSSS.","....NNSSSSKKKK.."
	db "......SSSSSSS...",".....SSSSSSSS...","....RRRBRRBRR...","...RRRRBRRBRRR.."
	db "..SSRRRBBBBRR...",".SSSRBYBBYBB....",".SSSBBBBBBBB....","..SSBBBBBBBBB..."
	times 2 db "....BBBBBBBBB..."
	times 2 db "...BBBBBBBBBB..."
	db "...BBBB..BBBB...","...BBB....BBB...","..BBB......BBB..","..BBB......NNN.."
	db ".NNN.....NNNNN..","NNNNN....NNNNN..","NNNNN....NNNN...","NNNN............"
	times 5 db "................"
spr_mb_jump:
	db ".........SS.....","....RRRRRSSS....","...RRRRRRRRRS...","...RRRRRRRRRSS.."
	db "...NNNSSKS..S...","..NSNSSSKSSS....","..NSNNSSSKSSS...","..NNSSSSKKKK...."
	db "...RSSSSSSS.....","..RRRBRRBRR.....",".RRRRRBBBBRNN...","SSRRBBYBBYBNNN.."
	db "SSSBBBBBBBBNN...","SSSBBBBBBBBB....",".SBBBBBBBBBB....","..BBBBBBBBBB...."
	db "..BBBBBBBBBBB...",".BBBBBBBBBBBB...",".BBBBB..BBBBB...",".BBBB....BBBB..."
	db "BBBB......BBB..."
	times 2 db "BBB.......BBB..."
	db "NNN.......NNNN.."
	times 2 db "NNNN.....NNNNN.."
	db "NNN.......NNNN.."
	times 5 db "................"
spr_goomba:
	db "................","......bbbb......","....bbbbbbbb....","...bbbbbbbbbb..."
	db "..bbKbbbbbbKbb..","..bbbKKbbKKbbb..",".bbWWWKbbKWWWbb.",".bbWKWKbbKWKWbb."
	db ".bbWWWbbbbWWWbb.",".bbbbbbbbbbbbbb.","..bbbbbbbbbbbb..","....cccccccc...."
	db "...ccccccccccc..","..KKKKccccKKKK..","..KKKKK..KKKKK..","...KKK....KKK..."
spr_goomba_flat:
	times 8 db "................"
	db "....bbbbbbbb....","..bbbbbbbbbbbb..",".bbWKbbbbbbKWbb.",".bbbbbbbbbbbbbb."
	db "..cccccccccccc..","..KKKKcccKKKK...","..KKKKK..KKKKK..","................"
spr_koopa:
	db "......YYY.......",".....YYYYY......","....YYKYYYY.....","....YYYYYYY....."
	db ".....YYYYY......","....gggggg......","...gGGggGGg.....","..gGGGGGGGGg...."
	db "..gGGggGGggGg...","..gGGGGGGGGGg...","..gGGggGGggGg...","...gGGGGGGGg...."
	db "....cccccc......","...YYY..YYY.....","..YYYY..YYYY....","..YYY....YYY...."
spr_shell:
	times 3 db "................"
	db "......gggg......","....ggGGGGgg....","...gGGGggGGGg...","..gGGggGGggGGg.."
	db "..gGGGGGGGGGGg..","..gGggGGGGggGg..","..gGGGGGGGGGGg..","...ggGGGGGGgg..."
	db "..cccggggggccc..",".ccKcccccccKccc.",".cccccccccccccc.","..cccccccccccc.."
	db "................"
spr_mush:
	db "................","......RRRR......","....RRWWWRRR....","...RWWWWWWWRR..."
	db "..RRWWWRRWWWRR..","..RWWWWRRWWWWR..",".RRWWWWRRWWWWRR.",".RRRWWRRRRWWRRR."
	db ".RRRRRRRRRRRRRR.","..cccKccccKccc..","....ccKccKcc....","....cccccccc...."
	db "....ccKccKcc....","....cccccccc....",".....cccccc.....","................"
spr_coin:
	db "................","......oooo......",".....oYYYYo.....","....oYYooYYo...."
	times 7 db "....oYoYYoYo...."
	db "....oYYooYYo....",".....oYYYYo.....","......oooo......"
	times 2 db "................"
spr_t_ground:
	db "LLLLLLLLLLLLLLLL"
	times 2 db "GGGGGGGGGGGGGGGG"
	db "gggggggggggggggg"
	times 2 db "DDDDDDDDDDDDDDDD"
	db "DDDDDDDDDDmmDDDD","DDDmmDDDDDDDDDDD"
	times 2 db "DDDDDDDDDDDDDDDD"
	db "DDDDDDDDDDDDDmDD","DDDDDDDmmDDDDDDD","DDDDDDDDDDDDDDDD","DDmmDDDDDDDDDDDD"
	db "DDDDDDDDDDDDmDDD","DDDDDDDDDDDDDDDD"
spr_t_dirt:
	db "DDDDDDDDDDDDDDDD","DDDDDDDDDDmmDDDD","DDDmmDDDDDDDDDDD"
	times 2 db "DDDDDDDDDDDDDDDD"
	db "DDDDDDDDDDDDDmDD","DDDDDDDmmDDDDDDD"
	times 2 db "DDDDDDDDDDDDDDDD"
	db "DDmmDDDDDDDDDDDD","DDDDDDDDDDDDmDDD"
	times 2 db "DDDDDDDDDDDDDDDD"
	db "DDDDDDmmDDDDDDmD"
	times 2 db "DDDDDDDDDDDDDDDD"
spr_t_brick:
	db "qqqqqqqKqqqqqqqq"
	times 2 db "rrrrrrrKrrrrrrrr"
	db "KKKKKKKKKKKKKKKK"
	times 3 db "rrrKrrrrrrrKrrrr"
	db "KKKKKKKKKKKKKKKK"
	times 3 db "rrrrrrrKrrrrrrrr"
	db "KKKKKKKKKKKKKKKK"
	times 3 db "rrrKrrrrrrrKrrrr"
	db "KKKKKKKKKKKKKKKK"
spr_t_q:
	db ".NNNNNNNNNNNNNN.","NqqqqqqqqqqqqqqN","NqNqqqqqqqqqqNqN","NqqqqqWWWWqqqqqN"
	db "NqqqqWWWWWWqqqqN","NqqqqWWqqWWqqqqN","NqqqqqqqqWWqqqqN","NqqqqqqqWWWqqqqN"
	db "NqqqqqqWWWqqqqqN","NqqqqqqWWqqqqqqN","NqqqqqqqqqqqqqqN"
	times 2 db "NqqqqqqWWqqqqqqN"
	db "NqNqqqqqqqqqqNqN","NqqqqqqqqqqqqqqN",".NNNNNNNNNNNNNN."
spr_t_empty:
	db ".NNNNNNNNNNNNNN.","NuuuuuuuuuuuuuuN","NuNuuuuuuuuuuNuN"
	times 10 db "NuuuuuuuuuuuuuuN"
	db "NuNuuuuuuuuuuNuN","NuuuuuuuuuuuuuuN",".NNNNNNNNNNNNNN."
spr_t_stair:
	db "cccccccccccccccN"
	times 2 db "cttttttttttttttN"
	db "cttNttttttttNttN"
	times 8 db "cttttttttttttttN"
	db "cttNttttttttNttN"
	times 2 db "cttttttttttttttN"
	db "NNNNNNNNNNNNNNNN"
spr_t_pipetl:
	db "KKKKKKKKKKKKKKKK"
	times 14 db "KLLLLPPPPPPPPPPP"
	db "KKKKKKKKKKKKKKKK"
spr_t_pipetr:
	db "KKKKKKKKKKKKKKKK"
	times 14 db "PPPPPPPPPPPPPggK"
	db "KKKKKKKKKKKKKKKK"
spr_t_pipebl:
	times 16 db ".KLLLPPPPPPPPPPP"
spr_t_pipebr:
	times 16 db "PPPPPPPPPPPPggK."
spr_t_pole:
	times 16 db ".......LG......."
spr_t_poletop:
	db ".......LG.......","......GGGG......",".....GLLGGG.....","....GLLLGGGg...."
	db "....GLLGGGGg....","....GGGGGGGg....","....GGGGGGgg....",".....GGGGgg....."
	db "......gggg......"
	times 7 db ".......LG......."
spr_t_castle:
	db "qqqqqqqKqqqqqqqq"
	times 2 db "rrrrrrrKrrrrrrrr"
	db "KKKKKKKKKKKKKKKK"
	times 3 db "rrrKrrrrrrrKrrrr"
	db "KKKKKKKKKKKKKKKK"
	times 3 db "rrrrrrrKrrrrrrrr"
	db "KKKKKKKKKKKKKKKK"
	times 3 db "rrrKrrrrrrrKrrrr"
	db "KKKKKKKKKKKKKKKK"
spr_t_batt:
	db "qqqq....qqqq...."
	times 2 db "rrrr....rrrr...."
	db "KKKK....KKKK...."
	times 3 db "rrrK....rrrK...."
	db "KKKK....KKKK...."
	times 3 db "rrrrrrrKrrrrrrrr"
	db "KKKKKKKKKKKKKKKK"
	times 3 db "rrrKrrrrrrrKrrrr"
	db "KKKKKKKKKKKKKKKK"
spr_t_door:
	db "qqqqqqqKqqqqqqqq","rrrrrrrKKrrrrrrr","rrrrrrKKKKrrrrrr","KKKKKKKKKKKKKKKK"
	times 3 db "rrrKKKKKKKKKrrrr"
	db "KKKKKKKKKKKKKKKK"
	times 3 db "rrrrKKKKKKKKrrrr"
	db "KKKKKKKKKKKKKKKK"
	times 3 db "rrrKKKKKKKKKrrrr"
	db "KKKKKKKKKKKKKKKK"
spr_t_doorb:
	db "qqqqKKKKKKKKqqqq"
	times 2 db "rrrrKKKKKKKKrrrr"
	db "KKKKKKKKKKKKKKKK"
	times 3 db "rrrKKKKKKKKKrrrr"
	db "KKKKKKKKKKKKKKKK"
	times 3 db "rrrrKKKKKKKKrrrr"
	db "KKKKKKKKKKKKKKKK"
	times 3 db "rrrKKKKKKKKKrrrr"
	db "KKKKKKKKKKKKKKKK"
; ===== level map (60 x 12), one string per row. Legend in tilechars =====
levelsrc:
	times 2 db "............................................................"
	db ".......................................................F...."
	db "................ooo....................................|...."
	db "................BBB....................................|...."
	db "...............................................ooo.....|...."
	db "..........................................ooo........S.|.^^^"
	db "......?..M.....B?B?B.oooo.......BMB?B.()............SS.|.ccc"
	db "...ooo.....................().........[]...........SSS.|.cDc"
	db "...........................[].........[]..........SSSS.S.cdc"
	times 2 db "GGGGGGGGGGGGGGGGGGGGGG..GGGGGGGGGGGGGGGGGG...GGGGGGGGGGGGGGG"
; ---- BSS : uninitialised tables placed right after the image (not stored in MARIO.COM) ----
bss_start:
absolute bss_start
ctab resb 128
omap resb MAP_SIZE
wmap resb MAP_SIZE
enemies resb E_COUNT*E_SIZE
fx resb 32
bss_end: