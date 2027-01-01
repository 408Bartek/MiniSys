; SWRITE - MiniSys text editor
%include "lib/minisys.inc"
        HEADER s_title, 1       ; uses Esc itself
BUFMAX  equ 24000
COLS    equ 76

entry:  push cs
        pop es
        cmp byte [picking], 0
        je .n
        cmp al, EV_TICK
        je .done
        cmp al, EV_OPEN
        je .o
        call fd_event
        cmp al, 1
        je chosen
        cmp al, 2
        jne .done
        mov byte [picking], 0
        call paint
.done:  retf
.n:     cmp al, EV_INIT
        je init
        cmp al, EV_PAINT
        je .p
        cmp al, EV_KEY
        je key
        cmp al, EV_CLICK
        je click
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
        mov cx, [g_fh]
        add cx, 6
        mov si, btns
.h:     cmp word [si], 0xFFFF
        je .hd
        mov [si+6], cx
        add si, 10
        jmp .h
.hd:    mov si, btns
        call gui_place
        mov [fh], cx
        mov ax, [g_fh]
        mov [fh], ax
        mov ax, [g_top]
        add ax, cx
        add ax, 5
        mov [top], ax
        mov bx, [g_scrh]
        sub bx, [g_fh]
        dec bx
        mov [sy], bx
        sub bx, 4
        sub bx, ax
        xchg ax, bx
        xor dx, dx
        mov bx, [fh]
        inc bx
        div bx
        mov [rows], ax
        mul bx
        mov [sb+4], ax
        mov ax, [top]
        mov [sb+2], ax
        call untitled
        retf

untitled:
        mov byte [named], 0
        mov si, s_untitled
        mov di, fname
        mov cx, 9
        rep movsb
        ret

; load name11 in folder fdir on drive
load:   mov word [len], 0
        mov word [pos], 0
        mov word [topo], 0
        mov word [msg], 0
        mov byte [warned], 0
        call setclean
        mov byte [named], 1
        call setname
        mov si, name11
        mov dl, [drive]
        mov bx, [fdir]
        xor al, al
        API SYS_OPEN
        jc .err
        mov [hnd], ax
        cmp cx, BUFMAX
        jbe .f
        mov cx, BUFMAX
        mov word [msg], s_trunc
        mov byte [named], 0     ; never overwrite with a cut-off copy
.f:     mov bx, [hnd]
        mov di, buf
        API SYS_READ
        push ax
        pushf
        mov bx, [hnd]
        xor al, al
        API SYS_CLOSE
        popf
        pop cx
        jc .bad
        jcxz .x
        mov si, buf             ; drop CRs and the DOS end-of-file mark
        mov di, buf
.c:     lodsb
        cmp al, 26
        je .d
        cmp al, 13
        je .s
        stosb
.s:     loop .c
.d:     sub di, buf
        mov [len], di
.x:     ret
.bad:   mov al, 1
.err:   call errmsg
        mov [msg], si
        mov byte [named], 0
        ret

setname: mov si, name11
        mov di, fname
        jmp fd_pretty
setclean:
        mov byte [modified], 0
        xor al, al
        API SYS_DIRTY
        ret

; write the text back as DOS lines (CR LF)
save:   mov si, name11
        mov dl, [drive]
        mov bx, [fdir]
        mov al, 1
        API SYS_OPEN
        jc .err
        mov [hnd], ax
        mov word [from], 0
.line:  mov si, [from]
.scan:  cmp si, [len]
        jae .tail
        cmp byte [buf+si], 10
        je .nl
        inc si
        jmp .scan
.nl:    mov [from2], si
        call .part
        jc .fail
        mov bx, [hnd]
        mov cx, 2
        mov si, s_crlf
        API SYS_WRITE
        jc .fail
        mov ax, [from2]
        inc ax
        mov [from], ax
        jmp .line
.tail:  mov [from2], si
        call .part
        jc .fail
        mov bx, [hnd]
        xor al, al
        API SYS_CLOSE
        jc .err
        call setclean
        mov byte [named], 1
        mov word [msg], s_saved
        ret
.part:  mov cx, [from2]         ; bytes [from]..[from2]
        sub cx, [from]
        jz .none
        mov bx, [hnd]
        mov si, buf
        add si, [from]
        API SYS_WRITE
        ret
.none:  clc
        ret
.fail:  push ax
        mov bx, [hnd]
        mov al, 1               ; abandon: the old file stays as it was
        API SYS_CLOSE
        pop ax
.err:   call errmsg
        mov [msg], si
        ret

do_save:
        cmp byte [named], 0
        je save_as
        call save
        jmp status
save_as:
        mov byte [picking], 2
        mov si, s_txt
        jmp fd_save

chosen: mov al, [picking]
        mov byte [picking], 0
        cmp al, 3
        jne .file
        call setclean           ; Discard was chosen
        cmp byte [after], 1
        jne .a2
        call new_doc
        retf
.a2:    cmp byte [after], 2
        jne .a3
        call open_picker
        retf
.a3:    mov di, name11
        API SYS_GETDOC
        mov [fdir], bx
        mov [drive], dl
        call load
        jmp .paint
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
        jmp .paint
.save:  call setname
        call save
.paint: call paint
        retf

; SI = start of a display line -> BX = start of the next. CF = no next line
next_line:
        mov bx, si
        mov cx, COLS
.n:     cmp bx, [len]
        jae .end
        cmp byte [buf+bx], 10
        je .nl
        inc bx
        loop .n
        cmp bx, [len]
        jae .full
        cmp byte [buf+bx], 10
        je .nl
        clc
        ret
.full:  clc
        ret
.nl:    inc bx
        clc
        ret
.end:   stc
        ret

; start of the line holding offset DX -> SI
line_of:
        xor si, si
        cmp dx, [topo]
        jb .n
        mov si, [topo]
.n:     call next_line
        jc .x
        cmp bx, dx
        ja .x
        mov si, bx
        jmp .n
.x:     ret

; keep the caret visible; CF set if the view moved
follow: mov dx, [pos]
        call line_of
        mov ax, si              ; caret line
        cmp ax, [topo]
        jae .below
        mov [topo], ax
        stc
        ret
.below: mov si, [topo]
        mov dx, [rows]
.w:     cmp si, ax
        je .ok
        dec dx
        jz .scroll
        call next_line
        jc .ok
        mov si, bx
        jmp .w
.ok:    clc
        ret
.scroll: mov si, [topo]
        call next_line
        mov [topo], bx
        call follow
        stc
        ret

; draw rows [first]..[rows]-1
draw:   mov word [row], 0
        mov si, [topo]
        mov byte [done], 0
.r:     mov ax, [row]
        cmp ax, [rows]
        jae .x
        cmp ax, [first]
        jb .skip
        call drow
.skip:  cmp byte [done], 0
        jne .n
        call next_line
        jc .last
        mov si, bx
        jmp .n
.last:  mov byte [done], 1
.n:     inc word [row]
        jmp .r
.x:     ret

rowy:   mov ax, [fh]            ; AX = screen line of [row]
        inc ax
        mul word [row]
        add ax, [top]
        ret

drow:   push si
        call rowy
        mov [py], ax
        mov di, [fh]
        inc di
        mov cx, ax
        xor bx, bx
        push si
        mov si, 624
        mov al, WHITE
        API 1
        pop si
        cmp byte [done], 0
        jne .x
        mov di, line
        mov cx, COLS
.c:     cmp si, [len]
        jae .e
        mov al, [buf+si]
        cmp al, 10
        je .e
        cmp al, 32
        jae .p
        mov al, ' '
.p:     stosb
        inc si
        loop .c
.e:     mov byte [di], 0
        TEXT line, 8, [py], BLACK
.x:     pop si
        ret

; find caret row and column: [crow], [ccol]
locate: mov si, [topo]
        mov word [crow], 0
.n:     call next_line
        jc .here
        cmp bx, [pos]
        ja .here
        mov si, bx
        inc word [crow]
        jmp .n
.here:  mov ax, [pos]
        sub ax, si
        mov [ccol], ax
        ret

caret:  cmp byte [picking], 0   ; AL = colour
        jne .x
        push ax
        call locate
        mov ax, [crow]
        mov [row], ax
        cmp ax, [rows]
        jae .p
        call rowy
        add ax, [fh]
        dec ax
        mov cx, ax
        mov bx, [ccol]
        shl bx, 1
        shl bx, 1
        shl bx, 1
        add bx, 8
        pop ax
        mov si, 8
        mov di, 2
        API 1
.x:     ret
.p:     pop ax
        ret

tick:   cmp byte [picking], 0
        jne .x
        xor byte [blink], 1
        jz .off
        mov al, BLACK
        call caret
        retf
.off:   call locate             ; redraw the row to remove the caret
        mov ax, [crow]
        mov [first], ax
        call one_row
.x:     retf

one_row:                        ; redraw row [first] only
        mov ax, [rows]
        push ax
        mov ax, [first]
        inc ax
        cmp ax, [rows]
        ja .x
        mov [rows], ax
        call draw
.x:     pop ax
        mov [rows], ax
        ret

paint:  cmp byte [picking], 0
        je .t
        mov al, EV_PAINT
        jmp fd_event
.t:     call follow
        mov cx, [g_top]
        mov di, [g_scrh]
        sub di, cx
        xor bx, bx
        mov si, 640
        call gui_clear
        mov si, btns
        call gui_buttons
        mov cx, [top]
        sub cx, 2
        RECT 0, cx, 640, 1, BLACK
        mov word [first], 0
        call draw
        mov al, BLACK
        call caret
        call scrollbar
status: mov cx, [sy]
        dec cx
        RECT 0, cx, 640, 1, BLACK
        mov di, [fh]
        RECT 0, [sy], 640, di, WHITE
        mov di, line
        mov si, fname
        call puts
        cmp byte [modified], 0
        je .n
        mov si, s_mod
        call puts
.n:     mov ax, '  '
        mov [di], ax
        add di, 2
        mov ax, [len]
        xor dx, dx
        call putnum
        mov si, s_chars
        call puts
        cmp word [msg], 0
        je .m
        mov si, [msg]
        call puts
.m:     TEXT line, 8, [sy], BLACK
        ret

; line number of offset [topo] and the number of lines
scrollbar:
        xor si, si
        mov word [nlines], 0
        mov word [tline], 0
.n:     cmp si, [topo]
        jae .a
        inc word [tline]
.a:     call next_line
        jc .e
        mov si, bx
        inc word [nlines]
        jmp .n
.e:     mov ax, [tline]
        mov dx, [nlines]
        mov si, sb
        jmp gui_scroll

; AL = 1 up, 2 down, 3 page up, 4 page down: move the view, caret follows
scrollby:
        mov cx, 1
        cmp al, 3
        jb .go
        mov cx, [rows]
.go:    test al, 1
        jz .dn
.up:    mov dx, [topo]
        or dx, dx
        jz .done
        dec dx
        push cx
        call line_of
        pop cx
        mov [topo], si
        loop .up
        jmp .done
.dn:    mov si, [topo]
        push cx
        call next_line
        pop cx
        jc .done
        mov [topo], bx
        loop .dn
.done:  mov ax, [topo]
        mov [pos], ax
        jmp paint

ask:    mov byte [picking], 3   ; unsaved text: Discard or Cancel?
        mov si, s_discard
        jmp fd_confirm
new_doc: cmp byte [modified], 0
        je .go
        mov byte [after], 1
        jmp ask
.go:    mov word [len], 0
        mov word [pos], 0
        mov word [topo], 0
        mov word [msg], 0
        call setclean
        call untitled
        jmp paint

open_picker:
        cmp byte [modified], 0
        je .go
        mov byte [after], 2
        jmp ask
.go:    mov byte [picking], 1
        mov si, s_txt
        jmp fd_open

click:  mov [mx], bx
        mov [my], cx
        mov si, btns
        call gui_which
        cmp al, 0xFF
        je .text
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
        cmp al, 0
        jne .b1
        call new_doc
        retf
.b1:    cmp al, 1
        jne .b2
        call open_picker
        retf
.b2:    cmp al, 2
        jne .b3
        call do_save
        retf
.b3:    call save_as
        retf
.text:  mov ax, [my]
        sub ax, [top]
        jb .x
        cmp ax, [sb+4]
        jae .x
        cmp word [mx], 624
        jb .place
        mov si, sb
        mov cx, [my]
        call gui_scrollhit
        call scrollby
        retf
.place: xor dx, dx
        mov bx, [fh]
        inc bx
        div bx
        mov di, ax
        mov ax, [mx]
        sub ax, 8
        jns .c
        xor ax, ax
.c:     shr ax, 1
        shr ax, 1
        shr ax, 1
        mov [want], ax
        mov si, [topo]
.r:     or di, di
        jz .col
        call next_line
        jc .col
        mov si, bx
        dec di
        jmp .r
.col:   call tocol
        call paint
.x:     retf

; SI = line start, [want] = column -> [pos]
tocol:  mov di, [want]
        mov [pos], si
.n:     or di, di
        jz .x
        mov bx, [pos]
        cmp bx, [len]
        jae .x
        cmp byte [buf+bx], 10
        je .x
        inc word [pos]
        dec di
        jmp .n
.x:     ret

vmove:  ; AX = lines to move, signed
        mov [delta], ax
        mov dx, [pos]
        call line_of
        mov ax, [pos]
        sub ax, si
        mov [want], ax
        cmp word [delta], 0
        jl .up
.dn:    call next_line
        jc .go
        mov si, bx
        dec word [delta]
        jnz .dn
        jmp .go
.up:    or si, si
        jz .go
        mov dx, si
        dec dx
        call line_of
        inc word [delta]
        jnz .up
.go:    jmp tocol

key:    mov [k], bx             ; BL ascii, BH scan code
        cmp bh, 0x3C            ; F2 open, F3 save, F4 save as
        jne .f3
        call open_picker
        retf
.f3:    cmp bh, 0x3D
        jne .f4
        call do_save
        retf
.f4:    cmp bh, 0x3E
        jne .e0
        call save_as
        retf
.e0:
        mov al, bl
        cmp al, 8
        je .bs
        cmp al, 13
        je .cr
        cmp al, 9
        je .tab
        cmp al, 32
        jb .nav
        cmp al, 126
        jbe .ins
.nav:   cmp bh, 0x4B
        jne .n1
        cmp word [pos], 0
        je .mv
        dec word [pos]
        jmp .mv
.n1:    cmp bh, 0x4D
        jne .n2
        mov ax, [pos]
        cmp ax, [len]
        jae .mv
        inc word [pos]
        jmp .mv
.n2:    mov ax, -1
        cmp bh, 0x48
        je .v
        mov ax, 1
        cmp bh, 0x50
        je .v
        mov ax, [rows]
        cmp bh, 0x51
        je .v
        neg ax
        cmp bh, 0x49
        je .v
        mov word [want], 0
        cmp bh, 0x47            ; Home
        je .home
        mov word [want], COLS-1
        cmp bh, 0x4F            ; End
        je .home
        cmp bh, 0x53            ; Del
        jne .x
        mov ax, [pos]
        cmp ax, [len]
        jae .x
        call delete
        jmp .mv
.home:  mov dx, [pos]
        call line_of
        call tocol
        jmp .mv
.v:     call vmove
.mv:    call paint
        retf
.bs:    cmp word [pos], 0
        je .x
        dec word [pos]
        call delete
        jmp .mv
.cr:    mov al, 10
        call insert
        jmp .mv
.tab:   mov al, ' '
        call insert
        call insert
        call insert
        call insert
        jmp .mv
.ins:   ; fast path: if the next line just shifts by one, redraw one row
        push ax
        mov dx, [pos]
        call line_of
        call next_line
        mov [nxt], bx
        pop ax
        call insert
        jc .x
        call follow
        jc .mv
        mov dx, [pos]
        dec dx
        call line_of
        call next_line
        dec bx
        cmp bx, [nxt]
        jne .mv
        call locate
        mov ax, [crow]
        mov [first], ax
        call one_row
        mov al, BLACK
        call caret
        call status
.x:     retf
changed: mov byte [modified], 1
        mov byte [warned], 0
        mov word [msg], 0
        mov al, 1
        API SYS_DIRTY
        ret

; AL at [pos]. CF = buffer full
insert: cmp word [len], BUFMAX
        jae .full
        push ax
        std
        mov cx, [len]
        sub cx, [pos]
        mov si, buf-1
        add si, [len]
        mov di, si
        inc di
        rep movsb
        cld
        pop ax
        mov bx, [pos]
        mov [buf+bx], al
        inc word [pos]
        inc word [len]
        push ax
        call changed
        pop ax
        clc
        ret
.full:  mov word [msg], s_full
        stc
        ret

delete: mov di, buf             ; remove the character at [pos]
        add di, [pos]
        mov si, di
        inc si
        mov cx, [len]
        sub cx, [pos]
        dec cx
        rep movsb
        dec word [len]
        jmp changed

%include "lib/str.inc"
%include "lib/gui.inc"
%include "lib/filedlg.inc"
%include "lib/errors.inc"
s_title db 'SWRITE', 0
s_untitled db 'Untitled', 0, 0,0,0,0,0
s_ext   db '.TXT', 0
s_mod   db ' (modified)', 0
s_chars db ' chars', 0
s_txt   db 'TXT'
btns    dw 8, 2, 64, 0, s_bnew
        dw 88, 2, 64, 0, s_bopen
        dw 168, 2, 64, 0, s_bsave
        dw 248, 2, 88, 0, s_bas
        dw 0xFFFF
sb      dw 624, 0, 0
s_bnew  db 'New', 0
s_bopen db 'Open', 0
s_bsave db 'Save', 0
s_bas   db 'Save As', 0
s_saved db '  Saved', 0
s_crlf  db 13, 10
s_discard db 'Discard the unsaved text?', 0
s_trunc db '  (truncated)', 0
s_err   db '  Read error', 0
s_full  db '  Buffer full', 0
image_end:
        absolute image_end
%include "lib/gui_bss.inc"
after   resb 1
mx      resw 1
my      resw 1
nlines  resw 1
tline   resw 1
fh      resw 1
top     resw 1
sy      resw 1
rows    resw 1
len     resw 1
pos     resw 1
topo    resw 1
row     resw 1
first   resw 1
crow    resw 1
ccol    resw 1
py      resw 1
msg     resw 1
want    resw 1
delta   resw 1
nxt     resw 1
k       resw 1
done    resb 1
blink   resb 1
modified resb 1
warned  resb 1
picking resb 1
named   resb 1
drive   resb 1
fdir    resw 1
hnd     resw 1
from    resw 1
from2   resw 1
name11  resb 11
fname   resb 16
line    resb 100
%include "lib/filedlg_bss.inc"
buf     resb BUFMAX+2
mem_end:
