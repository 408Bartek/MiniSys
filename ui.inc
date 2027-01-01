; ---------------------------------------------------------------- menus
; [menu]: 0 none, 1 system, 2 RUN, 3 O (running apps). 128 px wide, max 9 items
MENU_W  equ 128
MAXIT   equ 9
MAXAPP  equ 32

menu_build:                     ; fill mlabel/mcount for [menu]
        mov byte [sepat], 0xFF
        mov di, mlabel
        mov cx, MAXIT*16/2
        xor ax, ax
        rep stosw
        mov al, [menu]
        cmp al, 1
        jne .n1
        mov di, mlabel
        mov si, s_about
        call scopy
        mov di, mlabel+16
        mov si, s_exit
        call scopy
        mov byte [mcount], 2
        mov byte [sepat], 1
        mov word [mcol], 0
        ret
.n1:    cmp al, 2
        jne .x
        mov word [mcol], 4
        mov al, [nfound]
        or al, al
        jnz .have
        mov di, mlabel
        mov si, s_noapps
        call scopy
        mov byte [mapps], 0
        mov al, 1
        jmp .cnt
.have:  mov bl, [rpage]
        cmp bl, al
        jb .pok
        xor bl, bl
        mov [rpage], bl
.pok:   cmp al, 8               ; up to 8 fit; otherwise 7 and "More..."
        jbe .all
        sub al, bl
        cmp al, 7
        jbe .pn
        mov al, 7
.pn:    mov [mapps], al
        inc al                  ; the More line
        jmp .cnt
.all:   mov byte [rpage], 0
        mov [mapps], al
.cnt:   mov [sepat], al         ; Refresh sits below a line
        inc al
        mov [mcount], al
        mov al, [sepat]
        xor ah, ah
        mov cl, 4
        shl ax, cl
        add ax, mlabel
        mov di, ax
        mov si, s_refresh
        cmp byte [scanning], 0
        je .f
        mov si, s_scan
.f:     call scopy
        mov al, [mapps]
        cmp al, [sepat]         ; is there a More line?
        je .nom
        cmp byte [nfound], 0
        je .nom
        xor ah, ah
        mov cl, 4
        shl ax, cl
        add ax, mlabel
        mov di, ax
        mov si, s_more
        call scopy
.nom:   xor bx, bx              ; "NAME     A:"
.r1:    cmp bl, [mapps]
        jae .done
        mov ax, bx
        mov cl, 4
        shl ax, cl
        mov di, ax
        add di, mlabel
        push di
        mov al, bl
        add al, [rpage]
        mov ah, 12
        mul ah
        mov si, ax
        add si, found
        lodsb                   ; drive
        mov dl, al
        mov cx, 8
        rep movsb
        mov al, ' '
        stosb
        mov al, dl
        add al, 'A'
        mov ah, ':'
        stosw
        pop di
        inc bx
        jmp .r1
.done:  ret
.x:     mov word [mcol], 64     ; running apps
        mov byte [mcount], 0
        mov byte [mapps], 0
        mov al, [opage]
        cmp al, [nopen]
        jb .op
        mov byte [opage], 0
.op:    push es
        xor bl, bl
        xor dh, dh              ; apps skipped
.s1:    call slot_rec
        jz .s2
        cmp dh, [opage]
        jae .take
        inc dh
        jmp .s2
.take:  mov al, [mcount]
        cmp al, 8
        jb .item
        cmp byte [nopen], 9     ; exactly nine fit without "More..."
        jbe .item9
        jmp .more
.item9: cmp al, 9
        jae .end
.item:  xor ah, ah
        mov si, ax
        mov [mslot+si], bl
        mov cl, 4
        shl ax, cl
        mov di, ax
        add di, mlabel
        mov ax, '  '
        cmp bl, [fg]
        jne .m
        mov al, '>'
.m:     push es
        push ds
        pop es
        stosw
        pop es
        push ds                 ; app name without the extension
        push es
        push ds
        pop es
        pop ds
        mov si, R_NAME
        mov cx, 8
        rep movsb
        push ds
        pop es
        pop ds
        inc byte [mcount]
        inc byte [mapps]
.s2:    inc bl
        cmp bl, MAXSLOT
        jb .s1
        cmp byte [opage], 0     ; a later page still needs the way back
        je .end
.more:  mov al, [mcount]
        xor ah, ah
        mov cl, 4
        shl ax, cl
        add ax, mlabel
        mov di, ax
        push ds
        pop es
        mov si, s_more
        call scopy
        inc byte [mcount]
.end:   pop es
        ret
scopy:  lodsb
        stosb
        or al, al
        jnz scopy
        ret

menu_geom:
        mov ax, [font_h]
        add ax, 4
        mov [ih], ax
        mov bl, [mcount]
        xor bh, bh
        mul bx
        add ax, 4
        cmp byte [sepat], 0xFF
        je .s
        add ax, 3
.s:     mov [mh], ax
        ret
menu_xfer:
        mov ax, [mcol]
        mov [xf_col], ax
        mov ax, [bar_h]
        inc ax
        mov [xf_line], ax
        mov word [xf_wb], MENU_W/8
        mov ax, [mh]
        mov [xf_h], ax
        mov word [xf_buf], menusave
        ret
item_y:                         ; AL = item -> DX = top line. Keeps CX.
        xor ah, ah
        push bx
        mov bx, ax
        mul word [ih]
        add ax, [bar_h]
        add ax, 3
        cmp bl, [sepat]
        jb .n
        add ax, 3
.n:     mov dx, ax
        pop bx
        ret
menu_x: mov ax, [mcol]          ; AX = left edge in pixels
        shl ax, 1
        shl ax, 1
        shl ax, 1
        ret

draw_menu:
        mov byte [mi], 0
.i:     mov al, [mi]
        cmp al, [mcount]
        jae .r
        call item_y
        mov bx, dx
        call menu_x
        inc ax
        mov cx, MENU_W-2
        mov dx, [ih]
        mov si, WHITE
        mov byte [tmp], BLACK
        mov di, ax
        mov al, [mi]
        cmp al, [hover]
        mov ax, di
        jne .bg
        mov si, BLACK
        mov byte [tmp], WHITE
.bg:    call box
        mov al, [mi]
        call item_y
        add dx, 2
        mov al, [mi]
        xor ah, ah
        mov cl, 4
        shl ax, cl
        add ax, mlabel
        mov si, ax
        call menu_x
        add ax, 8
        mov bx, ax
        mov al, [tmp]
        mov [color], al
        call text
        mov al, [mi]
        cmp al, [sepat]
        jne .nx
        call item_y
        mov bx, dx
        sub bx, 2
        call menu_x
        inc ax
        mov cx, MENU_W-3
        mov dx, 1
        mov si, BLACK
        call box
.nx:    inc byte [mi]
        jmp .i
.r:     ret

show_menu:                      ; [menu] is set and built: save, frame, draw
        call menu_geom
        call draw_bar
        call menu_xfer
        call cur_save.x0
        call menu_x             ; box with a one pixel drop shadow
        mov bx, [bar_h]
        inc bx
        mov cx, MENU_W-1
        mov dx, [mh]
        dec dx
        mov si, BLACK
        call box
        inc ax
        inc bx
        mov cx, MENU_W-3
        sub dx, 2
        mov si, WHITE
        call box
        call menu_x             ; shadow: right edge and bottom
        add ax, MENU_W-1
        mov bx, [bar_h]
        add bx, 3
        mov cx, 1
        mov dx, [mh]
        sub dx, 2
        mov si, BLACK
        call box
        call menu_x
        add ax, 2
        mov bx, [bar_h]
        add bx, [mh]
        mov cx, MENU_W-2
        mov dx, 1
        call box
        jmp draw_menu

hide_menu:
        call menu_xfer
        jmp cur_restore.x0

open_menu:                      ; AL = which
        mov [menu], al
        mov byte [hover], 0xFF
        call menu_build
        jmp show_menu

refresh:                        ; rescan, showing the list again afterwards
        mov byte [scanning], 1
        mov al, 2
        call open_menu
        call scan_apps
        call flush_input
        mov byte [scanning], 0
        call hide_menu
        mov al, 2
        jmp open_menu

flush_input:
        mov ah, 1
        int 0x16
        jz .m
        xor ah, ah
        int 0x16
        jmp flush_input
.m:     cli
        mov word [dxacc], 0
        mov word [dyacc], 0
        sti
        mov al, [buttons]
        and al, 1
        mov [oldbtn], al
        ret

close_menu:
        cmp byte [menu], 0
        je .x
        call hide_menu
        mov byte [menu], 0
        jmp draw_bar
.x:     ret

scan_apps:                      ; *.APP in the root of every floppy drive
        mov byte [nfound], 0
        mov byte [rpage], 0
        mov byte [sdrv], 0
        call a_drives
        mov [ndrives], al
.d:     mov al, [sdrv]
        cmp al, [ndrives]
        jae .x
        mov dl, al
        call mount
        jc .next
        xor bx, bx
        call dir_open
.e:     call dir_next
        jc .next
        test byte [bx+11], 0x1E ; folder, label, hidden, system
        jnz .e
        cmp word [bx+8], 'AP'
        jne .e
        cmp byte [bx+10], 'P'
        jne .e
        cmp byte [nfound], MAXAPP
        jae .x
        mov al, 12
        mul byte [nfound]
        mov di, ax
        add di, found
        mov al, [sdrv]
        stosb
        mov si, bx
        mov cx, 11
        rep movsb
        inc byte [nfound]
        jmp .e
.next:  inc byte [sdrv]
        jmp .d
.x:     ret

s_about db 'About', 0
s_noapps db 'No apps found', 0
s_scan  db 'Scanning...', 0
s_refresh db 'Refresh', 0
s_more  db 'More...', 0
mapps   db 0                    ; app lines in the open menu
rpage   db 0                    ; first app shown by RUN / O
opage   db 0
sepat   db 0xFF
mcount  db 0
mcol    dw 0
mi      db 0
mslot   times MAXIT db 0
nfound  db 0
scanning db 0
sdrv    db 0
armed   db 0xFF
ndrives db 0
mlabel  times MAXIT*16 db 0
found   times MAXAPP*12 db 0     ; drive, 11-byte name
