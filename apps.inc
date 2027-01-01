; ---------------------------------------------------------------- programs
; An app is a flat binary:  db 'MA'  dw entry, title, memory_size, flags
; The loader allocates memory_size bytes for it. Events arrive in AL
; (BX/SI, CX = data); services are INT 60h. Multitasking is cooperative.
EV_INIT  equ 1
EV_PAINT equ 2
EV_CLICK equ 3
EV_KEY   equ 4
EV_TICK  equ 5
EV_OPEN  equ 6
EV_DRAG  equ 7
EV_UP    equ 8

call_fg:                        ; AL event, CX, SI
        mov bl, [fg]
call_slot:                      ; BL = slot
        cmp bl, 2
        jae .r
        xor bh, bh
        cmp byte [slot_on+bx], 0
        je .r
        push word [run]
        mov [run], bl
        shl bx, 1
        mov dx, [slot_seg+bx]
        mov bx, [slot_entry+bx]
        mov [appvec], bx
        mov [appvec+2], dx
        mov bx, si
        push ds
        push es
        mov ds, dx
        mov es, dx
        call far [cs:appvec]
        pop es
        pop ds
        cld
        pop word [run]
.r:     ret

repaint:
        mov bl, [fg]
        cmp bl, 0xFF
        je desktop
        call draw_bar
        call frame
        mov al, EV_PAINT
        jmp call_fg

focus:  mov [fg], bl
        mov byte [dragging], 0
        jmp repaint

run_app:                        ; DL = drive, SI = 8.3 name
        mov word [label], 0
        mov [rdrive], dl
        mov [rname], si
        xor bx, bx
.find:  cmp byte [slot_on+bx], 0
        je .nx
        mov al, 11
        mul bl
        mov di, ax
        add di, slot_name
        mov si, [rname]
        mov cx, 11
        repe cmpsb
        je focus
.nx:    inc bx
        cmp bx, 2
        jb .find
        xor bx, bx
        cmp byte [slot_on], 0
        je .load
        inc bx
        cmp byte [slot_on+1], 0
        je .load
        mov al, D_FULL
        jmp dlg_open
.load:  mov [newslot], bl
        call load_app
        jnc .ok
        mov al, D_FAIL
        jmp dlg_open
.ok:    mov bl, [newslot]
        xor bh, bh
        mov al, 11
        mul bl
        mov di, ax
        add di, slot_name
        mov si, [rname]
        mov cx, 11
        rep movsb
        mov byte [slot_on+bx], 1
        mov byte [slot_dirty+bx], 0
        mov [fg], bl
        call draw_bar
        call frame
        mov al, EV_INIT
        call call_fg
        mov al, EV_PAINT
        jmp call_fg

load_app:                       ; [rname] on [rdrive] into [newslot]. CF
        mov si, [rname]
        mov di, fname
        mov cx, 11
        rep movsb
        mov dl, [rdrive]
        xor bx, bx
        xor al, al
        call f_open
        jc .fail
        mov [lh_], ax
        mov [lsize], cx
        mov bx, ax
        mov cx, 10
        mov word [ubuf], apphdr
        mov [ubuf_seg], ds
        call f_read
        jc .close
        cmp word [apphdr], 'MA'
        jne .close
        mov ax, [apphdr+6]      ; memory wanted (code + data)
        cmp ax, [lsize]
        jb .close
        add ax, 15
        jc .close
        mov cl, 4
        shr ax, cl
        mov bx, ax
        mov [lparas], ax
        mov dl, [newslot]
        inc dl
        mov si, [rname]
        call mem_alloc
        jc .close
        mov [lseg], ax
        push es                 ; zero the whole block
        mov es, ax
        mov bx, [lparas]
.z:     xor di, di
        xor ax, ax
        mov cx, 8
        rep stosw
        mov ax, es
        inc ax
        mov es, ax
        dec bx
        jnz .z
        mov es, [lseg]
        xor di, di
        mov si, apphdr
        mov cx, 10
        rep movsb
        pop es
        mov ax, [lseg]
        mov [ubuf_seg], ax
        mov word [ubuf], 10
        mov bx, [lh_]
        mov cx, [lsize]
        sub cx, 10
        call f_read
        jc .free
        mov bl, [newslot]
        xor bh, bh
        mov al, [apphdr+8]
        mov [slot_flags+bx], al
        mov al, 32
        mul bl
        mov di, ax
        add di, titles
        shl bx, 1
        mov ax, [lseg]
        mov [slot_seg+bx], ax
        mov ax, [apphdr+2]
        mov [slot_entry+bx], ax
        push ds
        mov si, [apphdr+4]
        mov ds, [lseg]
        mov cx, 31
.t:     lodsb
        stosb
        or al, al
        loopnz .t
        pop ds
        call .shut
        clc
        ret
.free:  mov ax, [lseg]
        call mem_free
.close: call .shut
.fail:  stc
        ret
.shut:  mov bx, [lh_]
        xor al, al
        jmp f_close

close_app:                      ; BL = slot
        xor bh, bh
        cmp byte [slot_dirty+bx], 0
        je do_close
        mov [closing], bl
        mov al, D_CLOSE
        jmp dlg_open
do_close:
        xor bh, bh
        mov byte [slot_on+bx], 0
        mov byte [slot_dirty+bx], 0
        mov byte [dragging], 0
        push bx
        mov dl, bl
        inc dl
        call mem_free_owner
        pop bx
        xor bl, 1
        cmp byte [slot_on+bx], 0
        jne .s
        mov bl, 0xFF
.s:     mov [fg], bl
        jmp repaint

ask_exit:
        mov al, [slot_dirty]
        or al, [slot_dirty+1]
        jz shutdown
        mov al, D_EXIT
        jmp dlg_open

pending:                        ; a document handed over by FMAN
        cmp byte [pend], 0
        je .r
        mov byte [pend], 0
        mov si, n_fman
        cmp byte [doc_name+8], 'D'
        je .a
        mov si, n_swrite
        cmp byte [doc_name+8], 'T'
        je .a
        mov si, n_brush
.a:     mov [papp], si
        mov dl, [bootdrv]
        call run_app
        cmp byte [dlg], 0
        jne .r
        mov bl, [fg]
        cmp bl, 2
        jae .r
        mov al, 11
        mul bl
        mov di, ax
        add di, slot_name
        mov si, [papp]
        mov cx, 11
        repe cmpsb
        jne .r
        mov al, EV_OPEN
        jmp call_fg
.r:     ret

frame:  xor ax, ax              ; a Macintosh style window
        mov bx, [bar_h]
        inc bx
        mov cx, 640
        mov dx, [scr_h]
        sub dx, bx
        mov si, WHITE
        call box
        mov ax, [font_h]
        add ax, 4
        mov [th], ax
        mov word [stripe], 2
.st:    mov bx, [bar_h]
        inc bx
        add bx, [stripe]
        mov ax, 3
        mov cx, 634
        mov dx, 1
        mov si, BLACK
        call box
        add word [stripe], 2
        mov ax, [stripe]
        inc ax
        cmp ax, [th]
        jb .st
        xor ax, ax              ; line under the title bar
        mov bx, [bar_h]
        inc bx
        add bx, [th]
        mov cx, 640
        mov dx, 1
        call box
        mov ax, 8               ; close box in its own white gap
        mov bx, [bar_h]
        add bx, 3
        mov cx, 24
        mov dx, [th]
        sub dx, 4
        mov si, WHITE
        call box
        mov ax, 12
        mov cx, 16
        mov si, BLACK
        call box
        mov ax, 13
        inc bx
        mov cx, 14
        sub dx, 2
        mov si, WHITE
        call box
        mov al, 32              ; title on a white patch
        mul byte [fg]
        add ax, titles
        mov [tptr], ax
        mov si, ax
        xor cx, cx
.len:   lodsb
        or al, al
        jz .l
        inc cx
        jmp .len
.l:     mov ax, 80
        sub ax, cx
        shr ax, 1
        mov cl, 3
        shl ax, cl              ; where ctext will start
        sub ax, 8
        mov cx, 648
        sub cx, ax
        sub cx, ax
        mov bx, [bar_h]
        add bx, 2
        mov dx, [th]
        sub dx, 2
        mov si, WHITE
        call box
        mov byte [color], BLACK
        mov si, [tptr]
        mov dx, [bar_h]
        add dx, 3
        jmp ctext

set_wintop:
        mov ax, [bar_h]
        add ax, [font_h]
        add ax, 6
        mov [win_top], ax
        ret

; ---------------------------------------------------------------- system calls
; INT 60h, AH = function. AX BX CX DX SI DI may change; DS ES BP are kept.
api_install:
        push es
        xor ax, ax
        mov es, ax
        mov word [es:0x60*4], api
        mov [es:0x60*4+2], cs
        pop es
        ret

api:    sti
        cld
        push ds
        push es
        push bp
        mov [cs:c_ds], ds
        mov [cs:c_es], es
        push cs
        pop ds
        push cs
        pop es
        mov bp, bx
        mov bl, ah
        xor bh, bh
        shl bx, 1
        xchg bp, bx
        call [cs:apitab+bp]
        pop bp
        pop es
        pop ds
        retf 2

apitab  dw a_info, a_rect, a_text, a_drives, a_mount, a_diropen, a_dirnext
        dw a_open, a_read, a_write, a_close, a_memwalk, a_blit
        dw a_opendoc, a_getdoc, a_dirty, a_ticks, a_pattern

may_draw:
        push ax
        mov al, [run]
        cmp al, [fg]
        jne .x
        cmp byte [menu], 0
        jne .x
        cmp byte [dlg], 0
        jne .x
        call cur_hide
        xor al, al
.x:     pop ax
        ret

a_info: call set_wintop         ; 0: BX height, CX font height, DX content top
        mov bx, [scr_h]
        mov cx, [font_h]
        mov dx, [win_top]
        ret
a_rect: mov [color], al         ; 1: BX x, CX y, SI w, DI h, AL colour
        mov [rx], bx
        mov [ry], cx
        mov [rw], si
        mov [rh], di
        push ax
        push bx
        push cx
        push dx
        push si
        push di
        call may_draw
        pop di
        pop si
        pop dx
        pop cx
        pop bx
        pop ax
        jne .x
        call fill
.x:     ret
a_text: push ax                 ; 2: DS:SI, BX x, CX y, AL colour, DL bold
        push bx
        push cx
        push dx
        push si
        call may_draw
        pop si
        pop dx
        pop cx
        pop bx
        pop ax
        jne .x
        mov [color], al
        mov [bold], dl
        push ds
        mov ds, [c_ds]
        mov di, strbuf
        mov dx, cx
        mov cx, 80
.c:     lodsb
        stosb
        or al, al
        loopnz .c
        xor al, al
        stosb
        pop ds
        mov si, strbuf
        call text
        mov byte [bold], 0
.x:     ret
a_drives:                       ; 3: AL = floppy drives
        int 0x11
        xor bl, bl
        test al, 1
        jz .n
        mov cl, 6
        shr al, cl
        and al, 3
        mov bl, al
        inc bl
.n:     mov al, bl
        ret
a_mount:                        ; 4: DL drive
        jmp mount
a_diropen:                      ; 5: SI = folder cluster
        mov bx, si
        jmp dir_open
a_dirnext:                      ; 6: ES:DI = 32-byte entry
        push di
        call dir_next
        pop di
        jc .x
        mov si, bx
        mov es, [c_es]
        mov cx, 16
        rep movsw
        clc
.x:     ret
a_open:                         ; 7: DS:SI name11, DL drive, BX folder, AL mode
        push ds
        mov ds, [c_ds]
        mov di, fname
        mov cx, 11
        rep movsb
        pop ds
        jmp f_open              ; -> AX handle, CX size
a_read:                         ; 8: BX handle, CX count, ES:DI
        mov [ubuf], di
        mov ax, [c_es]
        mov [ubuf_seg], ax
        jmp f_read              ; -> AX bytes
a_write:                        ; 9: BX handle, CX count, DS:SI
        mov [ubuf], si
        mov ax, [c_ds]
        mov [ubuf_seg], ax
        jmp f_write
a_close:                        ; 10: BX handle, AL = 1 abandon
        jmp f_close
a_memwalk:                      ; 11: BX = block (0 = first), ES:DI = name[9]
        or bx, bx               ; -> AX next block (0 = last), CX size, DL owner
        jnz .h
        mov bx, [mem_first]
.h:     push ds
        mov ds, bx
        mov dl, [0]
        mov cx, [2]
        mov si, 4
        mov es, [cs:c_es]
        push cx
        mov cx, 9
        rep movsb
        pop cx
        pop ds
        mov ax, bx
        add ax, cx
        inc ax
        cmp ax, [mem_top]
        jb .x
        xor ax, ax
.x:     ret
a_blit:                         ; 12: 1-bit image DS:SI, BX column (x/8),
        push bx                 ;     CX line, DI height, DL width, DH stride
        push cx
        push dx
        push si
        push di
        call may_draw
        pop di
        pop si
        pop dx
        pop cx
        pop bx
        jne .x
        mov [bl_col], bx
        mov [bl_y], cx
        mov [bl_h], di
        mov [bl_w], dl
        mov [bl_s], dh
        call ega_raw
        mov es, [vseg]
        mov bp, [bl_y]
.row:   cmp word [bl_h], 0
        je .x
        cmp bp, [scr_h]
        jae .x
        mov di, bp
        shl di, 1
        mov di, [rowtab+di]
        add di, [bl_col]
        mov cl, [bl_w]
        xor ch, ch
        mov bl, [bl_s]
        xor bh, bh
        push si
        push ds
        mov ds, [c_ds]
        rep movsb
        pop ds
        pop si
        add si, bx
        inc bp
        dec word [bl_h]
        jmp .row
.x:     ret
a_opendoc:                      ; 13: DL drive, BX folder, DS:SI name11
        mov [doc_drv], dl
        mov [doc_dir], bx
        push ds
        mov ds, [c_ds]
        mov di, doc_name
        mov cx, 11
        rep movsb
        pop ds
        mov byte [pend], 1
        ret
a_getdoc:                       ; 14: ES:DI = name11; BX folder, DL drive
        mov es, [c_es]
        mov si, doc_name
        mov cx, 11
        rep movsb
        mov bx, [doc_dir]
        mov dl, [doc_drv]
        ret
a_pattern:                      ; 17: DS:SI 8 bytes, BX column, CX line,
        push bx                 ;     DI height, DL width in bytes
        push cx
        push dx
        push si
        push di
        call may_draw
        pop di
        pop si
        pop dx
        pop cx
        pop bx
        jne .x
        mov bp, cx
        mov [bl_col], bx
        mov [bl_h], di
        mov [bl_w], dl
        push ds
        mov ds, [c_ds]
        mov di, patbuf
        mov cx, 8
        rep movsb
        pop ds
        call ega_raw
        mov es, [vseg]
.row:   cmp word [bl_h], 0
        je .x
        cmp bp, [scr_h]
        jae .x
        mov di, bp
        shl di, 1
        mov di, [rowtab+di]
        add di, [bl_col]
        mov bx, bp
        and bx, 7
        mov al, [patbuf+bx]
        mov cl, [bl_w]
        xor ch, ch
        rep stosb
        inc bp
        dec word [bl_h]
        jmp .row
.x:     ret
a_ticks:                        ; 16: AX = BIOS ticks
        jmp ticks
a_dirty:                        ; 15: AL = 1 unsaved work
        mov bl, [run]
        xor bh, bh
        mov [slot_dirty+bx], al
        ret

n_fman  db 'FMAN    APP'
n_swrite db 'SWRITE  APP'
n_brush  db 'BRUSH   APP'
fg      db 0xFF
run     db 0xFF
ev_slot db 0
last_tick dw 0
dragging db 0
newslot db 0
closing db 0
rdrive  db 0
rname   dw 0
papp    dw 0
pend    db 0
doc_drv db 0
doc_dir dw 0
doc_name times 11 db 0
slot_on    db 0, 0
slot_dirty db 0, 0
slot_flags db 0, 0
slot_seg   dw 0, 0
slot_entry dw 0, 0
slot_name  times 22 db 0
titles     times 64 db 0
apphdr  times 10 db 0
lh_     dw 0
th      dw 0
stripe  dw 0
tptr    dw 0
lsize   dw 0
lparas  dw 0
lseg    dw 0
bl_col  dw 0
patbuf  times 8 db 0
bl_y    dw 0
bl_h    dw 0
bl_w    db 0
bl_s    db 0
bootdrv db 0
appvec  dw 0, 0
win_top dw 0
c_ds    dw 0
c_es    dw 0
strbuf  times 82 db 0
