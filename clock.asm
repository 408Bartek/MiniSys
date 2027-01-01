; CLOCK - MiniSys alarm-clock style digital clock
%include "lib/minisys.inc"
        HEADER s_title
DGX     equ 128                 ; first digit

entry:  push cs
        pop es
        cmp al, EV_INIT
        je init
        cmp al, EV_PAINT
        je .p
        cmp al, EV_CLICK
        je click
        cmp al, EV_TICK
        je tick
        retf
.p:     call paint
        retf

init:   mov si, btns
        call app_buttons
        mov word [hgt], 100
        cmp word [g_scrh], 200
        jne .h
        mov word [hgt], 64
.h:     mov ax, [g_top]
        add ax, [hgt]
        add ax, 32
        mov [btns+2], ax
        mov [btns+12], ax
        mov [btns+22], ax
        retf

paint:  call app_clear
        mov di, shown           ; every digit needs drawing again
        mov ax, 0xFFFF
        mov cx, 3
        rep stosw
        mov bx, DGX-16
        mov cx, [g_top]
        add cx, 6
        mov si, 416
        mov di, [hgt]
        add di, 16
        call gui_frame
        mov si, btns
        call gui_buttons
        jmp show

tick:   call now
        cmp al, [last]
        je .x
        call show
.x:     retf

click:  mov si, btns
        call app_click
        cmp al, 0
        jne .m
        add word [offs], 60
        jmp .w
.m:     cmp al, 1
        jne .f
        inc word [offs]
        jmp .w
.f:     cmp al, 2
        jne .x
        xor byte [h12], 1
        call paint
        retf
.w:     cmp word [offs], 1440
        jb .s
        sub word [offs], 1440
.s:     call show
.x:     retf

; BIOS ticks since midnight -> [hh], [mm], AL = seconds
now:    xor ah, ah
        int 0x1A                ; CX:DX
        mov ax, dx              ; ticks * 5; a minute is 5462 of those
        mov dx, cx
        mov bx, ax
        mov si, dx
        shl ax, 1
        rcl dx, 1
        shl ax, 1
        rcl dx, 1
        add ax, bx
        adc dx, si
        mov bx, 5462
        div bx                  ; AX = minutes, DX = rest
        mov si, dx
        add ax, [offs]
        xor dx, dx
        mov bx, 1440
        div bx
        mov ax, dx
        mov bl, 60
        div bl
        mov [hh], al
        mov [mm], ah
        mov ax, si
        mov bl, 91
        div bl
        cmp al, 59
        jbe .s
        mov al, 59
.s:     ret

show:   call now
        mov [last], al
        mov [ss_], al
        mov al, [hh]
        cmp byte [h12], 0
        je .d
        cmp al, 12
        jb .am
        sub al, 12
.am:    or al, al
        jnz .d
        mov al, 12
.d:     mov word [x], DGX
        mov word [slot], shown
        call pair
        call colon
        mov al, [mm]
        call pair
        call colon
        mov al, [ss_]
        call pair
        mov cx, [g_top]
        add cx, [hgt]
        add cx, 24
        mov di, [g_fh]
        RECT 552, cx, 32, di, WHITE
        cmp byte [h12], 0
        je .r
        mov si, s_am
        cmp byte [hh], 12
        jb .a
        mov si, s_pm
.a:     mov cx, [g_top]
        add cx, [hgt]
        add cx, 8
        sub cx, [g_fh]
        TEXT si, 552, cx, BLACK
.r:     ret

pair:   xor ah, ah              ; AL = 0..99 at [x]
        mov bl, 10
        div bl
        push ax
        call digit
        pop ax
        mov al, ah
digit:  mov si, [slot]          ; AL = 0..9 as seven segments
        inc word [slot]
        cmp al, [si]
        jne .new
        add word [x], 56        ; unchanged: leave it alone (no flicker)
        ret
.new:   mov [si], al
        xor ah, ah
        mov si, ax
        mov al, [segs+si]
        mov [mask], al
        mov ax, [hgt]
        shr ax, 1
        mov [half], ax
        mov ax, [g_top]
        add ax, 14
        mov [y], ax
        mov byte [segn], 0
        mov di, [hgt]
        RECT [x], [y], 40, di, WHITE
.s:     mov al, [segn]
        mov ah, 10
        mul ah
        mov si, ax
        add si, shapes
        mov bx, [si]            ; x
        add bx, [x]
        mov cx, [si+2]          ; y in quarters of the height
        mov ax, [half]
        mul cx
        mov cl, 1
        shr ax, cl
        add ax, [y]
        mov [py], ax
        mov ax, [half]          ; height: 0 = a bar of 6 lines
        cmp word [si+6], 0
        jne .v
        mov ax, 6
.v:     mov di, ax
        shr byte [mask], 1      ; only lit segments are drawn
        jnc .skip
        mov al, BLACK
        mov si, [si+4]
        mov cx, [py]
        cmp byte [segn], 6       ; the middle bar sits on the centre line
        jne .b
        sub cx, 3
.b:     cmp byte [segn], 3
        jne .r
        sub cx, 6
.r:     API SYS_RECT
.skip:  inc byte [segn]
        cmp byte [segn], 7
        jb .s
        add word [x], 56
        ret

colon:  mov bx, [x]
        mov cx, [hgt]
        shr cx, 1
        shr cx, 1
        add cx, [g_top]
        add cx, 14
        mov [py], cx
        RECT bx, cx, 8, 6, BLACK
        mov cx, [hgt]
        shr cx, 1
        add cx, [py]
        RECT [x], cx, 8, 6, BLACK
        add word [x], 24
        ret

%include "lib/gui.inc"
%include "lib/app.inc"
; segments a..g: x, y (quarters of the half height), width, vertical
segs    db 0x3F, 0x06, 0x5B, 0x4F, 0x66, 0x6D, 0x7D, 0x07, 0x7F, 0x6F
shapes  dw 0,  0, 40, 0, 0
        dw 32, 0,  8, 1, 0
        dw 32, 2,  8, 1, 0
        dw 0,  4, 40, 0, 0
        dw 0,  2,  8, 1, 0
        dw 0,  0,  8, 1, 0
        dw 0,  2, 40, 0, 0
btns    dw 128, 0, 96, 0, s_hour
        dw 256, 0, 96, 0, s_min
        dw 384, 0, 96, 0, s_mode
        dw 0xFFFF
s_hour  db 'Hour +', 0
s_min   db 'Minute +', 0
s_mode  db '12/24', 0
s_am    db 'AM', 0
s_pm    db 'PM', 0
s_title db 'CLOCK', 0
offs    dw 0
h12     db 0
last    db 0
image_end:
        absolute image_end
%include "lib/gui_bss.inc"
hgt     resw 1
half    resw 1
x       resw 1
y       resw 1
py      resw 1
slot    resw 1
shown   resb 6
hh      resb 1
mm      resb 1
ss_     resb 1
mask    resb 1
segn     resb 1
mem_end:
