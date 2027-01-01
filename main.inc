; ---------------------------------------------------------------- main loop
main:   mov ax, 320
        mov [curx], ax
        mov [mx], ax
        mov ax, [scr_h]
        shr ax, 1
        mov [cury], ax
        mov [my], ax
        mov word [dxacc], 0
        mov word [dyacc], 0
        call cur_show
.loop:  call mouse_poll
        mov ah, 1
        int 0x16
        jz .tick
        xor ah, ah
        int 0x16
        push ax
        call cur_hide
        pop ax
        call key
.tick:  call ticks
        mov bx, ax
        sub bx, [last_tick]
        cmp bx, 9               ; about twice a second
        jb .mouse
        mov [last_tick], ax
        mov byte [cs:ev_slot], 0
.tk:    mov al, EV_TICK         ; every open app runs, visible or not
        mov bl, [ev_slot]
        call call_slot
        inc byte [ev_slot]
        cmp byte [ev_slot], MAXSLOT
        jb .tk
.mouse: cli
        xor ax, ax
        xchg ax, [dxacc]
        xor bx, bx
        xchg bx, [dyacc]
        sti
        add ax, [mx]
        jns .x1
        xor ax, ax
.x1:    cmp ax, 639
        jle .x2
        mov ax, 639
.x2:    mov [mx], ax
        cmp byte [is_ega], 0
        jne .y0
        sar bx, 1
.y0:    add bx, [my]
        jns .y1
        xor bx, bx
.y1:    mov cx, [scr_h]
        dec cx
        cmp bx, cx
        jle .y2
        mov bx, cx
.y2:    mov [my], bx
        mov dl, [buttons]
        and dl, 1
        cmp ax, [curx]
        jne .upd
        cmp bx, [cury]
        jne .upd
        cmp dl, [oldbtn]
        je .end
.upd:   mov [newbtn], dl
        push ax
        push bx
        call cur_hide
        pop word [cury]
        pop word [curx]
        cmp byte [menu], 0
        je .btn
        call item_at
        cmp al, [hover]
        je .btn
        mov [hover], al
        call draw_menu
.btn:   mov al, [oldbtn]
        mov dl, [newbtn]
        mov [oldbtn], dl
        cmp al, dl
        je .drag
        or dl, dl
        jz .release
        mov byte [armed], 0xFF
        cmp byte [menu], 0
        je .p
        call item_at            ; where the pointer really is
        mov [armed], al
        mov [hover], al
        call draw_menu
.p:     call press
        jmp .end
.release:
        cmp byte [dragging], 0
        je .m
        mov byte [dragging], 0
        mov al, EV_UP
        mov si, [curx]
        mov cx, [cury]
        call call_fg
        jmp .end
.m:     cmp byte [menu], 0
        je .end
        call item_at
        cmp al, 0xFF
        je .end
        cmp al, [armed]
        jne .end
        mov [hover], al
        call choose
.drag:  cmp byte [dragging], 0
        je .end
        mov al, EV_DRAG
        mov si, [curx]
        mov cx, [cury]
        call call_fg
.end:   call pending
        call cur_show
        cmp byte [bus_type], 0
        jne .loop
        hlt
        jmp .loop

item_at:                        ; AL = item under pointer or 0FFh
        call menu_x
        mov bx, [curx]
        sub bx, ax
        cmp bx, MENU_W
        jae .none
        xor cl, cl
.n:     cmp cl, [mcount]
        jae .none
        mov al, cl
        call item_y
        mov ax, [cury]
        sub ax, dx
        jb .nx
        cmp ax, [ih]
        jb .hit
.nx:    inc cl
        jmp .n
.none:  mov al, 0xFF
        ret
.hit:   mov al, cl
        ret

bar_at:                         ; AL = menu whose title is under the pointer
        mov ax, [curx]
        cmp ax, 32
        jae .1
        mov al, 1
        ret
.1:     cmp ax, 80
        jae .2
        mov al, 2
        ret
.2:     cmp ax, 608
        jb .0
        cmp byte [nopen], 0
        je .0
        mov al, 3
        ret
.0:     xor al, al
        ret

press:  cmp byte [dlg], 0
        jne dlg_click
        mov ax, [cury]
        cmp ax, [bar_h]
        jae .below
        call bar_at
        cmp al, [menu]
        je close_menu           ; same title again closes it
        push ax
        call close_menu
        pop ax
        or al, al
        jz .r0
        mov word [rpage], 0     ; (and opage) menus start at the first page
        jmp open_menu
.r0:    ret
.below: cmp byte [menu], 0
        je .app
        cmp byte [hover], 0xFF
        je close_menu
        ret
.app:   cmp byte [fg], 0xFF
        je desk_click
        cmp ax, [win_top]
        jae .click
        cmp word [curx], 32
        jae .r
        mov bl, [fg]
        jmp close_app
.r:     ret
.click: mov byte [dragging], 1
        mov al, EV_CLICK
        mov si, [curx]
        mov cx, [cury]
        jmp call_fg

choose:                         ; run the highlighted item of the open menu
        mov al, [menu]
        mov ah, [hover]
        push ax
        call close_menu
        pop ax
        cmp al, 1
        jne .2
        cmp ah, 0
        je about
        jmp ask_exit
.2:     cmp al, 2
        jne .3
        mov bl, [mcount]
        dec bl
        cmp ah, bl
        je refresh
        cmp ah, [mapps]
        jae .more
        add ah, [rpage]
        mov al, 12
        mul ah
        mov si, ax
        add si, found
        mov dl, [si]
        inc si
        jmp run_app
.3:     cmp ah, [mapps]
        jae .more
        mov bl, ah
        xor bh, bh
        mov bl, [mslot+bx]
        jmp focus
.more:  mov bx, rpage           ; "More...": the next page of the same menu
        cmp al, 2
        je .pg
        mov bx, opage
.pg:    mov ah, [mapps]
        add [bx], ah
        call open_menu
        mov byte [hover], 0
        jmp draw_menu
.r:     ret

; Alt+O: running apps.  F10 / Alt+Space: menus. Both are reserved.
key:    cmp byte [dlg], 0
        jne dlg_key
        cmp ax, 0x1800          ; Alt+O
        jne .nx
        cmp byte [menu], 3
        je close_menu
        call close_menu
        cmp byte [nopen], 0
        je .r
        mov al, 3
        jmp .openk
.nx:    cmp ah, 0x44            ; F10
        je .f10
        cmp ax, 0x3920
        jne .nsp
        push es
        mov bx, 0x40
        mov es, bx
        test byte [es:0x17], 8
        pop es
        jnz .f10
.nsp:   cmp byte [menu], 0
        jne .inmenu
        cmp al, 27              ; Esc closes apps that do not use it
        jne .app
        mov bl, [fg]
        cmp bl, 0xFF
        je .r
        push es
        call slot_rec
        jz .noesc
        test byte [es:R_FLAGS], 1
.noesc: pop es
        jz close_app
.app:   mov si, ax
        mov al, EV_KEY
        jmp call_fg
.f10:   cmp byte [menu], 0
        jne close_menu
        mov al, 1
.openk: mov word [rpage], 0
        call open_menu
        mov byte [hover], 0
        jmp draw_menu
.inmenu:
        cmp al, 27
        je close_menu
        cmp al, 13
        jne .arrows
        cmp byte [hover], 0xFF
        jne choose
        ret
.arrows:
        mov al, [hover]
        cmp ah, 0x50
        jne .up
        inc al
        cmp al, [mcount]
        jb .set
        xor al, al
        jmp .set
.up:    cmp ah, 0x48
        jne .side
        dec al
        cmp al, [mcount]
        jb .set
        mov al, [mcount]
        dec al
.set:   mov [hover], al
        jmp draw_menu
.side:  mov bl, 3               ; left / right walk the menus
        cmp byte [nopen], 0
        jne .h
        mov bl, 2
.h:     mov al, [menu]
        cmp ah, 0x4D
        jne .left
        inc al
        cmp al, bl
        jbe .go
        mov al, 1
        jmp .go
.left:  cmp ah, 0x4B
        jne .r
        dec al
        jnz .go
        mov al, bl
.go:    push ax
        call close_menu
        pop ax
        jmp .openk
.r:     ret
