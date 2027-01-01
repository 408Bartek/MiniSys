; MiniSys library: Standard File dialog (Open / Save As) and confirm alert
;  fd_open, fd_save: SI = extension.   fd_confirm: SI = question
;  fd_event: AL = event, BX = key or x, CX = y -> AL 0 busy, 1 yes, 2 cancel
;  chosen file: fd_drive, fd_dir, fd_name
FD_MAX  equ 48
FD_ROWS equ 8

fd_init:                        ; common geometry
        mov di, fd_ext
        movsw
        movsb
        call gui_init
        API SYS_DRIVES
        mov [fd_ndrv], al
        mov ax, [g_fh]
        inc ax
        mov [fd_rh], ax
        mov bx, FD_ROWS
        mul bx
        add ax, 4
        mov [fd_lh], ax
        mov ax, [g_top]
        add ax, [g_fh]
        add ax, 14
        mov [fd_ly], ax
        mov [fd_btns+2], ax
        mov [fd_sb+2], ax
        mov ax, [fd_lh]
        mov [fd_sb+4], ax
        mov bx, [g_fh]
        add bx, 6
        mov [fd_btns+6], bx
        mov [fd_btns+16], bx
        mov [fd_btns+26], bx
        add bx, 10
        mov ax, [fd_ly]
        add ax, bx
        mov [fd_btns+12], ax
        add ax, bx
        mov [fd_btns+22], ax
        mov byte [fd_sel], 0xFF
        mov byte [fd_first], 0
        mov byte [fd_ask], 0
        ret

fd_confirm:
        push si
        mov si, fd_s_txt
        call fd_init
        pop si
        mov [fd_msg], si
        mov byte [fd_mode], 3
        mov word [fd_btns+8], fd_s_disc
        jmp fd_draw

fd_save:
        call fd_init
        mov byte [fd_mode], 2
        mov byte [fd_len], 0
        mov byte [fd_drive], 0
        mov word [fd_btns+8], fd_s_sbtn
        call fd_scan
        jmp fd_draw

fd_open:
        call fd_init
        mov byte [fd_mode], 1
        mov byte [fd_drive], 0
        mov word [fd_btns+8], fd_s_obtn
        call fd_scan
        jmp fd_draw

fd_scan:                        ; files of this type on fd_drive
        mov byte [fd_n], 0
        mov byte [fd_first], 0
        mov byte [fd_sel], 0xFF
        mov byte [fd_err], 0
        mov dl, [fd_drive]
        API SYS_MOUNT
        jc .bad
        xor si, si
        API SYS_DIROPEN
.e:     mov di, fd_ent
        API SYS_DIRNEXT
        jc .x
        test byte [fd_ent+11], 0x1E
        jnz .e
        mov si, fd_ent+8
        mov di, fd_ext
        mov cx, 3
        repe cmpsb
        jne .e
        cmp byte [fd_n], FD_MAX
        jae .x
        mov al, 11
        mul byte [fd_n]
        mov di, ax
        add di, fd_list
        mov si, fd_ent
        mov cx, 11
        rep movsb
        inc byte [fd_n]
        jmp .e
.bad:   mov byte [fd_err], 1
.x:     cmp byte [fd_mode], 1
        jne .r
        cmp byte [fd_n], 0
        je .r
        mov byte [fd_sel], 0
.r:     ret

; 11-byte name at SI -> "NAME.EXT" at DI
fd_pretty:
        mov cx, 8
.n:     lodsb
        cmp al, ' '
        je .s
        stosb
.s:     loop .n
        mov al, '.'
        stosb
        mov cx, 3
.e:     lodsb
        stosb
        loop .e
        mov byte [di], 0
        ret

fd_draw:
        mov cx, [g_top]
        mov di, [g_scrh]
        sub di, cx
        xor bx, bx
        mov si, 640
        call gui_clear
        mov bx, 72              ; dialog with a double border
        mov cx, [g_top]
        inc cx
        mov si, 496
        mov di, [fd_lh]
        add di, [g_fh]
        add di, [g_fh]
        add di, 36
        mov [fd_ph], di
        call gui_frame
        mov bx, 76
        mov cx, [g_top]
        add cx, 3
        mov si, 488
        mov di, [fd_ph]
        sub di, 4
        call gui_frame
        mov ax, [g_top]
        add ax, 7
        cmp byte [fd_mode], 3
        je .ask
        mov si, fd_s_open
        cmp byte [fd_mode], 1
        je .t
        mov si, fd_s_save
.t:     mov bx, 96
        mov cx, ax
        mov al, BLACK
        mov dl, 1
        API SYS_TEXT
        mov al, [fd_drive]
        add al, 'A'
        mov [fd_s_drv+6], al
        mov si, fd_btns
        mov al, 2
        call gui_button
        mov si, fd_btns+10
        xor al, al
        call gui_button
        mov si, fd_btns+20
        xor al, al
        call gui_button
        call fd_drawlist
        cmp byte [fd_mode], 2
        jne .r
        call fd_field
.r:     ret
.ask:   mov si, ic_caution
        mov bx, 13
        mov cx, [fd_ly]
        xor dl, dl
        call gui_icon
        TEXT [fd_msg], 144, [fd_ly], BLACK
        mov si, fd_btns
        mov al, 2
        call gui_button
        mov si, fd_btns+10
        xor al, al
        call gui_button
        ret

fd_drawlist:
        RECT 96, [fd_ly], 265, [fd_lh], WHITE
        mov bx, 96
        mov cx, [fd_ly]
        mov si, 265
        mov di, [fd_lh]
        call gui_frame
        cmp byte [fd_err], 0
        je .ok
        mov ax, [fd_ly]
        add ax, 3
        TEXT fd_s_nr, 112, ax, BLACK
        jmp .sb
.ok:    mov byte [fd_i], 0
.l:     mov al, [fd_i]
        cmp al, FD_ROWS
        jae .sb
        add al, [fd_first]
        cmp al, [fd_n]
        jae .sb
        mov [fd_k], al
        mov al, [fd_i]
        xor ah, ah
        mul word [fd_rh]
        add ax, [fd_ly]
        add ax, 2
        mov [fd_y], ax
        mov al, 11
        mul byte [fd_k]
        mov si, ax
        add si, fd_list
        mov di, fd_line
        call fd_pretty
        mov byte [fd_c], BLACK
        mov al, [fd_k]
        cmp al, [fd_sel]
        jne .nh
        mov byte [fd_c], WHITE
        RECT 97, [fd_y], 263, [fd_rh], BLACK
.nh:    TEXT fd_line, 112, [fd_y], [fd_c]
        inc byte [fd_i]
        jmp .l
.sb:    mov si, fd_sb
        mov al, [fd_first]
        xor ah, ah
        xor dx, dx
        mov dl, [fd_n]
        sub dl, FD_ROWS
        jnc .m
        xor dl, dl
.m:     jmp gui_scroll

fd_field:                       ; the name being typed
        mov ax, [fd_ly]
        add ax, [fd_lh]
        add ax, 8
        mov [fd_y], ax
        dec ax
        dec ax
        mov cx, ax
        mov di, [g_fh]
        add di, 5
        RECT 96, cx, 265, di, WHITE
        TEXT fd_s_name, 96, [fd_y], BLACK
        mov bx, 144
        mov cx, [fd_y]
        sub cx, 2
        mov si, 217
        mov di, [g_fh]
        add di, 4
        call gui_frame
        mov di, fd_line
        mov si, fd_typed
        mov cl, [fd_len]
        xor ch, ch
        jcxz .nt
        rep movsb
.nt:    mov al, '_'
        stosb
        mov al, ' '
        stosb
        mov al, '.'
        stosb
        mov si, fd_ext
        movsw
        movsb
        mov byte [di], 0
        TEXT fd_line, 152, [fd_y], BLACK
        ret

fd_build:                       ; fd_name from the typed text
        mov di, fd_name
        mov al, ' '
        mov cx, 8
        rep stosb
        mov si, fd_ext
        movsw
        movsb
        mov si, fd_typed
        mov di, fd_name
        mov cl, [fd_len]
        xor ch, ch
        rep movsb
        ret

fd_exists:                      ; ZF set if fd_name is already listed
        mov byte [fd_i], 0
.n:     mov al, [fd_i]
        cmp al, [fd_n]
        jae .no
        mov ah, 11
        mul ah
        mov si, ax
        add si, fd_list
        mov di, fd_name
        mov cx, 11
        repe cmpsb
        je .y
        inc byte [fd_i]
        jmp .n
.no:    or al, 1
        cmp al, 0
.y:     ret

fd_event:
        cmp al, EV_PAINT
        jne .k
        call fd_draw
        jmp .stay
.k:     cmp al, EV_KEY
        jne .c
        mov [fd_key], bx
        cmp bl, 27
        je .cancel
        cmp bl, 13
        je .default
        cmp byte [fd_mode], 3
        je .stay
        cmp bl, 9
        je .drive
        mov al, [fd_sel]
        cmp bh, 0x48
        jne .dn
        dec al
        jmp .mv
.dn:    cmp bh, 0x50
        jne .type
        inc al
.mv:    cmp al, [fd_n]
        jae .stay
        jmp .select
.type:  cmp byte [fd_mode], 2
        jne .stay
        mov al, [fd_key]
        cmp al, 8
        jne .ch
        cmp byte [fd_len], 0
        je .stay
        dec byte [fd_len]
        jmp .retype
.ch:    cmp al, 'a'
        jb .u
        cmp al, 'z'
        ja .stay
        sub al, 32
.u:     cmp al, '-'
        je .add
        cmp al, '_'
        je .add
        cmp al, '0'
        jb .stay
        cmp al, '9'
        jbe .add
        cmp al, 'A'
        jb .stay
        cmp al, 'Z'
        ja .stay
.add:   mov bl, [fd_len]
        cmp bl, 8
        jae .stay
        xor bh, bh
        mov [fd_typed+bx], al
        inc byte [fd_len]
.retype: cmp byte [fd_ask], 0
        je .f
        mov byte [fd_ask], 0
        mov word [fd_btns+8], fd_s_sbtn
        call fd_draw
        jmp .stay
.f:     call fd_field
.stay:  xor al, al
        ret
.c:     cmp al, EV_CLICK
        jne .stay
        mov [fd_cx], bx
        mov [fd_cy], cx
        mov si, fd_btns
        call gui_hit
        jc .default
        mov bx, [fd_cx]
        mov cx, [fd_cy]
        mov si, fd_btns+10
        call gui_hit
        jc .cancel
        cmp byte [fd_mode], 3
        je .stay
        mov bx, [fd_cx]
        mov cx, [fd_cy]
        mov si, fd_btns+20
        call gui_hit
        jc .drive
        mov ax, [fd_cy]
        sub ax, [fd_ly]
        cmp ax, [fd_lh]
        jae .stay
        cmp word [fd_cx], 360
        jae .bar
        cmp word [fd_cx], 96
        jb .stay
        sub ax, 2
        jb .stay
        xor dx, dx
        div word [fd_rh]
        add al, [fd_first]
        cmp al, [fd_n]
        jae .stay
        push ax
        API SYS_TICKS
        mov bx, ax
        sub ax, [fd_time]
        mov [fd_time], bx
        mov bx, ax
        pop ax
        cmp al, [fd_sel]
        jne .select
        cmp bx, 9
        jbe .default            ; double click
        jmp .stay
.select: mov [fd_sel], al
        cmp al, [fd_first]      ; keep it in view
        jae .v1
        mov [fd_first], al
.v1:    sub al, FD_ROWS-1
        jc .v2
        cmp al, [fd_first]
        jbe .v2
        mov [fd_first], al
.v2:    cmp byte [fd_mode], 2
        jne .list
        mov al, 11              ; saving: copy the clicked name
        mul byte [fd_sel]
        mov si, ax
        add si, fd_list
        mov di, fd_typed
        mov byte [fd_len], 0
        mov cx, 8
.cp:    lodsb
        cmp al, ' '
        je .cs
        stosb
        inc byte [fd_len]
.cs:    loop .cp
        call fd_field
.list:  call fd_drawlist
        jmp .stay
.bar:   cmp word [fd_cx], 376
        jae .stay
        mov si, fd_sb
        mov cx, [fd_cy]
        call gui_scrollhit
        mov bl, [fd_first]
        mov bh, -1
        cmp al, 1
        je .mvb
        mov bh, 1
        cmp al, 2
        je .mvb
        mov bh, -FD_ROWS
        cmp al, 3
        je .mvb
        mov bh, FD_ROWS
.mvb:   mov al, bl
        add al, bh
        jns .p1
        xor al, al
.p1:    mov bl, [fd_n]
        sub bl, FD_ROWS
        jnc .p2
        xor bl, bl
.p2:    cmp al, bl
        jbe .p3
        mov al, bl
.p3:    mov [fd_first], al
        jmp .list
.drive: mov al, [fd_drive]
        inc al
        cmp al, [fd_ndrv]
        jb .sd
        xor al, al
.sd:    mov [fd_drive], al
        mov byte [fd_ask], 0
        cmp byte [fd_mode], 2
        jne .so
        mov word [fd_btns+8], fd_s_sbtn
.so:    call fd_scan
        call fd_draw
        jmp .stay
.default:
        cmp byte [fd_mode], 3
        je .yes
        cmp byte [fd_mode], 1
        jne .dosave
        mov al, [fd_sel]
        cmp al, [fd_n]
        jae .stay
        mov ah, 11
        mul ah
        mov si, ax
        add si, fd_list
        mov di, fd_name
        mov cx, 11
        rep movsb
        jmp .yes
.dosave: cmp byte [fd_len], 0
        je .stay
        call fd_build
        cmp byte [fd_ask], 0
        jne .yes
        call fd_exists
        jne .yes
        mov byte [fd_ask], 1    ; ask before writing over a file
        mov word [fd_btns+8], fd_s_repl
        call fd_draw
        mov ax, [g_top]
        add ax, 7
        TEXT fd_s_warn, 232, ax, BLACK
        jmp .stay
.yes:   mov word [fd_dir], 0
        mov al, 1
        ret
.cancel: mov al, 2
        ret

; buttons: default, Cancel, Drive (y and height filled in by fd_init)
fd_btns dw 416, 0, 128, 0, fd_s_obtn
        dw 416, 0, 128, 0, fd_s_canc
        dw 416, 0, 128, 0, fd_s_drv
fd_sb   dw 360, 0, 0
fd_s_open db 'Open a file', 0
fd_s_save db 'Save as', 0
fd_s_obtn db 'Open', 0
fd_s_sbtn db 'Save', 0
fd_s_repl db 'Replace', 0
fd_s_disc db 'Discard', 0
fd_s_canc db 'Cancel', 0
fd_s_drv  db 'Drive A:', 0
fd_s_name db 'Name:', 0
fd_s_nr   db 'Drive not ready', 0
fd_s_warn db 'That name exists. Replace?', 0
fd_s_txt  db 'TXT'
