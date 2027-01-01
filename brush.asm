; BRUSH - MiniSys paint program. 448 x 160, black and white, 1-bit BMP files
%include "lib/minisys.inc"
        HEADER s_title, 1
CVW     equ 448
CVH     equ 160
STRIDE  equ CVW/8
CCOL    equ 9
CX0     equ CCOL*8
FSTACK  equ 1024                ; flood fill spans
T_PENCIL equ 0
T_BRUSH equ 1
T_LINE  equ 2
T_ERASE equ 3
T_RECT  equ 4
T_BLOCK equ 5
T_FILL  equ 6
T_SPRAY equ 7

entry:  push cs
        pop es
        cmp byte [picking], 0
        je .n
        cmp al, EV_TICK
        je .r
        cmp al, EV_OPEN
        je .o
        call fd_event
        cmp al, 1
        je chosen
        cmp al, 2
        jne .r
        mov byte [picking], 0
        call paint
.r:     retf
.n:     cmp al, EV_INIT
        je init
        cmp al, EV_PAINT
        je .p
        cmp al, EV_CLICK
        je click
        cmp al, EV_DRAG
        je drag
        cmp al, EV_UP
        je up
        cmp al, EV_KEY
        je key
        cmp al, EV_TICK
        je tick
        cmp al, EV_OPEN
        je .o
        retf
.p:     call paint
        retf
.o:     cmp byte [modified], 0
        je .load
        mov byte [after], 3
        call ask
        retf
.load:  mov byte [picking], 0
        mov di, name11
        API SYS_GETDOC
        mov [fdir], bx
        mov [drive], dl
        call load
        call paint
        retf

init:   call gui_init
        mov ax, [g_top]
        inc ax
        mov [cy0], ax
        mov ax, [g_scrh]
        sub ax, [g_fh]
        dec ax
        mov [sy], ax
        mov ax, [g_ih]
        add ax, 4
        mov [toolh], ax
        mov bx, [g_fh]
        add bx, 5
        mov si, btns
        mov cx, [g_top]
        inc cx
.b:     cmp word [si], 0xFFFF
        je .bd
        mov [si+2], cx
        mov [si+6], bx
        add cx, bx
        inc cx
        add si, 10
        jmp .b
.bd:    mov [paty], cx
        mov word [path_h], 10
        cmp word [g_scrh], 200
        je .c
        mov word [path_h], 16
.c:     API SYS_TICKS
        or ax, 1
        mov [seed], ax
        call blank
        call snapshot
        call untitled
        retf

blank:  mov di, canvas
        mov cx, STRIDE*CVH/2
        mov ax, 0xFFFF
        rep stosw
        ret
snapshot:                       ; remember the picture for Undo
        mov si, canvas
        mov di, undo
        mov cx, STRIDE*CVH/2
        rep movsw
        ret
restore:
        mov si, undo
        mov di, canvas
        mov cx, STRIDE*CVH/2
        rep movsw
        ret
do_undo:                        ; swap picture and snapshot (again = redo)
        mov bx, STRIDE*CVH-2
.s:     mov ax, [canvas+bx]
        xchg ax, [undo+bx]
        mov [canvas+bx], ax
        sub bx, 2
        jns .s
        call showall
        jmp mark
untitled:
        mov byte [named], 0
        mov si, s_untitled
        mov di, fname
        mov cx, 9
        rep movsb
        ret
dirty:  mov byte [modified], 1
        mov al, 1
        API SYS_DIRTY
        ret
clean:  mov byte [modified], 0
        xor al, al
        API SYS_DIRTY
        ret
mark:   cmp byte [modified], 0
        jne .r
        call dirty
        call status
.r:     ret

; ---------------------------------------------------------------- screen
paint:  cmp byte [picking], 0
        je .c
        mov al, EV_PAINT
        jmp fd_event
.c:     mov cx, [g_top]
        mov di, [g_scrh]
        sub di, cx
        xor bx, bx
        mov si, 640
        call gui_clear
        mov bx, CX0-1
        mov cx, [cy0]
        dec cx
        mov si, CVW+2
        mov di, CVH+2
        call gui_frame
        call showall
        mov byte [i], 0
.t:     call toolbtn
        inc byte [i]
        cmp byte [i], 8
        jb .t
        mov byte [i], 0
.w:     call sizebtn
        inc byte [i]
        cmp byte [i], 3
        jb .w
        mov si, btns
        call gui_buttons
        mov byte [i], 0
.p:     call patbtn
        inc byte [i]
        cmp byte [i], 8
        jb .p
status: mov cx, [sy]
        dec cx
        RECT 0, cx, 640, 1, BLACK
        mov di, [g_fh]
        RECT 0, [sy], 640, di, WHITE
        mov di, line
        mov si, fname
        call puts
        cmp byte [modified], 0
        je .m
        mov si, s_mod
        call puts
.m:     cmp word [msg], 0
        je .t
        mov si, [msg]
        call puts
.t:     TEXT line, 8, [sy], BLACK
        ret

toolcell:                       ; tool [i] -> [bx_],[by_]
        mov al, [i]
        xor ah, ah
        mov bl, al
        shr ax, 1
        mul word [toolh]
        add ax, [g_top]
        inc ax
        mov [by_], ax
        xor ax, ax
        test bl, 1
        jz .l
        mov ax, 32
.l:     mov [bx_], ax
        ret
toolbtn:
        call toolcell
        mov al, WHITE
        mov byte [inv], 0
        mov bl, [i]
        cmp bl, [tool]
        jne .n
        mov al, BLACK
        mov byte [inv], 1
.n:     mov [c], al
        mov di, [toolh]
        RECT [bx_], [by_], 32, di, [c]
        mov bl, [i]
        xor bh, bh
        shl bx, 1
        mov si, [icons+bx]
        mov bx, [bx_]
        shr bx, 1
        shr bx, 1
        shr bx, 1
        inc bx
        mov cx, [by_]
        add cx, 2
        mov dl, [inv]
        call gui_icon
        mov bx, [bx_]
        mov cx, [by_]
        mov si, 33
        mov di, [toolh]
        inc di
        jmp gui_frame

sizebtn:                        ; line width [i] below the tools
        mov al, [i]
        xor ah, ah
        mov bx, [path_h]
        mul bx
        mov bx, ax
        mov ax, [toolh]
        shl ax, 1
        shl ax, 1
        add ax, bx
        add ax, [g_top]
        add ax, 3
        mov [by_], ax
        mov di, [path_h]
        RECT 0, [by_], 65, di, WHITE
        mov bl, [i]
        xor bh, bh
        mov al, [widths+bx]
        xor ah, ah
        cmp word [g_scrh], 200
        jne .e
        inc ax
        shr ax, 1
.e:     mov di, ax
        mov cx, [path_h]
        sub cx, di
        shr cx, 1
        add cx, [by_]
        RECT 16, cx, 40, di, BLACK
        mov al, [i]
        cmp al, [size]
        jne .r
        mov cx, [path_h]
        shr cx, 1
        add cx, [by_]
        dec cx
        RECT 4, cx, 6, 3, BLACK
.r:     ret

patcell:                        ; pattern [i] -> [bx_],[by_] (2 x 4 grid)
        mov al, [i]
        xor ah, ah
        mov bl, al
        shr ax, 1
        mul word [path_h]
        add ax, [paty]
        inc ax
        mov [by_], ax
        mov ax, 536
        test bl, 1
        jz .l
        mov ax, 584
.l:     mov [bx_], ax
        ret
patbtn: call patcell
        mov al, [i]
        xor ah, ah
        mov cl, 3
        shl ax, cl
        add ax, pats
        mov si, ax
        mov bx, [bx_]
        shr bx, 1
        shr bx, 1
        shr bx, 1
        mov cx, [by_]
        mov di, [path_h]
        mov dl, 6
        API SYS_PATTERN
        mov bx, [bx_]
        mov cx, [by_]
        mov si, 48
        mov di, [path_h]
        inc di
        call gui_frame
        mov al, [i]
        cmp al, [pat]
        jne .r
        mov bx, [bx_]           ; the chosen one gets a double frame
        add bx, 2
        mov cx, [by_]
        add cx, 2
        mov si, 44
        mov di, [path_h]
        sub di, 3
        call gui_frame
        mov bx, [bx_]
        add bx, 3
        mov cx, [by_]
        add cx, 3
        mov si, 42
        mov di, [path_h]
        sub di, 5
        call gui_frame
.r:     ret

showall:
        mov word [y0], 0
        mov word [y1], CVH-1
show:   mov ax, STRIDE
        mul word [y0]
        add ax, canvas
        mov si, ax
        mov cx, [cy0]
        add cx, [y0]
        mov di, [y1]
        sub di, [y0]
        inc di
        mov bx, CCOL
        mov dl, STRIDE
        mov dh, STRIDE
        API SYS_BLIT
        ret

; ---------------------------------------------------------------- pixels
; AX = x, BX = y -> DI = canvas byte, DL = bit. CF clear if outside
locate: cmp ax, CVW
        jae .x
        cmp bx, CVH
        jae .x
        push ax
        push cx
        mov cx, ax
        mov ax, STRIDE
        mul bx
        mov di, ax
        mov ax, cx
        shr ax, 1
        shr ax, 1
        shr ax, 1
        add di, ax
        and cl, 7
        mov dl, 0x80
        shr dl, cl
        pop cx
        pop ax
        stc
        ret
.x:     clc
        ret

pset:   push di
        push dx
        push ax
        call locate
        jnc .x
        mov al, [ink]
        cmp byte [usepat], 0
        je .i
        push bx
        mov al, [pat]
        xor ah, ah
        shl ax, 1
        shl ax, 1
        shl ax, 1
        and bx, 7
        add bx, ax
        mov al, [pats+bx]
        pop bx
        and al, dl
.i:     or al, al
        jz .blk
        or [canvas+di], dl
        jmp .x
.blk:   not dl
        and [canvas+di], dl
.x:     pop ax
        pop dx
        pop di
        ret

dab:    push ax
        push bx
        push cx
        push dx
        mov dx, [pw]
.r:     push ax
        mov cx, [pw]
.c:     call pset
        inc ax
        loop .c
        pop ax
        inc bx
        dec dx
        jnz .r
        pop dx
        pop cx
        pop bx
        pop ax
        ret

rand:   mov ax, [seed]          ; 16 bit xorshift
        mov dx, ax
        mov cl, 7
        shl dx, cl
        xor ax, dx
        mov dx, ax
        mov cl, 9
        shr dx, cl
        xor ax, dx
        mov dx, ax
        mov cl, 8
        shl dx, cl
        xor ax, dx
        mov [seed], ax
        ret
spray:  mov word [n], 14
.n:     call rand
        mov bx, ax
        and ax, 15
        sub ax, 8
        add ax, [ax1]
        mov cl, 4
        shr bx, cl
        and bx, 15
        sub bx, 8
        add bx, [ay1]
        call pset
        dec word [n]
        jnz .n
        mov ax, [ay1]
        sub ax, 8
        jns .1
        xor ax, ax
.1:     mov [y0], ax
        mov ax, [ay1]
        add ax, 8
        cmp ax, CVH-1
        jbe .2
        mov ax, CVH-1
.2:     mov [y1], ax
        jmp show

; ---------------------------------------------------------------- flood fill
; Fill the area around (ax1,ay1) with the opposite colour, then lay the
; current pattern over every pixel that changed.
gpix:   call locate             ; AL = 1 white, 0 black
        jnc .x
        mov al, [canvas+di]
        and al, dl
        jz .x
        mov al, 1
.x:     ret

push_:  cmp word [sp_], FSTACK*4
        jae .x
        mov di, [sp_]
        mov [stack+di], ax
        mov [stack+di+2], bx
        add word [sp_], 4
.x:     ret

flood:  mov ax, [ax1]
        mov bx, [ay1]
        call gpix
        mov [target], al
        xor al, 1
        mov [ink], al
        mov byte [usepat], 0
        mov word [sp_], 0
        mov ax, [ax1]
        call push_
.pop:   cmp word [sp_], 0
        je .pat
        sub word [sp_], 4
        mov di, [sp_]
        mov ax, [stack+di]
        mov bx, [stack+di+2]
        push ax
        call gpix
        cmp al, [target]
        pop ax
        jne .pop
.left:  or ax, ax
        jz .go
        dec ax
        push ax
        call gpix
        cmp al, [target]
        pop ax
        je .left
        inc ax
.go:    mov word [above], 0     ; flags: a span already queued
        mov word [below], 0
.run:   cmp ax, CVW
        jae .pop
        push ax
        call gpix
        cmp al, [target]
        pop ax
        jne .pop
        call pset
        push bx
        dec bx
        mov si, above
        call .peek
        add bx, 2
        mov si, below
        call .peek
        pop bx
        inc ax
        jmp .run
.peek:  cmp bx, CVH
        jae .pk
        push ax
        call gpix
        cmp al, [target]
        pop ax
        jne .no
        cmp word [si], 0
        jne .pk
        call push_
        mov word [si], 1
.pk:    ret
.no:    mov word [si], 0
        ret
.pat:   mov al, [pat]
        xor ah, ah
        mov cl, 3
        shl ax, cl
        add ax, pats
        mov si, ax              ; SI = pattern
        xor bx, bx              ; BX = canvas offset
        xor bp, bp              ; line
.y:     mov di, bp
        and di, 7
        add di, si
        mov dh, [di]
        mov cx, STRIDE
.x2:    mov al, [canvas+bx]
        mov ah, al
        xor ah, [undo+bx]       ; AH = changed pixels
        mov dl, ah
        not ah
        and al, ah
        and dl, dh
        or al, dl
        mov [canvas+bx], al
        inc bx
        loop .x2
        inc bp
        cmp bp, CVH
        jb .y
        jmp showall

; ---------------------------------------------------------------- mouse
shape:  ; line / rectangle / block from (ax0,ay0) to (ax1,ay1)
        mov al, [tool]
        cmp al, T_RECT
        je .rect
        cmp al, T_BLOCK
        je .block
        jmp dline
.rect:  mov ax, [ay1]
        mov [qy], ax
        mov ax, [ax1]
        mov [qx], ax
        mov ax, [ay0]
        mov [qy0], ax
        mov [ay1], ax
        call dline              ; top
        mov ax, [qy]
        mov [ay0], ax
        mov [ay1], ax
        call dline              ; bottom
        mov ax, [qy0]
        mov [ay0], ax
        mov ax, [ax0]
        mov [qx0], ax
        mov [ax1], ax
        mov ax, [qy]
        mov [ay1], ax
        call dline              ; left
        mov ax, [qx]
        mov [ax0], ax
        mov [ax1], ax
        call dline              ; right
        mov ax, [qx0]
        mov [ax0], ax
        ret
.block: mov ax, [ay0]
        mov [qy0], ax
        mov ax, [ay1]
        mov [qy], ax
        cmp ax, [qy0]
        jge .o
        xchg ax, [qy0]
        mov [qy], ax
.o:     mov ax, [ay0]
        mov [n], ax
        mov ax, [qy0]
.l:     mov [ay0], ax
        mov [ay1], ax
        push ax
        call dline
        pop ax
        inc ax
        cmp ax, [qy]
        jle .l
        mov ax, [n]
        mov [ay0], ax
        mov ax, [qy]
        cmp ax, [ay0]
        jne .k
        mov ax, [qy0]
.k:     mov [ay1], ax
        ret

bounds: ; rows covered by ay0..ay1 -> CX = top, DX = bottom
        mov cx, [ay0]
        mov dx, [ay1]
        cmp cx, dx
        jle .o
        xchg cx, dx
.o:     add dx, [pw]
        cmp dx, CVH-1
        jle .c
        mov dx, CVH-1
.c:     ret

touched:
        call bounds
        mov [y0], cx
        mov [y1], dx
        jmp show

click:  mov [mx], bx
        mov [my], cx
        cmp bx, CX0
        jb .left
        cmp bx, CX0+CVW
        jae .right
        mov ax, cx
        sub ax, [cy0]
        cmp ax, CVH
        jae .r
        call clampxy
        mov [ax0], ax
        mov [ax1], ax
        mov [ay0], bx
        mov [ay1], bx
        call snapshot
        mov byte [down], 1
        mov byte [ink], 0
        mov byte [usepat], 0
        mov bl, [size]
        xor bh, bh
        mov al, [widths+bx]
        xor ah, ah
        mov [pw], ax
        mov al, [tool]
        cmp al, T_PENCIL
        je .now
        cmp al, T_BRUSH
        jne .e
        mov byte [usepat], 1
        add word [pw], 7
        jmp .now
.e:     cmp al, T_ERASE
        jne .b
        mov byte [ink], 1
        add word [pw], 9
        jmp .now
.b:     cmp al, T_BLOCK
        jne .f
        mov byte [usepat], 1
        mov word [pw], 1
.f:     cmp al, T_FILL
        jne .s
        mov byte [down], 0
        mov word [pw], 1
        call flood
        call mark
        jmp .r
.s:     cmp al, T_SPRAY
        jne .r
        call spray
        call mark
        jmp .r
.now:   call dline
        call touched
        call mark
.r:     retf
.right: cmp word [mx], 536
        jb .r
        mov si, btns
        call gui_which
        cmp al, 0xFF
        je .pt
        call command
        retf
.pt:    mov ax, [my]
        sub ax, [paty]
        jb .r
        xor dx, dx
        div word [path_h]
        cmp ax, 4
        jae .r
        shl ax, 1
        cmp word [mx], 584
        jb .p1
        inc ax
.p1:    mov bl, [pat]
        mov [pat], al
        mov [i], bl
        push ax
        call patbtn
        pop ax
        mov [i], al
        call patbtn
        retf
.left:  cmp bx, 64
        jae .r
        mov ax, cx
        sub ax, [g_top]
        sub ax, 1
        jb .r
        xor dx, dx
        div word [toolh]
        cmp ax, 4
        jae .sz
        shl ax, 1
        cmp word [mx], 32
        jb .t1
        inc ax
.t1:    mov bl, [tool]
        mov [tool], al
        mov [i], bl
        push ax
        call toolbtn
        pop ax
        mov [i], al
        call toolbtn
        retf
.sz:    mov ax, [toolh]
        shl ax, 1
        shl ax, 1
        add ax, [g_top]
        add ax, 3
        mov cx, [my]
        sub cx, ax
        jb .r
        mov ax, cx
        xor dx, dx
        div word [path_h]
        cmp ax, 3
        jae .r
        mov bl, [size]
        mov [size], al
        mov [i], bl
        push ax
        call sizebtn
        pop ax
        mov [i], al
        call sizebtn
        retf

command:                        ; AL: New Open Save SaveAs Undo Clear
        push ax
        mov bl, 10
        mul bl
        add ax, btns
        mov si, ax
        push si
        mov al, 1
        call gui_button
        pop si
        xor al, al
        call gui_button
        pop ax
        mov word [msg], 0
        cmp al, 0
        je new_doc
        cmp al, 1
        je open_pic
        cmp al, 2
        je do_save
        cmp al, 3
        je save_as
        cmp al, 4
        je do_undo
        call snapshot
        call blank
        call showall
        jmp mark
new_doc:
        cmp byte [modified], 0
        je .go
        mov byte [after], 1
        jmp ask
.go:    call blank
        call snapshot
        call untitled
        call showall
        jmp status
open_pic:
        cmp byte [modified], 0
        je .go
        mov byte [after], 2
        jmp ask
.go:    mov byte [picking], 1
        mov si, s_bmp
        jmp fd_open
do_save:
        cmp byte [named], 0
        je save_as
        call save
        jmp status
save_as:
        mov byte [picking], 2
        mov si, s_bmp
        jmp fd_save
ask:    mov byte [picking], 3
        mov si, s_discard
        jmp fd_confirm

drag:   cmp byte [down], 0
        je .r
        call clampxy
        mov dl, [tool]
        cmp dl, T_PENCIL
        je .free
        cmp dl, T_BRUSH
        je .free
        cmp dl, T_ERASE
        je .free
        cmp dl, T_SPRAY
        jne .rub
        mov [ax1], ax
        mov [ay1], bx
        call spray
        retf
.free:  mov dx, [ax1]
        mov [ax0], dx
        mov dx, [ay1]
        mov [ay0], dx
        mov [ax1], ax
        mov [ay1], bx
        call dline
        call touched
        retf
.rub:   push ax                 ; live preview: redraw over the snapshot
        push bx
        call bounds
        mov [oy0], cx
        mov [oy1], dx
        call restore
        pop bx
        pop ax
        mov [ax1], ax
        mov [ay1], bx
        call shape
        call bounds
        cmp cx, [oy0]
        jle .a
        mov cx, [oy0]
.a:     cmp dx, [oy1]
        jge .b
        mov dx, [oy1]
.b:     mov [y0], cx
        mov [y1], dx
        call show
        call mark
.r:     retf

up:     mov byte [down], 0
        retf
tick:   cmp byte [down], 0      ; the spray can keeps spraying
        je .r
        cmp byte [tool], T_SPRAY
        jne .r
        call spray
.r:     retf

key:    cmp bh, 0x3C            ; F2 open, F3 save, F4 save as
        mov al, 1
        je .go
        cmp bh, 0x3D
        mov al, 2
        je .go
        cmp bh, 0x3E
        mov al, 3
        je .go
        cmp bl, 26              ; Ctrl+Z
        mov al, 4
        je .go
        retf
.go:    call command
        retf

chosen: mov al, [picking]
        mov byte [picking], 0
        cmp al, 3
        jne .file
        call clean              ; Discard
        cmp byte [after], 1
        jne .a2
        call new_doc
        call paint
        retf
.a2:    cmp byte [after], 2
        jne .a3
        call open_pic
        retf
.a3:    mov di, name11
        API SYS_GETDOC
        mov [fdir], bx
        mov [drive], dl
        call load
        jmp .p
.file:  push ax
        mov si, fd_name
        mov di, name11
        mov cx, 11
        rep movsb
        mov al, [fd_drive]
        mov [drive], al
        mov ax, [fd_dir]
        mov [fdir], ax
        pop ax
        cmp al, 2
        je .save
        call load
        jmp .p
.save:  mov di, fname
        mov si, name11
        call fd_pretty
        call save
.p:     call paint
        retf

; Bresenham from (ax0,ay0) to (ax1,ay1)
dline:  mov ax, [ax1]
        sub ax, [ax0]
        mov word [sx], 1
        jge .1
        neg ax
        mov word [sx], -1
.1:     mov [dx_], ax
        mov ax, [ay1]
        sub ax, [ay0]
        mov word [sy_], 1
        jge .2
        neg ax
        mov word [sy_], -1
.2:     neg ax
        mov [dy_], ax
        mov cx, [dx_]
        add cx, ax              ; CX = error
        mov ax, [ax0]
        mov bx, [ay0]
.l:     call dab
        cmp ax, [ax1]
        jne .s
        cmp bx, [ay1]
        je .x
.s:     mov dx, cx
        shl dx, 1
        cmp dx, [dy_]
        jl .y
        add cx, [dy_]
        add ax, [sx]
.y:     cmp dx, [dx_]
        jg .l
        add cx, [dx_]
        add bx, [sy_]
        jmp .l
.x:     ret

clampxy:                        ; screen BX,CX -> canvas AX,BX
        mov ax, bx
        sub ax, CX0
        jge .1
        xor ax, ax
.1:     cmp ax, CVW-1
        jle .2
        mov ax, CVW-1
.2:     mov bx, cx
        sub bx, [cy0]
        jge .3
        xor bx, bx
.3:     cmp bx, CVH-1
        jle .4
        mov bx, CVH-1
.4:     ret

save:   mov si, name11
        mov dl, [drive]
        mov bx, [fdir]
        mov al, 1
        API SYS_OPEN
        jc .err
        mov [hnd], ax
        mov bx, ax
        mov cx, 62
        mov si, bmphdr
        API SYS_WRITE
        jc .fail
        mov word [row], CVH-1    ; BMP rows run bottom to top
.r:     mov ax, STRIDE
        mul word [row]
        add ax, canvas
        mov si, ax
        mov cx, STRIDE
        mov bx, [hnd]
        API SYS_WRITE
        jc .fail
        dec word [row]
        jns .r
        mov bx, [hnd]
        xor al, al
        API SYS_CLOSE
        jc .err
        call clean
        mov byte [named], 1
        mov word [msg], s_saved
        ret
.fail:  push ax
        mov bx, [hnd]
        mov al, 1
        API SYS_CLOSE
        pop ax
.err:   call errmsg
        mov [msg], si
        ret

; read CX bytes into ES:DI. CF if short
get:    mov [want], cx
        mov bx, [hnd]
        API SYS_READ
        jc .x
        cmp ax, [want]
        je .ok
        stc
.x:     ret
.ok:    clc
        ret

; 1-bit uncompressed BMP, up to 448 x 160
load:   mov word [msg], 0
        mov si, name11
        mov di, fname
        call fd_pretty
        mov si, name11
        mov dl, [drive]
        mov bx, [fdir]
        xor al, al
        API SYS_OPEN
        jc .ferr
        mov [hnd], ax
        mov di, hdr
        mov cx, 62
        call get
        jc .bad
        cmp word [hdr], 'BM'
        jne .bad
        cmp word [hdr+14], 40
        jne .bad
        cmp word [hdr+28], 1
        jne .bad
        cmp word [hdr+30], 0
        jne .bad
        cmp word [hdr+20], 0
        jne .bad
        cmp word [hdr+24], 0
        jne .bad
        mov ax, [hdr+18]
        or ax, ax
        jz .bad
        cmp ax, CVW
        ja .bad
        mov [iw], ax
        add ax, 31
        mov cl, 5
        shr ax, cl
        shl ax, 1
        shl ax, 1
        mov [rb], ax
        mov ax, [hdr+22]
        or ax, ax
        jz .bad
        cmp ax, CVH
        ja .bad
        mov [row], ax
        mov cx, [hdr+10]        ; skip to the pixels
        sub cx, 62
        jb .bad
.skip:  jcxz .px
        push cx
        mov di, tmp
        mov cx, 1
        call get
        pop cx
        jc .bad
        loop .skip
.px:    call blank
.row:   dec word [row]
        js .done
        mov di, tmp
        mov cx, [rb]
        call get
        jc .bad
        cmp byte [hdr+54], 0x80 ; colour 0 is light: invert
        jb .keep
        mov bx, [rb]
.inv:   dec bx
        not byte [tmp+bx]
        jnz .i2
.i2:    or bx, bx
        jnz .inv
.keep:  mov bx, [iw]            ; white out the padding bits
.pad:   cmp bx, CVW
        jae .copy
        mov si, bx
        mov cl, 3
        shr si, cl
        mov cl, bl
        and cl, 7
        mov al, 0x80
        shr al, cl
        cmp si, [rb]
        jae .copy
        or [tmp+si], al
        inc bx
        jmp .pad
.copy:  mov ax, STRIDE
        mul word [row]
        add ax, canvas
        mov di, ax
        mov si, tmp
        mov cx, [rb]
        rep movsb
        jmp .row
.done:  call .shut
        mov byte [named], 1
        jmp clean
.bad:   call .shut
        mov word [msg], s_bad
        mov byte [named], 0
        ret
.ferr:  call errmsg
        mov [msg], si
        ret
.shut:  mov bx, [hnd]
        xor al, al
        API SYS_CLOSE
        ret

%include "lib/str.inc"
%include "lib/gui.inc"
%include "lib/filedlg.inc"
%include "lib/errors.inc"
icons   dw ic_pencil, ic_brush, ic_line, ic_eraser, ic_rect, ic_block, ic_bucket, ic_spray
widths  db 1, 3, 5
pats    db 0,0,0,0,0,0,0,0
        db 0xAA,0x55,0xAA,0x55,0xAA,0x55,0xAA,0x55
        db 0x77,0xDD,0x77,0xDD,0x77,0xDD,0x77,0xDD
        db 0x88,0x22,0x88,0x22,0x88,0x22,0x88,0x22
        db 0x00,0xFF,0xFF,0xFF,0x00,0xFF,0xFF,0xFF
        db 0x77,0xBB,0xDD,0xEE,0x77,0xBB,0xDD,0xEE
        db 0x00,0x7F,0x7F,0x7F,0x00,0xF7,0xF7,0xF7
        db 0xFF,0xFF,0xFF,0xFF,0xFF,0xFF,0xFF,0xFF
btns    dw 536, 0, 96, 0, s_new
        dw 536, 0, 96, 0, s_opn
        dw 536, 0, 96, 0, s_sav
        dw 536, 0, 96, 0, s_sas
        dw 536, 0, 96, 0, s_und
        dw 536, 0, 96, 0, s_clr
        dw 0xFFFF
s_new   db 'New', 0
s_opn   db 'Open', 0
s_sav   db 'Save', 0
s_sas   db 'Save As', 0
s_und   db 'Undo', 0
s_clr   db 'Clear', 0
s_title db 'BRUSH', 0
s_untitled db 'Untitled', 0
s_bmp   db 'BMP'
s_mod   db ' (modified)', 0
s_saved db '  Saved', 0
s_bad   db '  Not a 1-bit BMP up to 448x160', 0
s_discard db 'Discard the unsaved picture?', 0
bmphdr  db 'BM'
        dd 62+STRIDE*CVH, 0, 62, 40, CVW, CVH
        dw 1, 1
        dd 0, STRIDE*CVH, 0, 0, 2, 2
        dd 0x00000000, 0x00FFFFFF
pw      dw 1
tool    db 0
pat     db 0
size    db 0
msg     dw 0
picking db 0
modified db 0
down    db 0
image_end:
        absolute image_end
%include "lib/gui_bss.inc"
cy0     resw 1
sy      resw 1
toolh   resw 1
paty    resw 1
path_h  resw 1
by_     resw 1
bx_     resw 1
y0      resw 1
y1      resw 1
oy0     resw 1
oy1     resw 1
ax0     resw 1
ay0     resw 1
ax1     resw 1
ay1     resw 1
qx      resw 1
qy      resw 1
qx0     resw 1
qy0     resw 1
dx_     resw 1
dy_     resw 1
sx      resw 1
sy_     resw 1
row     resw 1
rb      resw 1
iw      resw 1
hnd     resw 1
want    resw 1
fdir    resw 1
mx      resw 1
my      resw 1
n       resw 1
seed    resw 1
sp_     resw 1
above   resw 1
below   resw 1
drive   resb 1
named   resb 1
after   resb 1
i       resb 1
c       resb 1
inv     resb 1
ink     resb 1
usepat  resb 1
target  resb 1
name11  resb 11
fname   resb 16
line    resb 100
hdr     resb 62
tmp     resb 64
%include "lib/filedlg_bss.inc"
stack   resb FSTACK*4
canvas  resb STRIDE*CVH
undo    resb STRIDE*CVH
mem_end:
