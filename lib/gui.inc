; MiniSys widget library: buttons, frames, icons, scroll bars
; A button is 5 words: x, y, w, h, label.  x must be a multiple of 8.
gui_init:
        API SYS_INFO
        mov [g_fh], cx
        mov [g_top], dx
        mov [g_scrh], bx
        mov word [g_ih], 16
        cmp bx, 200
        jne .e
        mov word [g_ih], 8
.e:     ret

; BX,CX,SI,DI = rectangle: clear it
gui_clear:
        mov al, WHITE
        API SYS_RECT
        ret
; black outline, one pixel
gui_frame:
        mov [g_x], bx
        mov [g_y], cx
        mov [g_w], si
        mov [g_h], di
        RECT [g_x], [g_y], [g_w], 1, BLACK
        mov cx, [g_y]
        add cx, [g_h]
        dec cx
        RECT [g_x], cx, [g_w], 1, BLACK
        RECT [g_x], [g_y], 1, [g_h], BLACK
        mov bx, [g_x]
        add bx, [g_w]
        dec bx
        RECT bx, [g_y], 1, [g_h], BLACK
        ret

; SI = button, AL = 1 highlighted, 2 default (heavy ring)
gui_button:
        mov [g_style], al
        mov di, g_b
        push es
        push ds
        pop es
        mov cx, 5
        rep movsw
        pop es
        test byte [g_style], 2
        jz .n
        mov bx, [g_b]
        sub bx, 4
        mov cx, [g_b+2]
        sub cx, 3
        mov si, [g_b+4]
        add si, 8
        mov di, [g_b+6]
        add di, 6
        call .round
        mov bx, [g_b]
        sub bx, 2
        mov cx, [g_b+2]
        dec cx
        mov si, [g_b+4]
        add si, 4
        mov di, [g_b+6]
        add di, 2
        RECT bx, cx, si, di, WHITE
.n:     RECT [g_b], [g_b+2], [g_b+4], [g_b+6], WHITE
        mov bx, [g_b]
        mov cx, [g_b+2]
        mov si, [g_b+4]
        mov di, [g_b+6]
        test byte [g_style], 1
        jz .o
        mov al, BLACK
        API SYS_RECT
        call .knock
        jmp .t
.o:     call .round
.t:     mov si, [g_b+8]
        xor cx, cx
.l:     lodsb
        or al, al
        jz .c
        add cx, 8
        jmp .l
.c:     mov bx, [g_b+4]
        sub bx, cx
        shr bx, 1
        add bx, [g_b]
        add bx, 4
        and bx, 0xFFF8
        mov cx, [g_b+6]
        sub cx, [g_fh]
        shr cx, 1
        add cx, [g_b+2]
        mov al, BLACK
        test byte [g_style], 1
        jz .p
        mov al, WHITE
.p:     mov si, [g_b+8]
        xor dl, dl
        API SYS_TEXT
        ret
.round: push bx                 ; outline with the corners cut
        push cx
        push si
        push di
        call gui_frame
        pop di
        pop si
        pop cx
        pop bx
.knock: mov [g_x], bx
        mov [g_y], cx
        add bx, si
        dec bx
        add cx, di
        dec cx
        mov [g_w], bx
        mov [g_h], cx
        RECT [g_x], [g_y], 1, 1, WHITE
        RECT [g_w], [g_y], 1, 1, WHITE
        RECT [g_x], [g_h], 1, 1, WHITE
        RECT [g_w], [g_h], 1, 1, WHITE
        ret

; table of buttons ending in 0FFFFh
gui_buttons:                    ; SI = table: draw them all
.n:     cmp word [si], 0xFFFF
        je .x
        push si
        xor al, al
        call gui_button
        pop si
        add si, 10
        jmp .n
.x:     ret
gui_place:                      ; SI = table: move every button down by g_top
        mov ax, [g_top]
.n:     cmp word [si], 0xFFFF
        je .x
        add [si+2], ax
        add si, 10
        jmp .n
.x:     ret
gui_hit:                        ; SI = button, BX,CX = point. CF = inside
        mov ax, bx
        sub ax, [si]
        cmp ax, [si+4]
        jae .x
        mov ax, cx
        sub ax, [si+2]
        cmp ax, [si+6]
.x:     ret
gui_which:                      ; SI = table -> AL = index or 0FFh
        xor dl, dl
.n:     cmp word [si], 0xFFFF
        je .no
        call gui_hit
        jc .y
        add si, 10
        inc dl
        jmp .n
.y:     mov al, dl
        ret
.no:    mov al, 0xFF
        ret

; SI = 16x16 icon, BX = column (x/8), CX = line, DL = 1 inverted
gui_icon:
        mov di, g_icon
        push es
        push ds
        pop es
        push cx
        mov cx, 16
.c:     lodsw
        or dl, dl
        jz .s
        not ax
.s:     stosw
        loop .c
        pop cx
        pop es
        mov si, g_icon
        mov di, [g_ih]
        mov dx, 0x0202          ; width 2, stride 2
        cmp di, 16
        je .b
        mov dh, 4               ; CGA: every other line
.b:     API SYS_BLIT
        ret

; scroll bar: SI = {x, y, height}, AX = position, DX = last position
gui_scroll:
        mov [g_pos], ax
        mov [g_max], dx
        mov bx, [si]
        mov [g_sx], bx
        mov cx, [si+2]
        mov [g_sy], cx
        mov di, [si+4]
        mov [g_sh], di
        mov si, 16
        call gui_clear
        mov bx, [g_sx]          ; grey track
        shr bx, 1
        shr bx, 1
        shr bx, 1
        mov cx, [g_sy]
        mov di, [g_sh]
        mov dl, 2
        mov si, g_grey
        API SYS_PATTERN
        mov bx, [g_sx]
        shr bx, 1
        shr bx, 1
        shr bx, 1
        push bx
        mov cx, [g_sy]
        mov si, ic_up
        xor dl, dl
        call gui_icon
        pop bx
        mov cx, [g_sy]
        add cx, [g_sh]
        sub cx, [g_ih]
        mov si, ic_down
        xor dl, dl
        call gui_icon
        xor ax, ax              ; scroll box
        cmp word [g_max], 0
        je .t
        mov ax, [g_sh]
        sub ax, [g_ih]
        sub ax, [g_ih]
        sub ax, [g_ih]
        mul word [g_pos]
        div word [g_max]
.t:     add ax, [g_sy]
        add ax, [g_ih]
        mov [g_ty], ax
        RECT [g_sx], ax, 16, [g_ih], WHITE
        mov bx, [g_sx]
        mov cx, [g_ty]
        mov si, 16
        mov di, [g_ih]
        call gui_frame
        mov bx, [g_sx]
        mov cx, [g_sy]
        mov si, 16
        mov di, [g_sh]
        jmp gui_frame

; SI = scroll bar, CX = line clicked -> AL 1 up, 2 down, 3 page up, 4 page down
gui_scrollhit:
        mov ax, cx
        sub ax, [si+2]
        mov bl, 1
        cmp ax, [g_ih]
        jb .x
        mov bx, [si+4]
        sub bx, [g_ih]
        cmp ax, bx
        mov bl, 2
        jae .x
        mov bl, 3
        cmp cx, [g_ty]
        jb .x
        mov bl, 4
.x:     mov al, bl
        ret

g_grey  db 0xAA,0x55,0xAA,0x55,0xAA,0x55,0xAA,0x55
%include "icons.inc"
