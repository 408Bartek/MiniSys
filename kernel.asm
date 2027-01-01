; MiniSys 1.0 kernel - 8086/8088, CGA 640x200 or EGA/VGA 640x350
        cpu 8086
        bits 16
        org 0

BLACK   equ 0
KERN_PARAS equ 0x800
WHITE   equ 15
BLUE    equ 1

start:  cli
        mov ax, cs
        mov ds, ax
        mov es, ax
        mov ss, ax
        mov sp, 0x8000          ; 32 KB kernel segment
        sti
        cld
        mov [bootdrv], dl
        call api_install
        call mem_init
        call video_init
        call boot_screen
        call set_wintop
        call mouse_detect
        call scan_apps
        mov cx, 36              ; hold the logo about 2 s
        call delay
        call desktop
        jmp main

; ---------------------------------------------------------------- timing
ticks:  push es                 ; AX = BIOS tick count
        mov ax, 0x40
        mov es, ax
        mov ax, [es:0x6C]
        pop es
        ret
delay:  call ticks              ; CX = ticks to wait
        mov bx, ax
.w:     sti
        hlt
        call ticks
        sub ax, bx
        cmp ax, cx
        jb .w
        ret

; ---------------------------------------------------------------- video
video_init:
%ifdef FORCE_CGA
        jmp .cga
%endif
        mov ah, 0x12            ; EGA information call
        mov bl, 0x10
        int 0x10
        cmp bl, 0x10            ; unchanged = no EGA
        je .cga
        mov ax, 0x40
        mov es, ax
        test byte [es:0x87], 8  ; EGA present but not the active card
        jnz .cga
        mov byte [is_ega], 1
        mov ax, 0x0010
        int 0x10
        mov word [vseg], 0xA000
        mov word [scr_h], 350
        mov word [bar_h], 18
        mov word [font_h], 14
        mov word [cur_h], 16
        mov word [cursor], cur_ega
        mov word [wm_sy], 10
        mov ax, 0x1130          ; ROM 8x14 font -> ES:BP
        mov bh, 2
        int 0x10
        mov [font_seg], es
        mov [font_off], bp
        jmp .rows
.cga:   mov ax, 0x0006
        int 0x10
.rows:  xor cx, cx              ; build scanline offset table
        mov di, rowtab
        push cs
        pop es
.r:     mov ax, cx
        cmp byte [is_ega], 0
        jne .lin
        shr ax, 1
.lin:   mov bx, 80
        mul bx
        cmp byte [is_ega], 0
        jne .st
        test cl, 1
        jz .st
        add ax, 0x2000
.st:    stosw
        inc cx
        cmp cx, [scr_h]
        jb .r
        ret

; ES:DI = byte, AL = pixel mask, [color]. Preserves all but flags.
plot:   push ax
        cmp byte [is_ega], 0
        je .cga
        push dx
        mov ah, al
        mov dx, 0x3CE
        mov al, 8               ; bit mask
        out dx, ax
        mov al, 0               ; set/reset = colour
        mov ah, [color]
        out dx, ax
        mov ax, 0x0F01          ; enable set/reset
        out dx, ax
        mov al, [es:di]         ; load latches
        mov [es:di], al
        pop dx
        pop ax
        ret
.cga:   cmp byte [color], BLACK
        je .blk
        or [es:di], al
        pop ax
        ret
.blk:   not al
        and [es:di], al
        pop ax
        ret

; put the EGA back into "write what the CPU sends" state
ega_raw:
        cmp byte [is_ega], 0
        je .x
        push ax
        push dx
        mov dx, 0x3CE
        mov ax, 0x0001
        out dx, ax
        mov ax, 0xFF08
        out dx, ax
        mov dx, 0x3C4
        mov ax, 0x0F02
        out dx, ax
        pop dx
        pop ax
.x:     ret

; fill rectangle [rx],[ry],[rw],[rh] in [color], clipped horizontally
fill:   push ax
        push bx
        push cx
        push dx
        push si
        push di
        push es
        mov ax, [rx]
        mov bx, ax
        add bx, [rw]            ; bx = right edge (exclusive)
        or ax, ax
        jns .l
        xor ax, ax
.l:     cmp bx, 640
        jle .r
        mov bx, 640
.r:     cmp ax, bx
        jge .done
        dec bx
        mov cx, ax
        and cl, 7
        mov dl, 0xFF
        shr dl, cl              ; dl = left mask
        mov cx, bx
        and cl, 7
        mov dh, 0x80
        sar dh, cl              ; dh = right mask
        mov cl, 3
        shr ax, cl
        shr bx, cl
        sub bx, ax              ; bx = last byte - first byte
        mov si, ax              ; si = first byte
        mov es, [vseg]
        mov cx, [ry]
.row:   mov ax, cx
        sub ax, [ry]
        cmp ax, [rh]
        jae .done
        mov di, cx
        shl di, 1
        mov di, [rowtab+di]
        add di, si
        mov al, dl
        or bx, bx
        jnz .multi
        and al, dh
        call plot
        jmp .next
.multi: call plot
        inc di
        push cx
        mov cx, bx
        dec cx
        jz .last
        mov al, 0xFF
        cmp byte [is_ega], 0
        je .fast
        call plot               ; sets registers for a solid byte
        inc di
        dec cx
        jmp .stos
.fast:  cmp byte [color], BLACK
        jne .stos
        xor al, al
.stos:  rep stosb
.last:  pop cx
        mov al, dh
        call plot
.next:  inc cx
        jmp .row
.done:  call ega_raw
        pop es
        pop di
        pop si
        pop dx
        pop cx
        pop bx
        pop ax
        ret

; rect AX=x BX=y CX=w DX=h SI=colour
box:    mov [rx], ax
        mov [ry], bx
        mov [rw], cx
        mov [rh], dx
        push ax
        mov ax, si
        mov [color], al
        pop ax
        jmp fill

; 50% desktop dither, byte columns BX..BX+CX-1, lines AX..DX-1
dither: push es
        call ega_raw
        mov es, [vseg]
.row:   cmp ax, dx
        jae .x
        mov di, ax
        shl di, 1
        mov di, [rowtab+di]
        add di, bx
        push ax
        push cx
        test al, 1
        mov al, 0xAA
        jz .e
        mov al, 0x55
.e:     rep stosb
        pop cx
        pop ax
        inc ax
        jmp .row
.x:     pop es
        ret

; string DS:SI at x=BX (multiple of 8), y=DX, in [color], ROM font
text:   push es
.ch:    lodsb
        or al, al
        jz .x
        cmp bx, 640             ; clip at the right edge
        jae .x
        push si
        push dx
        push bx
        xor ah, ah
        mov cx, [font_h]
        push dx
        mul cx
        pop dx
        add ax, [font_off]
        mov si, ax
        mov cl, 3
        shr bx, cl
.ln:    mov di, dx
        shl di, 1
        mov di, [rowtab+di]
        add di, bx
        push ds
        mov ds, [font_seg]
        mov al, [si]
        pop ds
        cmp byte [bold], 0
        je .nb
        mov ah, al
        shr ah, 1
        or al, ah
.nb:    mov es, [vseg]
        or al, al
        jz .blank
        call plot
.blank: inc si
        inc dx
        mov ax, si
        sub ax, [font_off]
        push dx
        xor dx, dx
        div word [font_h]
        or dx, dx
        pop dx
        jnz .ln
        pop bx
        pop dx
        pop si
        add bx, 8
        jmp .ch
.x:     call ega_raw
        pop es
        ret

; centre string SI on line DX
ctext:  push si
        xor cx, cx
.n:     lodsb
        or al, al
        jz .d
        inc cx
        jmp .n
.d:     pop si
        mov ax, 80
        sub ax, cx
        shr ax, 1
        mov cl, 3
        shl ax, cl
        mov bx, ax
        jmp text

; ---------------------------------------------------------------- boot screen
; The bitmap logo's even and odd lines slide in from opposite sides and merge.
LOGO_W  equ 41                  ; bytes
LOGO_H  equ 56
LOGO_C  equ (80-LOGO_W)/2
boot_screen:
        xor ax, ax
        xor bx, bx
        mov cx, 640
        mov dx, [scr_h]
        mov si, BLACK
        cmp byte [is_ega], 0
        je .bg
        mov si, BLUE
.bg:    mov [bgcol], si
        call box
        mov word [slide], 40
.frame: call logo_frame
        mov cx, 1
        call delay
        sub word [slide], 5
        jns .frame
        mov byte [color], WHITE
        mov ax, [scr_h]
        shr ax, 1
        mov dx, ax
        add dx, [font_h]
        add dx, [font_h]
        mov si, s_ver
        call ctext
        mov dx, [scr_h]
        sub dx, [font_h]
        sub dx, [font_h]
        mov si, s_copy
        jmp ctext

logo_frame:
        xor bp, bp              ; logo line
.row:   mov ax, bp
        cmp byte [is_ega], 0
        je .y
        shl ax, 1               ; EGA lines are shorter: draw twice
.y:     mov bx, [scr_h]
        mov cl, 3
        shr bx, cl
        add ax, bx
        mov [sline], ax
        call logo_line
        cmp byte [is_ega], 0
        je .n
        inc word [sline]
        call logo_line
.n:     inc bp
        cmp bp, LOGO_H
        jb .row
        jmp ega_raw

logo_line:                      ; line BP of the logo on screen line [sline]
        xor ax, ax
        mov bx, [sline]
        mov cx, 640
        mov dx, 1
        mov si, [bgcol]
        call box
        mov byte [color], WHITE
        mov ax, LOGO_W
        mul bp
        mov si, ax
        add si, logo
        mov dx, [slide]
        test bp, 1
        jz .l
        neg dx
.l:     mov bx, LOGO_C
        sub bx, dx              ; bx = screen column of the first byte
        mov di, [sline]
        shl di, 1
        mov di, [rowtab+di]
        push es
        mov es, [vseg]
        mov cx, LOGO_W
.b:     lodsb
        or al, al
        jz .s
        cmp bx, 80
        jae .s
        push di
        add di, bx
        call plot
        pop di
.s:     inc bx
        loop .b
        pop es
        ret

; ---------------------------------------------------------------- desktop, bar
desktop:
        xor ax, ax
        xor bx, bx
        mov cx, 80
        mov dx, [scr_h]
        call dither
        call draw_bar
        call a_drives
        mov [ndesk], al
        mov byte [di_], 0
.d:     mov al, [di_]
        cmp al, [ndesk]
        jae .e
        call desk_icon
        inc byte [di_]
        jmp .d
.e:     mov si, [label]         ; only errors are shown here
        or si, si
        jz .r
        mov bx, [scr_h]
        sub bx, [font_h]
        sub bx, 4
        xor ax, ax
        mov cx, 328
        mov dx, [font_h]
        add dx, 4
        mov si, WHITE
        call box
        mov byte [color], BLACK
        mov dx, [scr_h]
        sub dx, [font_h]
        sub dx, 2
        mov bx, 8
        mov si, [label]
        jmp text
.r:     ret

icon_geom:                      ; [ih_] icon lines, [istep] spacing
        mov ax, 16
        cmp byte [is_ega], 0
        jne .h
        mov ax, 8
.h:     mov [ih_], ax
        add ax, [font_h]
        add ax, 8
        mov [istep], ax
        ret

desk_y:                         ; AL = drive -> AX = top line of its icon
        xor ah, ah
        mul word [istep]
        add ax, [bar_h]
        add ax, 8
        ret

desk_icon:                      ; drive [di_]; highlighted when [dsel]
        call icon_geom
        mov al, [di_]
        call desk_y
        mov [iy], ax
        mov bx, ax
        dec bx
        mov ax, 576
        mov cx, 32
        mov dx, [ih_]
        add dx, 2
        mov si, WHITE
        call box
        ; the 16 pixel wide floppy picture (every other line on CGA)
        push es
        call ega_raw
        mov es, [vseg]
        mov si, ic_disk
        mov bx, [iy]
        mov cx, [ih_]
.l:     mov di, bx
        shl di, 1
        mov di, [rowtab+di]
        add di, 73
        mov ax, [si]
        mov dl, [di_]
        cmp dl, [dsel]
        jne .p
        not ax
.p:     stosw
        add si, 2
        cmp byte [is_ega], 0
        jne .n
        add si, 2
.n:     inc bx
        loop .l
        pop es
        mov al, [di_]
        add al, 'A'
        mov [s_drv], al
        mov bx, [iy]
        add bx, [ih_]
        add bx, 2
        mov ax, 584
        mov cx, 16
        mov dx, [font_h]
        mov si, WHITE
        mov di, BLACK
        push ax
        mov al, [di_]
        cmp al, [dsel]
        pop ax
        jne .c
        xchg si, di
.c:     call box
        mov ax, di
        mov [color], al
        mov dx, bx
        mov bx, 584
        mov si, s_drv
        jmp text

desk_click:                     ; click selects a drive, double click opens it
        call icon_geom
        mov byte [di_], 0
.n:     mov al, [di_]
        cmp al, [ndesk]
        jae .none
        cmp word [curx], 576
        jb .none
        cmp word [curx], 608
        jae .none
        call desk_y
        mov bx, [cury]
        sub bx, ax
        cmp bx, [istep]
        jb .hit
        inc byte [di_]
        jmp .n
.hit:   call ticks
        mov bx, ax
        sub ax, [dtime]
        mov [dtime], bx
        mov cl, [di_]
        cmp cl, [dsel]
        jne .sel
        cmp ax, 9
        ja .sel
        mov byte [dsel], 0xFF
        mov [doc_drv], cl
        mov word [doc_dir], 0
        mov byte [doc_name+8], 'D'      ; "a folder": FMAN's job
        mov byte [pend], 1
        ret
.sel:   mov [dsel], cl
        jmp desktop
.none:  cmp byte [dsel], 0xFF
        je .r
        mov byte [dsel], 0xFF
        jmp desktop
.r:     ret

; top bar: system square, RUN, title, and X while apps are open
draw_bar:
        xor ax, ax
        xor bx, bx
        mov cx, 640
        mov dx, [bar_h]
        mov si, WHITE
        call box
        mov bx, [bar_h]
        mov dx, 1
        mov si, BLACK
        call box
        mov byte [color], BLACK
        mov dx, 2
        mov si, s_name
        call ctext
        call sysbox
        mov ax, 32              ; RUN
        mov si, s_run
        mov cl, 2
        call barword
        mov al, [slot_on]
        or al, [slot_on+1]
        jz .r
        mov ax, 608             ; X
        mov si, s_o
        mov cl, 3
        jmp barword
.r:     ret

; word in the bar at x=AX, 32 or 48 wide, inverted when menu CL is open
barword:
        push si
        mov si, BLACK
        cmp [menu], cl
        je .b
        mov si, WHITE
.b:     mov di, si
        xor bx, bx
        mov cx, 48
        cmp ax, 608
        jne .w
        mov cx, 32
.w:     mov dx, [bar_h]
        call box
        xor di, 15
        push ax
        mov ax, di
        mov [color], al
        pop ax
        pop si
        mov bx, ax
        add bx, 8
        cmp ax, 608
        jne .t
        add bx, 4
        and bx, 0xFFF8
.t:     mov dx, 2
        jmp text

sysbox: mov ax, 0
        mov bx, 0
        mov cx, 32
        mov dx, [bar_h]
        mov si, WHITE
        cmp byte [menu], 1
        jne .a
        mov si, BLACK
.a:     call box
        mov ax, 8
        mov bx, 2
        mov cx, 16
        mov dx, [bar_h]
        sub dx, 4
        mov di, si
        xor si, 15
        call box
        mov ax, 10
        mov bx, 3
        mov cx, 12
        mov dx, [bar_h]
        sub dx, 6
        mov si, di
        call box
        mov ax, 12
        mov bx, [bar_h]
        shr bx, 1
        dec bx
        mov cx, 8
        mov dx, 2
        xor si, 15
        jmp box

%include "ui.inc"

; ---------------------------------------------------------------- cursor
; save / restore a screen rectangle: [xf_col] [xf_line] [xf_wb] [xf_h] [xf_buf]
cur_hide:                       ; both are safe to call at any time
        cmp byte [cur_vis], 0
        je .x
        mov byte [cur_vis], 0
        call cur_restore
.x:     ret
cur_show:
        cmp byte [cur_vis], 0
        jne .x
        mov byte [cur_vis], 1
        call cur_draw
.x:     ret
cur_save:
        call cur_area
.x0:    mov byte [cur_dir], 0
        jmp xfer
cur_restore:
        call cur_area
.x0:    mov byte [cur_dir], 1
        jmp xfer
cur_area:
        mov ax, [curx]
        mov cl, 3
        shr ax, cl
        mov [xf_col], ax
        mov ax, [cury]
        mov [xf_line], ax
        mov word [xf_wb], 3
        mov ax, [cur_h]
        mov [xf_h], ax
        mov word [xf_buf], savebuf
        ret
xfer:   push es
        mov es, [vseg]
        call ega_raw
        mov si, [xf_buf]
        xor bp, bp              ; plane
.plane: cmp byte [is_ega], 0
        je .go
        mov dx, 0x3CE
        mov ax, bp
        mov ah, al
        mov al, 4               ; read map select
        out dx, ax
        mov dx, 0x3C4
        mov cx, bp
        mov ah, 1
        shl ah, cl
        mov al, 2               ; map mask
        out dx, ax
.go:    xor cx, cx
.line:  mov ax, [xf_line]
        add ax, cx
        cmp ax, [scr_h]
        jae .pdone
        mov di, ax
        shl di, 1
        mov di, [rowtab+di]
        add di, [xf_col]
        mov bx, [xf_wb]
.byte:  cmp byte [cur_dir], 0
        jne .put
        mov al, [es:di]
        mov [si], al
        jmp .n
.put:   mov al, [si]
        mov [es:di], al
.n:     inc si
        inc di
        dec bx
        jnz .byte
        inc cx
        cmp cx, [xf_h]
        jb .line
.pdone: cmp byte [is_ega], 0
        je .x
        inc bp
        cmp bp, 4
        jb .plane
.x:     call ega_raw
        pop es
        ret

cur_draw:
        call cur_save
        push es
        mov es, [vseg]
        mov si, [cursor]
        xor bp, bp
.line:  mov ax, [cury]
        add ax, bp
        cmp ax, [scr_h]
        jae .x
        mov di, ax
        shl di, 1
        mov di, [rowtab+di]
        mov ax, [curx]
        mov cl, 3
        shr ax, cl
        add di, ax
        mov byte [color], BLACK
        lodsw                   ; shape (outline + fill)
        call .row
        mov byte [color], WHITE
        lodsw                   ; white interior
        call .row
        inc bp
        cmp bp, [cur_h]
        jb .line
.x:     call ega_raw
        pop es
        ret
; AX = 16 pixels, bit 15 leftmost; shift across 3 bytes and clip
.row:   push di
        mov bx, [curx]
        and bx, 7
        mov cx, bx
        xor dl, dl
        jcxz .s
.sh:    shr ax, 1
        rcr dl, 1
        loop .sh
.s:     mov bx, [curx]
        shr bx, 1
        shr bx, 1
        shr bx, 1               ; byte column
        xchg al, ah
        call plot
        inc di
        inc bx
        cmp bx, 80
        jae .rx
        mov al, ah
        call plot
        inc di
        inc bx
        cmp bx, 80
        jae .rx
        mov al, dl
        call plot
.rx:    pop di
        ret

%include "main.inc"
%include "apps.inc"
%include "fs.inc"
%include "mem.inc"
%include "about.inc"

; ---------------------------------------------------------------- shutdown
shutdown:
        call cur_hide
        call mouse_off
        mov ax, 0x0003
        int 0x10
        mov ah, 1               ; hide text cursor
        mov cx, 0x2000
        int 0x10
        mov dx, 0x0C13          ; row 12, column 19
        mov si, s_safe
.c:     mov ah, 2
        xor bh, bh
        int 0x10
        lodsb
        or al, al
        jz .halt
        mov ah, 9
        mov bx, 0x000E          ; yellow (bright on mono)
        mov cx, 1
        int 0x10
        inc dl
        jmp .c
.halt:  mov dx, 0x3F2           ; floppy motors off
        mov al, 0x0C
        out dx, al
.h:     sti                     ; Ctrl+Alt+Del still works
        hlt
        jmp .h

%include "mouse.inc"

; ---------------------------------------------------------------- data
s_run   db 'RUN', 0
s_o     db 'O', 0
s_disk  db 'Insert MiniSys disk in boot drive', 0
s_name  db 'MiniSys', 0
s_ver   db 'Version 1.0', 0
s_copy  db 'Copyright (C) 2026, MiniSys Project', 0
s_exit  db 'Exit', 0
s_safe  db 'It is now safe to turn off your computer.', 0

is_ega  db 0
color   db 0
menu    db 0
hover   db 0
newhov  db 0
oldbtn  db 0
cur_dir db 0
vseg    dw 0xB800
scr_h   dw 200
bar_h   dw 12
font_h  dw 8
font_seg dw 0xF000
font_off dw 0xFA6E
wm_sy   dw 6
cur_h   dw 10
cursor  dw cur_cga
curx    dw 0
cury    dw 0
mx      dw 0
my      dw 0
rx      dw 0
ry      dw 0
rw      dw 0
rh      dw 0
bgcol   dw 0
slide   dw 0
sline   dw 0
penx    dw 0
ndesk   db 0
di_     db 0
dsel    db 0xFF
dtime   dw 0
ih_     dw 0
istep   dw 0
iy      dw 0
s_drv   db 'A', 0
%include "logo.inc"
%include "kicons.inc"
bold    db 0
cur_vis db 0
tmp     dw 0
label   dw 0
newbtn  db 0
ih      dw 0
mh      dw 0
xf_col  dw 0
xf_line dw 0
xf_wb   dw 0
xf_h    dw 0
xf_buf  dw 0

; pairs: shape, white interior
%macro C 2
        dw %1, %2
%endmacro
cur_cga:
        C 1100000000000000b, 0
        C 1111000000000000b, 0110000000000000b
        C 1111110000000000b, 0111100000000000b
        C 1111111100000000b, 0111111000000000b
        C 1111111111000000b, 0111111110000000b
        C 1111111111110000b, 0111111111100000b
        C 1111111100000000b, 0111111000000000b
        C 1111111100000000b, 0110011000000000b
        C 1100111100000000b, 0000011000000000b
        C 0000111100000000b, 0
cur_ega:
        C 1100000000000000b, 0
        C 1110000000000000b, 0100000000000000b
        C 1111000000000000b, 0110000000000000b
        C 1111100000000000b, 0111000000000000b
        C 1111110000000000b, 0111100000000000b
        C 1111111000000000b, 0111110000000000b
        C 1111111100000000b, 0111111000000000b
        C 1111111110000000b, 0111111100000000b
        C 1111111111000000b, 0111111110000000b
        C 1111111111100000b, 0111110000000000b
        C 1111111000000000b, 0110110000000000b
        C 1110111100000000b, 0100011000000000b
        C 1100111100000000b, 0000011000000000b
        C 0000011110000000b, 0000001100000000b
        C 0000011110000000b, 0000001100000000b
        C 0000001100000000b, 0

        align 2
kend:
rowtab   equ kend
savebuf  equ rowtab+700
secbuf   equ savebuf+192
fatbuf   equ secbuf+512
menusave equ fatbuf+512
bss_end  equ menusave+10624
