; FMAN - MiniSys file manager
%include "lib/minisys.inc"
        HEADER s_title
MAXF    equ 256
ESZ     equ 18                  ; name 11, attr 1, size 4, cluster 2
COLS    equ 4
CELL    equ 19                  ; column width in bytes (152 px)

entry:  push cs
        pop es
        cmp al, EV_INIT
        je init
        cmp al, EV_PAINT
        je .p
        cmp al, EV_CLICK
        je click
        cmp al, EV_KEY
        je keyev
        cmp al, EV_OPEN
        je .o
        retf
.p:     call paint
        retf
.o:     mov di, ent             ; a drive icon was opened on the desktop
        API SYS_GETDOC
        mov al, dl
        call pick
        retf

init:   call gui_init
        mov cx, [g_fh]
        add cx, 6
        mov [bh_], cx
        mov si, btns
.h:     cmp word [si], 0xFFFF
        je .hd
        mov [si+6], cx
        add si, 10
        jmp .h
.hd:    mov si, btns
        call gui_place
        mov ax, [g_top]
        add ax, cx
        add ax, 6
        mov [pathy], ax
        add ax, [g_fh]
        add ax, 6
        mov [ly], ax
        mov bx, [g_scrh]
        sub bx, [g_fh]
        dec bx
        mov [sy], bx
        sub bx, 2
        sub bx, ax
        mov ax, [g_ih]
        add ax, 2
        mov [rh], ax
        xchg ax, bx
        xor dx, dx
        div bx
        mov [rows], ax
        mul bx
        mov [sb+4], ax
        mov ax, [ly]
        mov [sb+2], ax
        API SYS_DRIVES
        mov [ndrv], al
        mov byte [drive], 0
        call root
        retf

root:   mov word [clus], 0
        mov word [pathlen], 1
        mov byte [path], '\'
        mov byte [path+1], 0
        mov byte [volname], 0
load:   mov word [count], 0
        mov word [first], 0
        mov word [sel], 0xFFFF
        mov byte [err], 0
        cmp byte [ndrv], 0
        je .nodrv
        mov dl, [drive]
        API SYS_MOUNT
        jc .fail
        mov si, [clus]
        API SYS_DIROPEN
.next:  mov di, ent
        API SYS_DIRNEXT
        jc .end
        test byte [ent+11], 8
        jz .file
        cmp word [clus], 0
        jne .next
        mov si, ent
        mov di, volname
        mov cx, 11
        rep movsb
        mov byte [di], 0
        jmp .next
.file:  test byte [ent+11], 6
        jnz .next
        cmp word [ent], 0x202E
        je .next
        cmp word [count], MAXF
        jae .next
        call insert
        jmp .next
.end:   or al, al
        jz .r
.fail:  mov [err], al
.r:     ret
.nodrv: mov byte [err], 1
        ret

insert: mov si, ent             ; sorted: folders first, then by name
        mov di, rec
        mov cx, 11
        rep movsb
        mov al, [ent+11]
        stosb
        mov si, ent+28
        movsw
        movsw
        mov ax, [ent+26]
        stosw
        mov bx, [count]
.f:     or bx, bx
        jz .put
        mov ax, bx
        dec ax
        call recptr
        mov al, [si+11]
        and al, 0x10
        mov ah, [rec+11]
        and ah, 0x10
        cmp al, ah
        ja .put
        jb .shift
        push si
        mov di, rec
        mov cx, 11
        repe cmpsb
        pop si
        jbe .put
.shift: mov di, si
        add di, ESZ
        mov cx, ESZ
        rep movsb
        dec bx
        jmp .f
.put:   mov ax, bx
        call recptr
        mov di, si
        mov si, rec
        mov cx, ESZ
        rep movsb
        inc word [count]
        ret

recptr: mov si, ESZ
        mul si
        add ax, list
        mov si, ax
        ret

fmtname:                        ; SI = record -> namebuf
        mov di, namebuf
        mov cx, 8
        push si
.n:     lodsb
        cmp al, ' '
        je .ns
        stosb
.ns:    loop .n
        cmp byte [si], ' '
        je .z
        mov al, '.'
        stosb
        mov cx, 3
.e:     lodsb
        cmp al, ' '
        je .es
        stosb
.es:    loop .e
.z:     mov byte [di], 0
        pop si
        ret

paint:  mov cx, [g_top]
        mov di, [g_scrh]
        sub di, cx
        xor bx, bx
        mov si, 640
        call gui_clear
        mov si, btns
        call gui_buttons
        mov byte [i], 0
.drv:   mov al, [i]
        cmp al, [ndrv]
        jae .path
        call drvbtn
        inc byte [i]
        jmp .drv
.path:  mov di, line
        mov al, [drive]
        add al, 'A'
        mov ah, ':'
        stosw
        mov ax, '  '
        stosw
        mov si, volname
        call puts
        mov ax, '  '
        stosw
        mov si, path
        call puts
        TEXT line, 8, [pathy], BLACK
        mov cx, [ly]
        sub cx, 2
        RECT 0, cx, 640, 1, BLACK
        mov cx, [sy]
        dec cx
        RECT 0, cx, 640, 1, BLACK
        call listing
        jmp status

drvbtn: xor ah, ah              ; drive [i] as a button with a disk
        mov bx, 48
        mul bx
        add ax, 448
        mov [drvb], ax
        mov [px], ax
        mov ax, [btns+2]
        mov [drvb+2], ax
        mov ax, [bh_]
        mov [drvb+6], ax
        mov al, [i]
        add al, 'A'
        mov [letter], al
        mov word [drvb+8], s_empty
        mov byte [inv], 0
        mov al, [i]
        cmp al, [drive]
        jne .n
        mov byte [inv], 1       ; the current drive is a black button
.n:     mov si, drvb
        mov al, [inv]
        call gui_button
        mov bx, [px]
        shr bx, 1
        shr bx, 1
        shr bx, 1
        mov cx, [btns+2]
        add cx, 3
        mov si, ic_disk
        mov dl, [inv]
        call gui_icon
        mov bx, [px]
        add bx, 24
        mov cx, [btns+2]
        add cx, 3
        mov byte [fg], BLACK
        cmp byte [inv], 0
        je .t
        mov byte [fg], WHITE
.t:     TEXT letter, bx, cx, [fg]
        ret

listing:
        RECT 0, [ly], 624, [sb+4], WHITE
        cmp byte [err], 0
        je .ok
        mov si, s_nr
        cmp byte [err], 1
        je .em
        mov si, s_nd
.em:    TEXT si, 16, [ly], BLACK
        jmp scrollbar
.ok:    mov ax, [first]
        mov bx, COLS
        mul bx
        mov [cur], ax
        add bx, 0
        mov ax, [rows]
        mul bx
        add ax, [cur]
        mov [last], ax
.l:     mov ax, [cur]
        cmp ax, [count]
        jae scrollbar
        cmp ax, [last]
        jae scrollbar
        call item
        inc word [cur]
        jmp .l

maxfirst:                       ; AX = highest useful value of [first]
        mov ax, [count]
        add ax, COLS-1
        xor dx, dx
        mov bx, COLS
        div bx
        sub ax, [rows]
        jns .x
        xor ax, ax
.x:     ret

scrollbar:
        call maxfirst
        mov dx, ax
        mov ax, [first]
        mov si, sb
        jmp gui_scroll

; draw entry [cur]
item:   mov ax, [cur]
        xor dx, dx
        mov bx, COLS
        div bx                  ; AX = row, DX = column
        sub ax, [first]
        jb .r
        cmp ax, [rows]
        jae .r
        push dx
        mul word [rh]
        add ax, [ly]
        mov [py], ax
        pop ax
        mov bx, CELL
        mul bx
        mov [pc], ax
        mov ax, [cur]
        call recptr
        call fmtname
        mov byte [fg], BLACK
        mov byte [inv], 0
        mov al, BLACK
        mov ax, [cur]
        cmp ax, [sel]
        jne .ic
        mov byte [fg], WHITE
        mov byte [inv], 1
.ic:    mov bx, ic_folder
        test byte [si+11], 0x10
        jnz .d
        mov bx, ic_app
        cmp word [si+8], 'AP'
        je .d
        mov bx, ic_doc
.d:     mov si, bx
        mov bx, [pc]
        inc bx
        mov cx, [py]
        inc cx
        mov dl, [inv]
        call gui_icon
        mov ax, [pc]
        add ax, 3
        mov cl, 3
        shl ax, cl
        mov [px], ax
        mov cx, [rh]
        sub cx, [g_fh]
        shr cx, 1
        add cx, [py]
        mov [ty], cx
        mov al, WHITE
        cmp byte [inv], 0
        je .bg
        mov al, BLACK
.bg:    mov bx, [px]
        mov si, 104
        mov di, [g_fh]
        API SYS_RECT
        TEXT namebuf, [px], [ty], [fg]
.r:     ret

status: mov di, [g_fh]
        RECT 0, [sy], 640, di, WHITE
        mov ax, [sel]
        cmp ax, 0xFFFF
        jne .one
        mov di, line
        mov ax, [count]
        xor dx, dx
        call putnum
        mov si, s_items
        call puts
        jmp .draw
.one:   call recptr
        call fmtname
        mov di, line
        push si
        mov si, namebuf
        call puts
        mov ax, '  '
        stosw
        pop si
        test byte [si+11], 0x10
        jz .size
        mov si, s_dir
        call puts
        jmp .draw
.size:  mov ax, [si+12]
        mov dx, [si+14]
        call putnum
        mov si, s_bytes
        call puts
.draw:  TEXT line, 8, [sy], BLACK
        ret

select: mov bx, [sel]           ; AX = new selection
        mov [sel], ax
        push ax
        cmp bx, 0xFFFF
        je .new
        mov [cur], bx
        call item
.new:   pop ax
        push ax
        xor dx, dx
        mov bx, COLS
        div bx                  ; AX = its row
        cmp ax, [first]
        jb .up
        mov bx, [first]
        add bx, [rows]
        cmp ax, bx
        jb .vis
        sub ax, [rows]
        inc ax
.up:    mov [first], ax
        pop ax
        call listing
        jmp status
.vis:   pop word [cur]
        call item
        jmp status

open:   mov ax, [sel]
        cmp ax, 0xFFFF
        je .r
        call recptr
        test byte [si+11], 0x10
        jnz .folder
        cmp word [si+8], 'TX'
        jne .bmp
        cmp byte [si+10], 'T'
        je .doc
        ret
.bmp:   cmp word [si+8], 'BM'
        jne .r
        cmp byte [si+10], 'P'
        jne .r
.doc:   mov bx, [clus]
        mov dl, [drive]
        API SYS_OPENDOC
        ret
.folder: mov ax, [si+16]
        cmp word [si], '..'
        je .up
        cmp word [pathlen], 60
        jae .r
        mov [clus], ax
        call fmtname
        mov di, path
        add di, [pathlen]
        cmp word [pathlen], 1
        je .a
        mov al, '\'
        stosb
.a:     mov si, namebuf
        call puts
        sub di, path
        mov [pathlen], di
        jmp .go
.up:    mov [clus], ax
        mov bx, [pathlen]
.b:     dec bx
        cmp byte [path+bx], '\'
        jne .b
        or bx, bx
        jnz .c
        inc bx
.c:     mov byte [path+bx], 0
        mov [pathlen], bx
.go:    call load
        call paint
.r:     ret

goup:   cmp word [clus], 0
        je .r
        cmp word [list], '..'
        jne .r
        mov word [sel], 0
        call open
.r:     ret

pick:   mov [drive], al
        call root
        jmp paint

reload: call load
        jmp paint

click:  mov [mx], bx
        mov [my], cx
        mov si, btns
        call gui_which
        cmp al, 0xFF
        je .drv
        push ax
        mov si, btns            ; flash the pressed button
        mov bl, 10
        mul bl
        add si, ax
        push si
        mov al, 1
        call gui_button
        pop si
        xor al, al
        call gui_button
        pop ax
        cmp al, 0
        jne .b1
        call goup
        retf
.b1:    cmp al, 1
        jne .b2
        call open
        retf
.b2:    call reload
        retf
.drv:   mov cx, [my]
        sub cx, [btns+2]
        cmp cx, [bh_]
        jae .list
        mov ax, [mx]
        sub ax, 448
        jb .r
        xor dx, dx
        mov bx, 48
        div bx
        cmp al, [ndrv]
        jae .r
        call pick
.r:     retf
.list:  mov ax, [my]
        sub ax, [ly]
        jb .r
        cmp ax, [sb+4]
        jae .r
        cmp word [mx], 624
        jae .bar
        xor dx, dx
        div word [rh]
        add ax, [first]
        mov bx, COLS
        mul bx
        mov cx, ax
        mov ax, [mx]
        mov bx, CELL*8
        xor dx, dx
        div bx
        cmp ax, COLS
        jae .r
        add cx, ax
        cmp cx, [count]
        jae .r
        push cx
        API SYS_TICKS
        mov bx, ax
        sub ax, [lastt]
        mov [lastt], bx
        pop cx
        cmp cx, [sel]
        jne .sel
        cmp ax, 9
        ja .r
        call open
        retf
.sel:   mov ax, cx
        call select
        retf
.bar:   mov si, sb
        mov cx, [my]
        call gui_scrollhit
        mov bx, -1
        cmp al, 1
        je .sc
        mov bx, 1
        cmp al, 2
        je .sc
        mov bx, [rows]
        cmp al, 4
        je .sc
        neg bx
.sc:    call scroll
        retf

scroll: push bx                 ; BX = rows to move
        call maxfirst
        pop bx
        add bx, [first]
        jns .1
        xor bx, bx
.1:     cmp bx, ax
        jle .2
        mov bx, ax
.2:     cmp bx, [first]
        je .r
        mov [first], bx
        call listing
.r:     ret

keyev:  mov ax, bx
        cmp al, 13
        jne .n1
        call open
        retf
.n1:    cmp al, 8
        jne .n2
        call goup
        retf
.n2:    cmp ah, 0x3F            ; F5
        jne .n3
        call reload
        retf
.n3:    mov cl, al
        or cl, 0x20
        sub cl, 'a'
        cmp cl, [ndrv]
        jae .n4
        mov al, cl
        call pick
        retf
.n4:    mov bx, [rows]
        cmp ah, 0x51
        je .pg
        neg bx
        cmp ah, 0x49
        jne .n5
.pg:    call scroll
        retf
.n5:    mov bx, 1
        cmp ah, 0x4D
        je .mv
        neg bx
        cmp ah, 0x4B
        je .mv
        mov bx, COLS
        cmp ah, 0x50
        je .mv
        neg bx
        cmp ah, 0x48
        jne .r
.mv:    mov ax, [sel]
        cmp ax, 0xFFFF
        jne .add
        xor ax, ax
        xor bx, bx
.add:   add ax, bx
        cmp ax, [count]
        jae .r
        call select
.r:     retf

%include "lib/str.inc"
%include "lib/gui.inc"
btns    dw 8, 2, 56, 0, s_up
        dw 80, 2, 64, 0, s_open
        dw 160, 2, 88, 0, s_ref
        dw 0xFFFF
drvb    dw 0, 0, 40, 0, 0
sb      dw 624, 0, 0
s_empty db 0
s_up    db 'Up', 0
s_open  db 'Open', 0
s_ref   db 'Refresh', 0
s_title db 'FMAN', 0
s_items db ' item(s)', 0
s_bytes db ' bytes', 0
s_dir   db 'folder', 0
s_nr    db 'Drive not ready. Insert a disk and click the drive.', 0
s_nd    db 'Not a DOS 2.0+ (FAT) disk.', 0
pathlen dw 1
drive   db 0
ndrv    db 0
letter  db 'A', 0
image_end:
        absolute image_end
%include "lib/gui_bss.inc"
bh_     resw 1
pathy   resw 1
ly      resw 1
sy      resw 1
rh      resw 1
rows    resw 1
clus    resw 1
count   resw 1
first   resw 1
last    resw 1
sel     resw 1
cur     resw 1
px      resw 1
py      resw 1
pc      resw 1
ty      resw 1
mx      resw 1
my      resw 1
lastt   resw 1
i       resb 1
err     resb 1
fg      resb 1
inv     resb 1
path    resb 72
volname resb 12
namebuf resb 14
line    resb 100
ent     resb 32
rec     resb ESZ
list    resb MAXF*ESZ
mem_end:
