; REVERSI - MiniSys. You play black, the computer plays white
%include "lib/minisys.inc"
        HEADER s_title
EDGE    equ 0xFF
BX0     equ 192                 ; board left edge

entry:  push cs
        pop es
        cmp al, EV_INIT
        je init
        cmp al, EV_PAINT
        je .p
        cmp al, EV_CLICK
        je click
        retf
.p:     call paint
        retf

init:   call gui_init
        mov word [ch_], 32
        cmp word [g_scrh], 200
        jne .h
        mov word [ch_], 20
.h:     mov ax, [g_top]
        add ax, 2
        mov [by0], ax
        mov [newbtn+2], ax
        mov ax, [g_fh]
        add ax, 6
        mov [newbtn+6], ax
        call reset
        retf

; the board is 10 x 10 with a border: 0 empty, 1 black, 2 white
reset:  xor bx, bx
.c:     mov ax, bx
        mov dl, 10
        div dl                  ; AL row, AH column
        or al, al
        jz .e
        cmp al, 9
        je .e
        or ah, ah
        jz .e
        cmp ah, 9
        je .e
        mov byte [board+bx], 0
        jmp .n
.e:     mov byte [board+bx], EDGE
.n:     inc bx
        cmp bx, 100
        jb .c
        mov byte [board+44], 2
        mov byte [board+55], 2
        mov byte [board+45], 1
        mov byte [board+54], 1
        mov word [msg], s_your
        ret

; BX = square, AL = colour, AH = 1 to really flip -> CX = discs turned
try:    xor cx, cx
        cmp byte [board+bx], 0
        jne .x
        mov [col], al
        mov [doit], ah
        mov word [di_], 0
.d:     mov si, [di_]
        mov di, [dirs+si]
        mov si, bx
        xor dx, dx              ; DX = run length
.r:     add si, di
        mov al, [board+si]
        or al, al
        jz .next
        cmp al, EDGE
        je .next
        cmp al, [col]
        je .end
        inc dx
        jmp .r
.end:   add cx, dx
        cmp byte [doit], 0
        je .next
        or dx, dx
        jz .next
        mov al, [col]
.f:     sub si, di
        mov [board+si], al
        dec dx
        jnz .f
.next:  add word [di_], 2
        cmp word [di_], 16
        jb .d
        cmp byte [doit], 0
        je .x
        jcxz .x
        mov al, [col]
        mov [board+bx], al
.x:     ret

canmove:                        ; AL = colour -> CF set if it has a move
        mov [who], al
        mov bx, 11
.n:     mov al, [who]
        xor ah, ah
        call try
        or cx, cx
        jnz .y
        inc bx
        cmp bx, 89
        jb .n
        clc
        ret
.y:     stc
        ret

; the computer: most discs, loves corners and edges, shy next to corners
think:  mov word [best], 0x8000
        mov word [pick], 0
        mov bx, 11
.n:     mov al, 2
        xor ah, ah
        call try
        or cx, cx
        jz .nx
        mov al, [weight+bx-11]
        cbw
        add ax, cx
        cmp ax, [best]
        jle .nx
        mov [best], ax
        mov [pick], bx
.nx:    inc bx
        cmp bx, 89
        jb .n
        mov bx, [pick]
        or bx, bx
        jz .none
        mov ax, 0x0102
        call try
        stc
        ret
.none:  clc
        ret

reply:  call think              ; white answers until black can move
        mov al, 1
        call canmove
        jc .you
        mov al, 2
        call canmove
        jc reply
        call count
        mov word [msg], s_win
        mov ax, [black]
        cmp ax, [white]
        ja .d
        mov word [msg], s_lose
        jb .d
        mov word [msg], s_draw
.d:     ret
.you:   mov word [msg], s_your
        ret

count:  xor ax, ax
        mov [black], ax
        mov [white], ax
        mov bx, 11
.n:     cmp byte [board+bx], 1
        jne .w
        inc word [black]
.w:     cmp byte [board+bx], 2
        jne .x
        inc word [white]
.x:     inc bx
        cmp bx, 89
        jb .n
        ret

paint:  call app_clear
        mov byte [i], 0
.g:     mov al, [i]             ; nine lines each way
        xor ah, ah
        mul word [ch_]
        add ax, [by0]
        RECT BX0, ax, 257, 1, BLACK
        mov al, [i]
        xor ah, ah
        mov cl, 5
        shl ax, cl
        add ax, BX0
        mov di, [ch_]
        shl di, 1
        shl di, 1
        shl di, 1
        inc di
        RECT ax, [by0], 1, di, BLACK
        inc byte [i]
        cmp byte [i], 9
        jb .g
        mov si, newbtn
        xor al, al
        call gui_button
discs:  mov word [sq], 11
.n:     mov bx, [sq]
        mov al, [board+bx]
        cmp al, 1
        jb .nx
        cmp al, 2
        ja .nx
        mov si, ic_black
        cmp al, 2
        jne .i
        mov si, ic_white
.i:     mov [pic], si
        mov ax, [sq]
        mov dl, 10
        div dl                  ; AL row, AH column
        mov bl, ah
        dec bl
        xor bh, bh
        shl bx, 1
        shl bx, 1
        add bx, BX0/8+1
        dec al
        xor ah, ah
        mul word [ch_]
        add ax, [by0]
        mov cx, [ch_]
        sub cx, [g_ih]
        shr cx, 1
        add cx, ax
        mov si, [pic]
        xor dl, dl
        call gui_icon
.nx:    inc word [sq]
        cmp word [sq], 89
        jb .n
status: call count
        mov cx, [by0]
        add cx, 40
        mov di, [g_fh]
        add di, 3
        mov ax, di
        shl di, 1
        add di, ax
        RECT 464, cx, 176, di, WHITE
        mov si, s_black
        mov ax, [black]
        mov cx, [by0]
        add cx, 40
        call total
        mov si, s_white
        mov ax, [white]
        mov cx, [by0]
        add cx, 43
        add cx, [g_fh]
        call total
        mov cx, [by0]
        add cx, 46
        add cx, [g_fh]
        add cx, [g_fh]
        TEXT [msg], 464, cx, BLACK
        ret
total:  push cx                 ; label SI, number AX, line CX
        mov di, line
        push ax
        call puts
        pop ax
        xor dx, dx
        call putnum
        pop cx
        TEXT line, 464, cx, BLACK
        ret

click:  mov [mx], bx
        mov [my], cx
        mov si, newbtn
        call gui_hit
        jnc .b
        mov si, newbtn
        mov al, 1
        call gui_button
        call reset
        call paint
        retf
.b:     mov ax, [mx]
        sub ax, BX0
        cmp ax, 256
        jae .x
        mov cl, 5
        shr ax, cl
        mov bx, ax
        mov ax, [my]
        sub ax, [by0]
        jb .x
        xor dx, dx
        div word [ch_]
        cmp ax, 8
        jae .x
        mov dl, 10
        mul dl
        add bx, ax
        add bx, 11
        mov ax, 0x0101
        call try
        jcxz .x
        call reply
        call discs
.x:     retf

%include "lib/str.inc"
%include "lib/gui.inc"
%include "lib/app.inc"
dirs    dw -11, -10, -9, -1, 1, 9, 10, 11
; 8 rows of the board, with the two border squares in between
weight  db 90,-20,10, 5, 5,10,-20,90, 0, 0
        db -20,-40,-2,-2,-2,-2,-40,-20, 0, 0
        db 10,-2, 4, 1, 1, 4,-2,10, 0, 0
        db  5,-2, 1, 0, 0, 1,-2, 5, 0, 0
        db  5,-2, 1, 0, 0, 1,-2, 5, 0, 0
        db 10,-2, 4, 1, 1, 4,-2,10, 0, 0
        db -20,-40,-2,-2,-2,-2,-40,-20, 0, 0
        db 90,-20,10, 5, 5,10,-20,90
; 16x16, bit 1 = white
ic_black db 0xFF,0xFF,0xF8,0x1F,0xF0,0x0F,0xC0,0x03,0x80,0x01,0x80,0x01,0x80,0x01,0x80,0x01
         db 0x80,0x01,0x80,0x01,0x80,0x01,0x80,0x01,0xC0,0x03,0xF0,0x0F,0xF8,0x1F,0xFF,0xFF
ic_white db 0xFF,0xFF,0xF8,0x1F,0xF7,0xEF,0xCF,0xF3,0xBF,0xFD,0xBF,0xFD,0x7F,0xFE,0x7F,0xFE
         db 0x7F,0xFE,0x7F,0xFE,0xBF,0xFD,0xBF,0xFD,0xCF,0xF3,0xF7,0xEF,0xF8,0x1F,0xFF,0xFF
newbtn  dw 464, 0, 88, 0, s_new
s_new   db 'New', 0
s_black db 'You:      ', 0
s_white db 'Computer: ', 0
s_your  db 'Your move', 0
s_win   db 'You win!', 0
s_lose  db 'Computer wins', 0
s_draw  db 'A draw', 0
s_title db 'REVERSI', 0
image_end:
        absolute image_end
%include "lib/gui_bss.inc"
board   resb 100
ch_     resw 1
by0     resw 1
msg     resw 1
di_     resw 1
best    resw 1
pick    resw 1
black   resw 1
white   resw 1
sq      resw 1
pic     resw 1
mx      resw 1
my      resw 1
col     resb 1
doit    resb 1
who     resb 1
i       resb 1
line    resb 24
mem_end:
