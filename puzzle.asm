; PUZZLE - MiniSys sliding fifteen puzzle
%include "lib/minisys.inc"
        HEADER s_title

entry:  push cs
        pop es
        cmp al, EV_INIT
        je init
        cmp al, EV_PAINT
        je .p
        cmp al, EV_CLICK
        je click
        cmp al, EV_KEY
        je key
        retf
.p:     call paint
        retf

init:   call gui_init
        mov word [th_], 32
        cmp word [g_scrh], 200
        jne .h
        mov word [th_], 24
.h:     mov ax, [g_top]
        add ax, 8
        mov [by0], ax
        mov si, newbtn
        mov [si+2], ax
        mov ax, [g_fh]
        add ax, 6
        mov [si+6], ax
        xor bx, bx              ; place the 16 cells
        mov si, cells
.c:     mov ax, bx
        and ax, 3
        mov cl, 6
        shl ax, cl
        add ax, 144
        mov [si], ax
        mov ax, bx
        shr ax, 1
        shr ax, 1
        mov dx, [th_]
        add dx, 6
        mul dx
        add ax, [by0]
        mov [si+2], ax
        mov word [si+4], 56
        mov ax, [th_]
        mov [si+6], ax
        add si, 10
        inc bx
        cmp bx, 16
        jb .c
        API SYS_TICKS
        or ax, 1
        mov [seed], ax
        call shuffle
        retf

shuffle:                        ; random legal moves from solved
        xor bx, bx
.s:     mov al, bl
        inc al
        and al, 15
        mov [board+bx], al
        inc bx
        cmp bx, 16
        jb .s
        mov byte [hole], 15
        mov word [k], 400
.m:     call rand
        mov cl, 7
        shr ax, cl
        and al, 3
        call slide
        dec word [k]
        jnz .m
        mov word [moves], 0
        mov byte [won], 0
        ret

rand:   mov ax, [seed]
        mov dx, ax
        mov cl, 7
        shl dx, cl
        xor ax, dx
        mov dx, ax
        mov cl, 9
        shr dx, cl
        xor ax, dx
        mov dx, ax
        mov cl, 8
        shl dx, cl
        xor ax, dx
        mov [seed], ax
        ret

; AL: 0 up 1 down 2 left 3 right (which way a tile moves). CF if none can
slide:  mov bl, [hole]
        xor bh, bh
        mov si, bx
        cmp al, 0
        jne .d
        cmp bl, 12
        jae .no
        add si, 4
        jmp .go
.d:     cmp al, 1
        jne .l
        cmp bl, 4
        jb .no
        sub si, 4
        jmp .go
.l:     mov ah, bl
        and ah, 3
        cmp al, 2
        jne .r
        cmp ah, 3
        je .no
        inc si
        jmp .go
.r:     or ah, ah
        jz .no
        dec si
.go:    mov al, [board+si]
        mov [board+bx], al
        mov byte [board+si], 0
        mov ax, si
        mov [hole], al
        mov [from], bl
        clc
        ret
.no:    stc
        ret

move:   cmp byte [won], 0       ; AL = direction, by the player
        jne .x
        call slide
        jc .x
        inc word [moves]
        mov al, [from]
        call cell
        mov al, [hole]
        call cell
        xor bx, bx
.w:     mov al, bl
        inc al
        and al, 15
        cmp [board+bx], al
        jne .n
        inc bx
        cmp bx, 16
        jb .w
        mov byte [won], 1
.n:     call status
.x:     ret

cell:   xor ah, ah              ; draw cell AL
        mov bx, ax
        mov cl, 10
        mul cl
        mov si, ax
        add si, cells
        mov al, [board+bx]
        or al, al
        jnz .t
        mov bx, [si]
        mov cx, [si+2]
        mov di, [si+6]
        mov si, 56
        jmp gui_clear
.t:     push si
        aam                     ; AH = tens, AL = units
        xchg al, ah
        add ax, '00'
        cmp al, '0'
        jne .two
        mov al, ah
        xor ah, ah
.two:   mov [label], ax
        mov byte [label+2], 0
        pop si
        mov word [si+8], label
        xor al, al
        jmp gui_button

paint:  call app_clear
        mov byte [i], 0
.c:     mov al, [i]
        call cell
        inc byte [i]
        cmp byte [i], 16
        jb .c
        mov si, newbtn
        xor al, al
        call gui_button
status: mov cx, [by0]
        add cx, 40
        mov di, [g_fh]
        add di, di
        add di, 8
        RECT 440, cx, 136, di, WHITE
        mov di, line
        mov si, s_moves
        call puts
        mov ax, [moves]
        xor dx, dx
        call putnum
        mov cx, [by0]
        add cx, 40
        TEXT line, 440, cx, BLACK
        cmp byte [won], 0
        je .x
        mov cx, [by0]
        add cx, 44
        add cx, [g_fh]
        TEXT s_won, 440, cx, BLACK
.x:     ret

click:  mov [mx], bx
        mov [my], cx
        mov si, newbtn
        call gui_hit
        jnc .t
        mov al, 1
        mov si, newbtn
        call gui_button
        call shuffle
        call paint
        retf
.t:     mov bx, [mx]
        mov cx, [my]
        mov si, cells
        mov byte [i], 0
.n:     mov bx, [mx]
        call gui_hit
        jc .hit
        add si, 10
        inc byte [i]
        cmp byte [i], 16
        jb .n
        retf
.hit:   mov al, [i]             ; same row or column as the hole: slide there
        mov ah, al
        xor ah, [hole]
        test ah, 12
        jnz .col
        cmp al, [hole]
        je .out
        mov bl, 2               ; tiles move left
        ja .go
        mov bl, 3
        jmp .go
.col:   test ah, 3
        jnz .out
        cmp al, [hole]
        mov bl, 0               ; tiles move up
        ja .go
        mov bl, 1
.go:    mov [dir], bl
.g:     mov al, [dir]
        call move
        cmp byte [won], 0
        jne .out
        mov al, [i]
        cmp al, [hole]
        jne .g
.out:   retf

key:    mov al, 0
        cmp bh, 0x48
        je .m
        mov al, 1
        cmp bh, 0x50
        je .m
        mov al, 2
        cmp bh, 0x4B
        je .m
        mov al, 3
        cmp bh, 0x4D
        je .m
        retf
.m:     call move
        retf

%include "lib/str.inc"
%include "lib/gui.inc"
%include "lib/app.inc"
newbtn  dw 440, 0, 88, 0, s_new
s_new   db 'New', 0
s_moves db 'Moves: ', 0
s_won   db 'Solved!', 0
s_title db 'PUZZLE', 0
image_end:
        absolute image_end
%include "lib/gui_bss.inc"
cells   resw 80
board   resb 16
th_     resw 1
by0     resw 1
seed    resw 1
k       resw 1
moves   resw 1
mx      resw 1
my      resw 1
hole    resb 1
from    resb 1
won     resb 1
dir     resb 1
i       resb 1
label   resb 4
line    resb 24
mem_end:
