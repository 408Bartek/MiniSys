; MEMUSE - walks the MiniSys memory chain and draws it
%include "lib/minisys.inc"
        HEADER s_title

entry:  push cs
        pop es
        cmp al, EV_INIT
        je .i
        cmp al, EV_PAINT
        je .p
        cmp al, EV_CLICK
        je .c
        retf
.i:     call gui_init
        mov ax, [g_fh]
        add ax, 6
        mov [btn+6], ax
        mov bx, [g_scrh]
        sub bx, ax
        sub bx, 8
        mov [btn+2], bx
        retf
.p:     call paint
        retf
.c:     mov si, btn
        call gui_hit
        jnc .x
        mov al, 1
        call gui_button
        call paint
.x:     retf

paint:  mov cx, [g_top]
        mov di, [g_scrh]
        sub di, cx
        xor bx, bx
        mov si, 640
        call gui_clear
        mov ax, [g_top]
        add ax, 4
        mov [y], ax
        mov word [sum], 0
        mov word [freep], 0
        mov word [usedp], 0
        mov word [big], 0
        xor bx, bx
.w:     mov di, name
        API SYS_MEMWALK
        mov [walk], ax
        mov ax, cx
        inc ax                  ; header paragraph
        add [sum], ax
        or dl, dl
        jnz .used
        add [freep], cx
        cmp cx, [big]
        jbe .nx
        mov [big], cx
        jmp .nx
.used:  add [usedp], cx
.nx:    mov bx, [walk]
        or bx, bx
        jnz .w
        int 0x12                ; total in paragraphs = KB * 64
        mov cl, 6
        shl ax, cl
        mov [tot], ax
        sub ax, [sum]
        mov [kern], ax
        ; the bar: kernel black, programs grey, free white
        mov ax, [kern]
        call units
        mov [wk], ax
        mov ax, [usedp]
        call units
        mov [wa], ax
        mov cx, [y]
        mov di, [wk]
        mov ax, di
        shl ax, 1
        shl ax, 1
        shl ax, 1
        mov si, ax
        mov bx, 64
        mov di, 16
        mov al, BLACK
        API SYS_RECT
        mov bx, 8
        add bx, [wk]
        mov cx, [y]
        mov di, 16
        mov dl, [wa]
        mov si, grey
        API SYS_PATTERN
        mov bx, 63
        mov cx, [y]
        dec cx
        mov si, 514
        mov di, 18
        call gui_frame
        add word [y], 24
        mov ax, [tot]
        mov si, l_total
        mov bl, 3               ; no key square
        call row
        mov ax, [kern]
        mov si, l_kern
        mov bl, 0
        call row
        mov ax, [usedp]
        mov si, l_apps
        mov bl, 1
        call row
        mov ax, [freep]
        mov si, l_free
        mov bl, 2
        call row
        mov ax, [big]
        mov si, l_big
        mov bl, 3
        call row
        mov si, btn
        xor al, al
        jmp gui_button

units:  mov bx, 64              ; AX paragraphs -> bar bytes (at least 1)
        mul bx
        div word [tot]
        or ax, ax
        jnz .x
        inc ax
.x:     ret

row:    mov [lbl], si           ; AX = paragraphs, BL = key square
        mov [key], bl
        mov bx, 16
        mul bx
        mov di, num
        call putnum
        sub di, num
        mov [nlen], di
        cmp byte [key], 3
        je .t
        mov al, BLACK
        RECT 64, [y], 16, [g_fh], BLACK
        cmp byte [key], 0
        je .t
        mov ax, [y]
        inc ax
        mov di, [g_fh]
        sub di, 2
        cmp byte [key], 2
        jne .g
        RECT 65, ax, 14, di, WHITE
        jmp .t
.g:     mov cx, ax
        mov bx, 8
        mov dl, 2
        mov si, grey
        API SYS_PATTERN
.t:     TEXT [lbl], 96, [y], BLACK
        mov bx, [nlen]
        mov cl, 3
        shl bx, cl
        neg bx
        add bx, 496
        TEXT num, bx, [y], BLACK
        TEXT s_b, 504, [y], BLACK
        mov ax, [g_fh]
        add ax, 3
        add [y], ax
        ret

%include "lib/str.inc"
%include "lib/gui.inc"
grey    db 0xAA,0x55,0xAA,0x55,0xAA,0x55,0xAA,0x55
btn     dw 512, 0, 88, 0, s_ref
s_ref   db 'Refresh', 0
s_title db 'MEMUSE', 0
l_total db 'Conventional memory', 0
l_kern  db 'MiniSys kernel and BIOS area', 0
l_apps  db 'Programs', 0
l_free  db 'Free', 0
l_big   db 'Largest free block', 0
s_b     db 'bytes', 0
image_end:
        absolute image_end
%include "lib/gui_bss.inc"
tot     resw 1
kern    resw 1
walk    resw 1
freep   resw 1
usedp   resw 1
big     resw 1
sum     resw 1
wk      resw 1
wa      resw 1
y       resw 1
lbl     resw 1
nlen    resw 1
key     resb 1
num     resb 12
name    resb 10
mem_end:
