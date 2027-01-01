; ---------------------------------------------------------------- dialogs, About
D_ABOUT equ 1
D_FULL  equ 2
D_FAIL  equ 3
D_CLOSE equ 4                   ; 4 and 5 ask a yes/no question
D_EXIT  equ 5

; box: x 96..543. Y positions are multiples of the line height
about:  mov al, D_ABOUT
dlg_open:
        mov [dlg], al
        call cur_hide
        mov ax, [font_h]
        add ax, 3
        mov [lh], ax
        mov bx, 9
        mul bx
        add ax, 14
        mov [dh_], ax
        mov bx, [scr_h]
        sub bx, ax
        shr bx, 1
        add bx, 4
        mov [boxy], bx
        mov ax, 96              ; thin line, gap, heavy line
        mov cx, 448
        mov dx, [dh_]
        mov si, BLACK
        call box
        mov ax, 97
        inc bx
        mov cx, 446
        sub dx, 2
        mov si, WHITE
        call box
        mov ax, 100
        add bx, 2
        mov cx, 440
        sub dx, 4
        mov si, BLACK
        call box
        mov ax, 103
        add bx, 2
        mov cx, 434
        sub dx, 4
        mov si, WHITE
        call box
        mov ax, [lh]            ; button line
        mov bx, 8
        mul bx
        add ax, [boxy]
        add ax, 4
        mov [by], ax
        cmp byte [dlg], D_ABOUT
        je .about
        mov bl, [dlg]
        xor bh, bh
        sub bl, D_FULL
        shl bx, 1
        mov si, [dmsg+bx]
        mov al, 2
        call dline
        cmp byte [dlg], D_CLOSE
        jb .ok
        call caution
        mov si, s_lost
        mov al, 3
        call dline
        mov ax, 232
        mov si, s_yes
        call button
        mov ax, 344
        mov si, s_no
        jmp plain
.about: mov si, s_title1
        mov al, 1
        call dline
        call cpu_name
        mov di, dbuf
        push si
        mov si, s_cpu
        call scopy
        dec di
        pop si
        call scopy
        mov si, dbuf
        mov al, 3
        call dline
        mov di, dbuf
        mov si, s_mach
        call scopy
        dec di
        call machine_name
        call scopy
        mov si, dbuf
        mov al, 4
        call dline
        mov di, dbuf
        mov si, s_memory
        call scopy
        dec di
        int 0x12
        call utoa
        mov si, s_kb
        call scopy
        mov si, dbuf
        mov al, 5
        call dline
        mov si, s_vcga
        cmp byte [is_ega], 0
        je .v
        mov si, s_vega
.v:     mov al, 6
        call dline
.ok:    cmp byte [dlg], D_ABOUT
        jne .ok2
        mov si, [mname]
        mov al, 2
        call dline
.ok2:   mov ax, 296
        mov si, s_ok
        jmp button

dline:                          ; SI text, AL line: at x=232
        xor ah, ah
        mul word [lh]
        add ax, [boxy]
        add ax, 4
        mov dx, ax
        mov bx, 120
        cmp byte [dlg], D_CLOSE
        jb .c
        mov bx, 152
.c:     mov byte [color], BLACK
        jmp text

button:                         ; default button: heavy ring around it
        push ax
        push si
        sub ax, 4
        mov bx, [by]
        sub bx, 5
        mov cx, 88
        mov dx, [font_h]
        add dx, 10
        mov si, BLACK
        call box
        call corners
        add ax, 2
        inc bx
        inc bx
        mov cx, 84
        sub dx, 4
        mov si, WHITE
        call box
        pop si
        pop ax
plain:  push si                 ; AX = x, SI = label: a rounded button
        mov bx, [by]
        sub bx, 2
        mov cx, 80
        mov dx, [font_h]
        add dx, 4
        mov si, BLACK
        call box
        push ax
        push bx
        push cx
        push dx
        inc ax
        inc bx
        mov cx, 78
        sub dx, 2
        mov si, WHITE
        call box
        pop dx
        pop cx
        pop bx
        pop ax
        call corners
        pop si
        mov bx, ax
        add bx, 8
        mov dx, [by]
        mov byte [color], BLACK
        jmp text

corners:                        ; box AX,BX,CX,DX: blank its corner pixels
        push si
        push ax
        push bx
        push cx
        push dx
        mov si, ax
        add si, cx
        dec si
        mov [rx2], si
        mov si, bx
        add si, dx
        dec si
        mov [ry2], si
        mov cx, 1
        mov dx, 1
        mov si, WHITE
        call box
        push ax
        mov ax, [rx2]
        call box
        mov bx, [ry2]
        call box
        pop ax
        call box
        pop dx
        pop cx
        pop bx
        pop ax
        pop si
        ret

caution:                        ; the warning triangle at the left
        push es
        call ega_raw
        mov es, [vseg]
        mov si, ic_caution
        mov bx, [boxy]
        add bx, [lh]
        add bx, 8
        mov cx, 16
        cmp byte [is_ega], 0
        jne .l
        mov cx, 8
.l:     mov di, bx
        shl di, 1
        mov di, [rowtab+di]
        add di, 15
        movsw
        cmp byte [is_ega], 0
        jne .n
        add si, 2
.n:     inc bx
        loop .l
        pop es
        ret

dlg_done:                       ; AL = 1 yes / OK, 0 no
        mov bl, [dlg]
        mov byte [dlg], 0
        or al, al
        jz .r
        cmp bl, D_EXIT
        je shutdown
        cmp bl, D_CLOSE
        jne .r
        mov bl, [closing]
        jmp do_close
.r:     jmp repaint

dlg_key:
        cmp al, 27
        je .no
        cmp al, 'n'
        je .no
        cmp al, 'y'
        je .yes
        cmp al, 13
        jne .r
.yes:   mov al, 1
        jmp dlg_done
.no:    xor al, al
        jmp dlg_done
.r:     ret

dlg_click:
        mov ax, [cury]
        sub ax, [by]
        add ax, 2
        cmp ax, [lh]
        ja .r
        mov ax, [curx]
        cmp byte [dlg], D_CLOSE
        jae .two
        sub ax, 296
        cmp ax, 80
        jae .r
        mov al, 1
        jmp dlg_done
.two:   sub ax, 232
        cmp ax, 80
        jae .no
        mov al, 1
        jmp dlg_done
.no:    sub ax, 112
        cmp ax, 80
        jae .r
        xor al, al
        jmp dlg_done
.r:     ret

; CPU family -> SI. PUSH SP, NEC's AAD, and 186+ shift-count masking
cpu_name:
        push sp
        pop ax
        cmp ax, sp
        jne .old
        pushf                   ; 286 keeps FLAGS 12-14 clear in real mode
        pop ax
        or ax, 0x7000
        push ax
        popf
        pushf
        pop ax
        sti
        mov si, s_286
        test ax, 0x7000
        jz .r
        mov si, s_386
        ret
.old:   mov ax, 0x0100
        db 0xD5, 0x10           ; AAD 16: NEC always uses 10
        cmp al, 10
        mov si, s_v20
        je .r
        mov ax, 1
        mov cl, 32
        shl ax, cl              ; 186+ shifts by 0
        mov si, s_186
        or ax, ax
        jnz .r
        mov si, s_8088
.r:     ret

free_kb:                        ; total of all free blocks, in KB
        push es
        xor dx, dx
        mov ax, [mem_first]
.n:     cmp ax, [mem_top]
        jae .x
        mov es, ax
        cmp byte [es:0], 0
        jne .nx
        add dx, [es:2]
.nx:    add ax, [es:2]
        inc ax
        jmp .n
.x:     pop es
        mov ax, dx
        mov cl, 6
        shr ax, cl
        ret

machine_name:                   ; BIOS model byte -> SI
        push es
        mov ax, 0xF000
        mov es, ax
        mov al, [es:0xFFFE]
        pop es
        mov si, s_pc
        cmp al, 0xFF
        je .r
        mov si, s_xt
        cmp al, 0xFE
        je .r
        cmp al, 0xFB
        je .r
        mov si, s_at
        cmp al, 0xFC
        je .r
        mov si, s_compat
.r:     ret

utoa:   mov bx, 10              ; AX in decimal at DI
        xor cx, cx
.d:     xor dx, dx
        div bx
        push dx
        inc cx
        or ax, ax
        jnz .d
.o:     pop ax
        add al, '0'
        stosb
        loop .o
        ret

dmsg    dw s_full, s_failed, s_dirty, s_dirty2
s_full  db 'Under 32 KB free. Close an app first.', 0
s_failed db 'Could not load the app. Check the disk.', 0
s_dirty db 'Close this unsaved document?', 0
s_dirty2 db 'Exit with an unsaved document?', 0
s_lost  db 'Unsaved changes will be lost.', 0
s_yes   db '  Yes', 0
s_no    db '  No', 0
s_ok    db '   OK', 0
s_title1 db 'MiniSys Version 1.0', 0
s_cpu   db 'CPU:     ', 0
s_mach  db 'Machine: ', 0
s_memory db 'Memory:  ', 0
s_kb    db ' KB installed', 0
s_free_ db 'Free:    ', 0
s_kbf   db ' KB', 0
s_vcga  db 'Video:   CGA', 0
s_vega  db 'Video:   EGA/VGA', 0
s_8088  db 'Intel 8088/8086', 0
s_v20   db 'NEC V20/V30', 0
s_186   db '80186/80188', 0
s_286   db '80286', 0
s_386   db '386 or later', 0
s_pc    db 'IBM PC class', 0
s_xt    db 'PC/XT class', 0
s_at    db 'PC/AT class', 0
s_compat db 'PC compatible', 0
dlg     db 0
lh      dw 0
dh_     dw 0
boxy      dw 0
by      dw 0
rx2     dw 0
ry2     dw 0
dbuf    times 40 db 0
