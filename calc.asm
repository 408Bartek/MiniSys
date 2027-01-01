; CALC - MiniSys desk calculator (whole numbers up to 999,999,999)
%include "lib/minisys.inc"
        HEADER s_title
DX0     equ 200                 ; display and keypad left edge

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

init:   mov si, btns
        call app_buttons
        mov ax, [g_top]         ; app_buttons gave every row the same y
        add ax, [g_fh]
        add ax, 14
        mov dx, [g_fh]
        add dx, 10              ; row step
        mov si, btns
        xor cx, cx
.r:     mov [si+2], ax
        add si, 10
        inc cx
        test cl, 3
        jnz .r
        add ax, dx
        cmp cl, 20
        jb .r
        retf

paint:  call app_clear
        mov si, btns
        call gui_buttons
display:
        mov cx, [g_top]
        add cx, 4
        mov di, [g_fh]
        add di, 6
        RECT DX0, cx, 248, di, WHITE
        mov bx, DX0
        mov cx, [g_top]
        add cx, 4
        mov si, 248
        mov di, [g_fh]
        add di, 6
        call gui_frame
        mov di, line
        cmp byte [err], 0
        je .num
        mov si, s_error
        call puts
        jmp .show
.num:   mov ax, [cur]
        mov dx, [cur+2]
        or dx, dx
        jns .pos
        mov byte [di], '-'
        inc di
        call neg32
.pos:   call putnum
.show:  mov si, line            ; right aligned
        xor bx, bx
.l:     cmp byte [si+bx], 0
        je .d
        inc bx
        jmp .l
.d:     mov cl, 3
        shl bx, cl
        neg bx
        add bx, DX0+240
        mov cx, [g_top]
        add cx, 7
        TEXT line, bx, cx, BLACK
        ret

click:  mov si, btns
        call app_click
        cmp al, 0xFF
        je .x
        xor ah, ah
        mov si, ax
        mov al, [codes+si]
        call press
.x:     retf

key:    mov al, bl
        cmp al, 13
        jne .bs
        mov al, '='
.bs:    cmp al, 8
        jne .up
        call backspace
        retf
.up:    cmp al, 'a'
        jb .f
        cmp al, 'z'
        ja .f
        sub al, 32
.f:     call press
        retf

press:  cmp al, 'C'
        je clear
        cmp byte [err], 0
        jne .x
        cmp al, '0'
        jb .op
        cmp al, '9'
        jbe digit
        cmp al, '='
        je equals
        cmp al, 'N'
        je negate
        cmp al, 'R'
        je recall
        cmp al, 'M'
        je memadd
        cmp al, 'Z'
        je memclr
.x:     ret
.op:    cmp al, '+'
        je operator
        cmp al, '-'
        je operator
        cmp al, '*'
        je operator
        cmp al, '/'
        je operator
        ret

clear:  xor ax, ax
        mov [cur], ax
        mov [cur+2], ax
        mov [acc], ax
        mov [acc+2], ax
        mov [op], al
        mov [err], al
        mov byte [fresh], 1
        mov byte [typed], 0
        jmp display

digit:  sub al, '0'
        xor ah, ah
        mov [d], ax
        cmp byte [fresh], 0
        je .add
        mov word [cur], 0
        mov word [cur+2], 0
        mov byte [fresh], 0
.add:   mov byte [typed], 1
        mov ax, [cur]
        mov dx, [cur+2]
        mov si, dx              ; SI keeps the sign
        or dx, dx
        jns .p
        call neg32
.p:     cmp dx, 0x05F5          ; 99,999,999 is the last that can grow
        ja .x
        jne .m
        cmp ax, 0xE0FF
        ja .x
.m:     mov bx, ax              ; DX:AX * 10 + digit
        mov cx, dx
        shl ax, 1
        rcl dx, 1
        shl ax, 1
        rcl dx, 1
        add ax, bx
        adc dx, cx
        shl ax, 1
        rcl dx, 1
        add ax, [d]
        adc dx, 0
        or si, si
        jns .s
        call neg32
.s:     mov [cur], ax
        mov [cur+2], dx
        jmp display
.x:     ret

backspace:
        cmp byte [err], 0
        jne .x
        cmp byte [typed], 0
        je .x
        mov ax, [cur]
        mov dx, [cur+2]
        mov si, dx
        or dx, dx
        jns .p
        call neg32
.p:     mov bx, 10
        mov cx, ax
        mov ax, dx
        xor dx, dx
        div bx
        xchg ax, cx
        div bx
        mov dx, cx
        or si, si
        jns .s
        call neg32
.s:     mov [cur], ax
        mov [cur+2], dx
        jmp display
.x:     ret

negate: mov ax, [cur]
        mov dx, [cur+2]
        call neg32
        mov [cur], ax
        mov [cur+2], dx
        mov byte [typed], 1
        jmp display
recall: mov ax, [mem]
        mov [cur], ax
        mov ax, [mem+2]
        mov [cur+2], ax
        mov byte [typed], 1
        mov byte [fresh], 1
        jmp display
memadd: mov ax, [mem]
        mov dx, [mem+2]
        add ax, [cur]
        adc dx, [cur+2]
        call inrange
        jc .x
        mov [mem], ax
        mov [mem+2], dx
.x:     mov byte [fresh], 1
        ret
memclr: mov word [mem], 0
        mov word [mem+2], 0
        ret

operator:
        push ax
        cmp byte [op], 0
        je .keep
        cmp byte [typed], 0
        je .set
        call eval
.keep:  mov ax, [cur]
        mov [acc], ax
        mov ax, [cur+2]
        mov [acc+2], ax
.set:   pop ax
        cmp byte [err], 0
        jne .d
        mov [op], al
.d:     mov byte [fresh], 1
        mov byte [typed], 0
        jmp display

equals: cmp byte [op], 0
        je .d
        call eval
        mov byte [op], 0
.d:     mov byte [fresh], 1
        mov byte [typed], 0
        jmp display

eval:   mov ax, [acc]           ; cur = acc op cur
        mov dx, [acc+2]
        mov bx, [cur]
        mov cx, [cur+2]
        cmp byte [op], '+'
        jne .sub
        add ax, bx
        adc dx, cx
        jmp .done
.sub:   cmp byte [op], '-'
        jne .md
        sub ax, bx
        sbb dx, cx
        jmp .done
.md:    mov byte [sign], 0      ; multiply and divide work on magnitudes
        or dx, dx
        jns .a
        call neg32
        xor byte [sign], 1
.a:     or cx, cx
        jns .b
        xchg ax, bx
        xchg dx, cx
        call neg32
        xchg ax, bx
        xchg dx, cx
        xor byte [sign], 1
.b:     cmp byte [op], '*'
        jne .div
        or dx, dx
        jz .m1
        or cx, cx
        jnz .bad
        xchg ax, bx             ; make CX:BX the big one
        xchg dx, cx
.m1:    mov si, ax              ; SI = small factor, CX:BX the other
        mov ax, cx
        mul si
        or dx, dx
        jnz .bad
        mov di, ax              ; high word so far
        mov ax, bx
        mul si
        add dx, di
        jc .bad
        js .bad
        jmp .sg
.div:   mov si, bx
        or si, cx
        jz .bad
        xor si, si              ; DI:SI = remainder
        xor di, di
        mov byte [n], 32
.dl:    shl ax, 1
        rcl dx, 1
        rcl si, 1
        rcl di, 1
        cmp di, cx
        jb .dn
        ja .ds
        cmp si, bx
        jb .dn
.ds:    sub si, bx
        sbb di, cx
        inc ax
.dn:    dec byte [n]
        jnz .dl
.sg:    cmp byte [sign], 0
        je .done
        call neg32
.done:  call inrange
        jc .bad
        mov [cur], ax
        mov [cur+2], dx
        ret
.bad:   mov byte [err], 1
        ret

neg32:  neg dx
        neg ax
        sbb dx, 0
        ret

inrange:                        ; CF if |DX:AX| > 999,999,999
        push ax
        push dx
        or dx, dx
        jns .p
        call neg32
.p:     cmp dx, 0x3B9A
        ja .no
        jne .ok
        cmp ax, 0xC9FF
        ja .no
.ok:    pop dx
        pop ax
        clc
        ret
.no:    pop dx
        pop ax
        stc
        ret

%include "lib/str.inc"
%include "lib/gui.inc"
%include "lib/app.inc"
codes   db 'ZRMC789/456*123-0N=+'
btns:
%assign row 0
%rep 5
        dw DX0, 0, 56, 0, l_%+row%+_0
        dw DX0+64, 0, 56, 0, l_%+row%+_1
        dw DX0+128, 0, 56, 0, l_%+row%+_2
        dw DX0+192, 0, 56, 0, l_%+row%+_3
%assign row row+1
%endrep
        dw 0xFFFF
l_0_0   db 'MC', 0
l_0_1   db 'MR', 0
l_0_2   db 'M+', 0
l_0_3   db 'C', 0
l_1_0   db '7', 0
l_1_1   db '8', 0
l_1_2   db '9', 0
l_1_3   db '/', 0
l_2_0   db '4', 0
l_2_1   db '5', 0
l_2_2   db '6', 0
l_2_3   db '*', 0
l_3_0   db '1', 0
l_3_1   db '2', 0
l_3_2   db '3', 0
l_3_3   db '-', 0
l_4_0   db '0', 0
l_4_1   db '+/-', 0
l_4_2   db '=', 0
l_4_3   db '+', 0
s_error db 'Error', 0
s_title db 'CALC', 0
op      db 0
err     db 0
fresh   db 1
typed   db 0
image_end:
        absolute image_end
%include "lib/gui_bss.inc"
cur     resd 1
acc     resd 1
mem     resd 1
d       resw 1
sign    resb 1
n       resb 1
line    resb 24
mem_end:
