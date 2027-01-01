; CALENDAR - MiniSys month view, 1900 to 2099
%include "lib/minisys.inc"
        HEADER s_title
GX      equ 128                 ; first column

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
        mov ax, [g_fh]          ; buttons go under the grid
        add ax, 5
        mov bx, ax
        shl ax, 1
        shl ax, 1
        shl ax, 1
        add ax, bx
        add ax, [g_top]
        add ax, 10
        mov bx, btns
.b:     mov [bx+2], ax
        add bx, 10
        cmp word [bx], 0xFFFF
        jne .b
        call today
        retf

today:  mov word [year], 1986   ; machines without a clock chip
        mov byte [month], 1
        mov byte [day], 0
        xor cx, cx
        xor dx, dx
        mov ah, 4
        int 0x1A                ; CX = year, DH month, DL day, all BCD
        jc .x
        cmp ch, 0x19
        jb .x
        cmp ch, 0x20
        ja .x
        mov al, ch
        call bcd
        mov bl, 100
        mul bl
        mov si, ax
        mov al, cl
        call bcd
        xor ah, ah
        add ax, si
        mov [year], ax
        mov [tyear], ax
        mov al, dh
        call bcd
        mov [month], al
        mov [tmonth], al
        mov al, dl
        call bcd
        mov [day], al
.x:     ret
bcd:    mov ah, al
        and al, 15
        push cx
        mov cl, 4
        shr ah, cl
        pop cx
        aad
        ret

; AL = weekday (0 Sunday) of the 1st of [month] [year]
first:  mov ax, [year]
        cmp byte [month], 3
        jae .y
        dec ax
.y:     mov bx, ax              ; y + y/4 - y/100 + y/400
        mov si, ax
        shr ax, 1
        shr ax, 1
        add bx, ax
        mov ax, si
        xor dx, dx
        mov cx, 100
        div cx
        sub bx, ax
        mov ax, si
        xor dx, dx
        mov cx, 400
        div cx
        add bx, ax
        mov al, [month]
        xor ah, ah
        mov si, ax
        mov al, [shift+si-1]
        add ax, bx
        inc ax
        xor dx, dx
        mov cx, 7
        div cx
        mov al, dl
        ret

length: mov al, [month]         ; AL = days in the month
        xor ah, ah
        mov si, ax
        mov al, [days+si-1]
        cmp byte [month], 2
        jne .x
        test word [year], 3
        jnz .x
        cmp word [year], 1900
        je .x
        mov al, 29
.x:     ret

paint:  call app_clear
        mov si, btns
        call gui_buttons
month_: mov cx, [g_top]
        inc cx
        mov ax, [g_fh]
        add ax, 5
        mov [rh], ax
        shl ax, 1
        shl ax, 1
        shl ax, 1
        mov di, ax
        add di, 2
        RECT 0, cx, 640, di, WHITE
        mov al, [month]
        xor ah, ah
        dec ax
        mov bl, 10
        mul bl
        add ax, names
        mov si, ax
        mov di, line
        call puts
        mov al, ' '
        stosb
        mov ax, [year]
        xor dx, dx
        call putnum
        mov cx, [g_top]
        add cx, 3
        mov si, line
        mov bx, 272
        mov al, BLACK
        mov dl, 1
        API SYS_TEXT
        mov cx, [g_top]
        add cx, [rh]
        add cx, 3
        TEXT s_week, GX+8, cx, BLACK
        mov cx, [g_top]
        add cx, [rh]
        add cx, [rh]
        RECT GX, cx, 392, 1, BLACK
        call first
        mov [colm], al
        call length
        mov [len_], al
        mov ax, [g_top]
        add ax, [rh]
        add ax, [rh]
        add ax, 3
        mov [py], ax
        mov byte [n], 1
.d:     mov al, [colm]
        xor ah, ah
        mov bl, 56
        mul bl
        add ax, GX+16
        mov [px], ax
        mov byte [ink_], BLACK
        mov al, [n]             ; today is shown inverted
        cmp al, [day]
        jne .t
        mov ax, [year]
        cmp ax, [tyear]
        jne .t
        mov al, [month]
        cmp al, [tmonth]
        jne .t
        mov byte [ink_], WHITE
        mov bx, [px]
        sub bx, 8
        mov di, [g_fh]
        inc di
        RECT bx, [py], 32, di, BLACK
.t:     mov al, [n]
        xor ah, ah
        xor dx, dx
        mov di, line
        cmp al, 10
        jae .two
        mov byte [di], ' '
        inc di
.two:   call putnum
        TEXT line, [px], [py], [ink_]
        inc byte [colm]
        cmp byte [colm], 7
        jb .nx
        mov byte [colm], 0
        mov ax, [rh]
        add [py], ax
.nx:    inc byte [n]
        mov al, [n]
        cmp al, [len_]
        jbe .d
        ret

step:   cmp al, 0               ; AL: 0 year back 1 month back 2 on 3 year on
        je .yb
        cmp al, 1
        je .mb
        cmp al, 2
        je .mf
        cmp al, 3
        jne .x
        cmp word [year], 2099
        jae .x
        inc word [year]
        jmp month_
.yb:    cmp word [year], 1900
        jbe .x
        dec word [year]
        jmp month_
.mb:    cmp byte [month], 1
        jbe .pm
        dec byte [month]
        jmp month_
.pm:    cmp word [year], 1900
        jbe .x
        dec word [year]
        mov byte [month], 12
        jmp month_
.mf:    cmp byte [month], 12
        jae .nm
        inc byte [month]
        jmp month_
.nm:    cmp word [year], 2099
        jae .x
        inc word [year]
        mov byte [month], 1
        jmp month_
.x:     ret

click:  mov si, btns
        call app_click
        cmp al, 0xFF
        je .x
        call step
.x:     retf
key:    mov al, 1
        cmp bh, 0x4B            ; arrows: left/right month, up/down year
        je .s
        mov al, 2
        cmp bh, 0x4D
        je .s
        mov al, 0
        cmp bh, 0x48
        je .s
        mov al, 3
        cmp bh, 0x50
        je .s
        retf
.s:     call step
        retf

%include "lib/str.inc"
%include "lib/gui.inc"
%include "lib/app.inc"
btns    dw 128, 0, 88, 0, s_yb
        dw 232, 0, 88, 0, s_mb
        dw 336, 0, 88, 0, s_mf
        dw 440, 0, 80, 0, s_yf
        dw 0xFFFF
s_yb    db '<< Year', 0
s_mb    db '< Month', 0
s_mf    db 'Month >', 0
s_yf    db 'Year >>', 0
shift   db 0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4
days    db 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31
names   db 'January', 0, 0, 0
        db 'February', 0, 0
        db 'March', 0, 0, 0, 0, 0
        db 'April', 0, 0, 0, 0, 0
        db 'May', 0, 0, 0, 0, 0, 0, 0
        db 'June', 0, 0, 0, 0, 0, 0
        db 'July', 0, 0, 0, 0, 0, 0
        db 'August', 0, 0, 0, 0
        db 'September', 0
        db 'October', 0, 0, 0
        db 'November', 0, 0
        db 'December', 0, 0
s_week  db 'Sun    Mon    Tue    Wed    Thu    Fri    Sat', 0
s_title db 'CALENDAR', 0
tyear   dw 0
tmonth  db 0
image_end:
        absolute image_end
%include "lib/gui_bss.inc"
year    resw 1
py      resw 1
px      resw 1
rh      resw 1
month   resb 1
day     resb 1
colm    resb 1
len_    resb 1
n       resb 1
ink_    resb 1
line    resb 24
mem_end:
