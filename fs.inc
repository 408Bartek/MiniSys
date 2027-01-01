; ---------------------------------------------------------------- MiniSys FS
; FAT12/FAT16 on floppies, read and write. One write-back sector cache for
; data/directories and one for the FAT. Errors (AL): 1 drive not ready,
; 2 not a DOS disk, 3 disk full, 4 write protected, 5 not found,
; 6 folder full, 7 bad handle / read only / too big

disk_io:                        ; AH = 2 read / 3 write, DX:= LBA in AX, ES:BX
        push cx
        push dx
        push si
        push di
        mov si, ax              ; function in SI high byte
        mov ax, di
        xor dx, dx
        div word [g_spt]
        mov cl, dl
        inc cl
        xor dx, dx
        div word [g_heads]
        mov ch, al
        mov dh, dl
        mov dl, [drive_no]
        mov di, 4
.try:   mov ax, si
        mov al, 1
        int 0x13
        jnc .ok
        cmp ah, 3               ; write protected
        jne .retry
        mov al, 4
        stc
        jmp .ok
.retry: xor ax, ax
        int 0x13
        dec di
        jnz .try
        mov al, 1
        stc
.ok:    pop di
        pop si
        pop dx
        pop cx
        ret
read_lba:                       ; AX = sector, ES:BX = buffer
        push di
        mov di, ax
        mov ah, 2
        call disk_io
        pop di
        ret
write_lba:
        push di
        mov di, ax
        mov ah, 3
        call disk_io
        pop di
        ret

; ---- caches (buffers live in the kernel segment)
drop_cache:
        mov word [sec_lba], 0xFFFF
        mov word [fat_cached], 0xFFFF
        mov byte [sec_dirty], 0
        mov byte [fat_dirty], 0
        ret

flush_sec:                      ; CF, AL
        cmp byte [sec_dirty], 0
        je .ok
        push bx
        push es
        push ds
        pop es
        mov ax, [sec_lba]
        mov bx, secbuf
        call write_lba
        pop es
        pop bx
        jc .x
        mov byte [sec_dirty], 0
.ok:    clc
.x:     ret

get_sec:                        ; AX = LBA -> secbuf. CF, AL
        cmp ax, [sec_lba]
        je .ok
        push ax
        call flush_sec
        jc .e
        pop ax
        push bx
        push es
        push ds
        pop es
        push ax
        mov bx, secbuf
        call read_lba
        pop bx
        jc .r
        mov [sec_lba], bx
        jmp .p
.r:     mov word [sec_lba], 0xFFFF
.p:     pop es
        pop bx
        ret
.e:     inc sp
        inc sp
        stc
        ret
.ok:    clc
        ret

new_sec:                        ; AX = LBA about to be overwritten completely
        push ax
        call flush_sec
        pop bx
        jc .x
        mov [sec_lba], bx
        push es
        push ds
        pop es
        push di
        push cx
        mov di, secbuf
        mov cx, 256
        xor ax, ax
        rep stosw
        pop cx
        pop di
        pop es
        mov byte [sec_dirty], 1
        clc
.x:     ret

flush_fat:                      ; write the cached FAT sector to every copy
        cmp byte [fat_dirty], 0
        je .ok
        push bx
        push cx
        push es
        push ds
        pop es
        mov cx, [nfats]
        mov ax, [fat_cached]
.n:     push ax
        mov bx, fatbuf
        call write_lba
        pop bx
        jc .x
        mov ax, bx
        add ax, [spf]
        loop .n
        mov byte [fat_dirty], 0
        clc
.x:     pop es
        pop cx
        pop bx
        ret
.ok:    clc
        ret

fat_sector:                     ; AX = sector within FAT -> fatbuf
        add ax, [fat_start]
        cmp ax, [fat_cached]
        je .ok
        push ax
        call flush_fat
        pop ax
        jc .x
        push bx
        push es
        push ds
        pop es
        push ax
        mov bx, fatbuf
        call read_lba
        pop bx
        jc .r
        mov [fat_cached], bx
        jmp .p
.r:     mov word [fat_cached], 0xFFFF
.p:     pop es
        pop bx
.x:     ret
.ok:    clc
        ret

fat_byte:                       ; SI = byte offset in FAT -> BX = address
        mov ax, si
        mov cl, 9
        shr ax, cl
        call fat_sector
        jc .x
        mov bx, si
        and bx, 511
        lea bx, [fatbuf+bx]
        clc
.x:     ret

mount:  mov [drive_no], dl      ; DL = BIOS drive
        call drop_cache
        mov word [g_spt], 9
        mov word [g_heads], 2
        xor ax, ax
        call get_sec
        jc .x
        cmp word [secbuf+11], 512
        jne .bad
        mov al, [secbuf+13]
        xor ah, ah
        or al, al
        jz .bad
        mov [g_spc], ax
        mov ax, [secbuf+24]
        or ax, ax
        jz .bad
        cmp ax, 63
        ja .bad
        mov [g_spt], ax
        mov ax, [secbuf+26]
        dec ax
        cmp ax, 1
        ja .bad
        inc ax
        mov [g_heads], ax
        mov ax, [secbuf+14]
        mov [fat_start], ax
        mov al, [secbuf+16]
        xor ah, ah
        dec ax
        cmp ax, 1
        ja .bad
        inc ax
        mov [nfats], ax
        mov bx, [secbuf+22]
        mov [spf], bx
        mul bx
        add ax, [fat_start]
        mov [root_start], ax
        mov ax, [secbuf+17]
        add ax, 15
        mov cl, 4
        shr ax, cl
        mov [root_secs], ax
        add ax, [root_start]
        mov [data_start], ax
        mov bx, [secbuf+19]
        or bx, bx
        jz .bad
        sub bx, ax
        jbe .bad
        mov ax, bx
        xor dx, dx
        div word [g_spc]
        add ax, 2
        mov [max_clus], ax
        mov word [hint], 2
        clc
.x:     ret
.bad:   mov al, 2
        stc
        ret

clus_lba:                       ; AX = cluster -> first sector. CF invalid
        cmp ax, 2
        jb .bad
        cmp ax, [max_clus]
        jae .bad
        sub ax, 2
        mul word [g_spc]
        add ax, [data_start]
        clc
        ret
.bad:   stc
        ret

fat_next:                       ; AX = cluster -> AX = its FAT entry. CF error
        push bx
        push cx
        push dx
        push si
        push di
        cmp word [max_clus], 4087
        jae .f16
        mov di, ax
        mov si, ax
        shr si, 1
        add si, ax
        call fat_byte
        jc .x
        mov dl, [bx]
        inc si
        call fat_byte
        jc .x
        mov ah, [bx]
        mov al, dl
        test di, 1
        jz .even
        mov cl, 4
        shr ax, cl
.even:  and ax, 0x0FFF
        clc
        jmp .x
.f16:   mov di, ax
        mov al, ah
        xor ah, ah
        call fat_sector
        jc .x
        mov bx, di
        xor bh, bh
        shl bx, 1
        mov ax, [fatbuf+bx]
        clc
.x:     pop di
        pop si
        pop dx
        pop cx
        pop bx
        ret

fat_set:                        ; cluster AX = value DX. CF error
        push ax
        push bx
        push cx
        push dx
        push si
        push di
        cmp word [max_clus], 4087
        jae .f16
        mov di, ax
        mov si, ax
        shr si, 1
        add si, ax
        call fat_byte
        jc .x
        test di, 1
        jnz .odd
        mov [bx], dl
        mov byte [fat_dirty], 1
        inc si
        call fat_byte
        jc .x
        mov al, [bx]
        and al, 0xF0
        and dh, 0x0F
        or al, dh
        jmp .st
.odd:   mov cl, 4
        shl dx, cl              ; DL = low nibble << 4, DH = high 8 bits
        mov al, [bx]
        and al, 0x0F
        or al, dl
        mov [bx], al
        mov byte [fat_dirty], 1
        inc si
        call fat_byte
        jc .x
        mov al, dh
.st:    mov [bx], al
        jmp .ok
.f16:   mov di, ax
        mov al, ah
        xor ah, ah
        call fat_sector
        jc .x
        mov bx, di
        xor bh, bh
        shl bx, 1
        mov [fatbuf+bx], dx
.ok:    mov byte [fat_dirty], 1
        clc
.x:     pop di
        pop si
        pop dx
        pop cx
        pop bx
        pop ax
        ret

alloc_clus:                     ; -> AX = a free cluster, marked as end. CF, AL
        push cx
        push dx
        mov cx, [max_clus]
        sub cx, 2
        mov dx, [hint]
.n:     cmp dx, [max_clus]
        jb .c
        mov dx, 2
.c:     mov ax, dx
        call fat_next
        jc .x
        or ax, ax
        jz .got
        inc dx
        loop .n
        mov al, 3
        stc
        jmp .x
.got:   mov ax, dx
        mov [hint], dx
        mov dx, 0xFFFF
        call fat_set
        jc .x
        clc
.x:     pop dx
        pop cx
        ret

free_chain:                     ; AX = first cluster (0 = none)
        push cx
        push dx
        mov cx, [max_clus]      ; guards against loops
.n:     cmp ax, 2
        jb .x
        cmp ax, [max_clus]
        jae .x
        push ax
        call fat_next
        mov dx, ax
        pop ax
        jc .x
        push dx
        xor dx, dx
        call fat_set
        pop ax
        loop .n
.x:     pop dx
        pop cx
        ret

; ---- directories
dir_open:                       ; BX = first cluster, 0 = root
        mov [d_clus], bx
        mov word [d_idx], 16
        mov word [d_guard], 512
        mov word [d_left], 0
        mov byte [d_raw], 0
        or bx, bx
        jnz .sub
        mov ax, [root_start]
        mov [d_lba], ax
        mov ax, [root_secs]
        mov [d_left], ax
        ret
.sub:   mov ax, bx
        call clus_lba
        jc .x
        mov [d_lba], ax
        mov ax, [g_spc]
        mov [d_left], ax
.x:     ret

dir_next:                       ; -> BX = entry in secbuf. CF: end (AL=0) / error
        cmp word [d_idx], 16
        jb .have
        cmp word [d_left], 0
        jne .load
        cmp word [d_clus], 0
        je .end
        mov ax, [d_clus]
        call fat_next
        jc .err
        mov [d_clus], ax
        call clus_lba
        jc .end
        mov [d_lba], ax
        mov ax, [g_spc]
        mov [d_left], ax
.load:  dec word [d_guard]
        jz .end
        inc word [d_lba]
        dec word [d_left]
        mov word [d_idx], 0
.have:  mov ax, [d_lba]
        dec ax
        call get_sec            ; cached: usually no disk access
        jc .err
        mov bx, [d_idx]
        inc word [d_idx]
        mov cl, 5
        shl bx, cl
        add bx, secbuf
        cmp byte [d_raw], 0
        jne .ret
        cmp byte [bx], 0
        je .end
        cmp byte [bx], 0xE5
        je dir_next
        cmp byte [bx+11], 0x0F
        je dir_next
.ret:   clc
        ret
.end:   mov word [d_clus], 0
        mov word [d_left], 0
        mov word [d_idx], 16
        xor al, al
        stc
        ret
.err:   mov al, 1
        stc
        ret

find:                           ; [fname] in folder [fdir] -> BX. CF, AL
        mov bx, [fdir]
        call dir_open
.n:     call dir_next
        jc .no
        test byte [bx+11], 0x18
        jnz .n
        mov si, fname
        mov di, bx
        mov cx, 11
        repe cmpsb
        jne .n
        clc
        ret
.no:    or al, al
        jnz .e
        mov al, 5
.e:     stc
        ret

find_slot:                      ; a free directory entry -> BX. CF, AL
        mov bx, [fdir]
        call dir_open
        mov byte [d_raw], 1
.n:     call dir_next
        jc .no
        cmp byte [bx], 0
        je .ok
        cmp byte [bx], 0xE5
        jne .n
.ok:    clc
        ret
.no:    mov al, 6
        stc
        ret

; ---- file handles
NH      equ 4
H_USED  equ 0
H_DRV   equ 1
H_MODE  equ 2
H_OWN   equ 3
H_FIRST equ 4
H_CUR   equ 6
H_SIZE  equ 8
H_POS   equ 10
H_LBA   equ 12                  ; directory entry: sector, offset
H_OFS   equ 14
H_OLD   equ 16                  ; chain to free once the new one is safe
H_SEC   equ 18
H_DIR   equ 20
H_NAME  equ 22
HSIZE   equ 34

; DL = drive, BX = folder, AL = 0 read / 1 create, [fname] set.
; -> AX = handle, CX = size. CF, AL = error
f_open: mov [fmode], al
        mov [fdir], bx
        mov [fdrv], dl
        mov si, handles
        xor di, di
.h:     cmp byte [si+H_USED], 0
        je .got
        add si, HSIZE
        inc di
        cmp di, NH
        jb .h
        mov al, 7
        stc
        ret
.got:   mov [hptr], si
        mov [hnum], di
        mov dl, [fdrv]
        call mount
        jc .x
        mov di, [hptr]
        push di
        mov cx, HSIZE
        xor al, al
        rep stosb
        pop di
        mov al, [fdrv]
        mov [di+H_DRV], al
        mov al, [fmode]
        mov [di+H_MODE], al
        mov al, [run]
        mov [di+H_OWN], al
        mov ax, [fdir]
        mov [di+H_DIR], ax
        add di, H_NAME
        mov si, fname
        mov cx, 11
        rep movsb
        call find
        jc .nofile
        cmp word [bx+30], 0
        jne .big
        cmp byte [fmode], 0
        je .info
        test byte [bx+11], 0x01
        jnz .big
.info:  mov di, [hptr]
        mov ax, [bx+26]
        mov [di+H_FIRST], ax
        mov [di+H_CUR], ax
        mov cx, [bx+28]
        mov [di+H_SIZE], cx
        jmp .where
.nofile:
        cmp al, 5
        jne .fail
        cmp byte [fmode], 0
        je .fail
        call find_slot
        jc .x
        mov di, [hptr]
.where: mov ax, [sec_lba]
        mov [di+H_LBA], ax
        sub bx, secbuf
        mov [di+H_OFS], bx
        cmp byte [fmode], 0
        je .done
        mov ax, [di+H_FIRST]    ; writing builds a new chain
        mov [di+H_OLD], ax
        mov word [di+H_FIRST], 0
        mov word [di+H_CUR], 0
        mov word [di+H_SIZE], 0
.done:  mov byte [di+H_USED], 1
        mov cx, [di+H_SIZE]
        mov ax, [hnum]
        clc
        ret
.big:   mov al, 7
.fail:  stc
.x:     ret

h_get:                          ; BX = handle -> DI, drive mounted. CF, AL
        cmp bx, NH
        jae .bad
        mov ax, HSIZE
        mul bx
        add ax, handles
        mov di, ax
        cmp byte [di+H_USED], 0
        je .bad
        mov dl, [di+H_DRV]
        cmp dl, [drive_no]
        je .ok
        call flush_sec
        jc .x
        call flush_fat
        jc .x
        push di
        call mount
        pop di
        ret
.ok:    clc
        ret
.bad:   mov al, 7
        stc
.x:     ret

; sector for the current position. DI = handle. -> AX = LBA. CF, AL
h_sector:
        mov ax, [di+H_POS]
        test ax, 511
        jnz .lba
        or ax, ax
        jz .first
        inc word [di+H_SEC]
        mov ax, [di+H_SEC]
        cmp ax, [g_spc]
        jb .lba
        mov word [di+H_SEC], 0
        cmp byte [di+H_MODE], 0
        jne .grow
        mov ax, [di+H_CUR]
        call fat_next
        jc .x
        mov [di+H_CUR], ax
        jmp .lba
.first: cmp byte [di+H_MODE], 0
        je .lba
        call alloc_clus
        jc .x
        mov [di+H_FIRST], ax
        mov [di+H_CUR], ax
        jmp .lba
.grow:  call alloc_clus
        jc .x
        mov dx, ax
        mov ax, [di+H_CUR]
        call fat_set
        jc .x
        mov [di+H_CUR], dx
.lba:   mov ax, [di+H_CUR]
        call clus_lba
        jc .bad
        add ax, [di+H_SEC]
        clc
        ret
.bad:   mov al, 2
        stc
.x:     ret

; BX = handle, CX = count, buffer [ubuf_seg]:[ubuf]. -> AX = bytes read
f_read: call h_get
        jc .x
        mov word [fdone], 0
        mov ax, [di+H_SIZE]
        sub ax, [di+H_POS]
        cmp cx, ax
        jbe .n
        mov cx, ax
.n:     mov [fleft], cx
.l:     cmp word [fleft], 0
        je .ok
        call h_sector
        jc .x
        call get_sec
        jc .x
        call h_chunk            ; SI = in secbuf, CX = bytes
        push di
        push es
        mov es, [ubuf_seg]
        mov di, [ubuf]
        rep movsb
        mov [ubuf], di
        pop es
        pop di
        jmp .l
.ok:    mov ax, [fdone]
        clc
.x:     ret

h_chunk:                        ; advance by what fits in this sector
        mov si, [di+H_POS]
        and si, 511
        mov cx, 512
        sub cx, si
        cmp cx, [fleft]
        jbe .c
        mov cx, [fleft]
.c:     add si, secbuf
        add [di+H_POS], cx
        add [fdone], cx
        sub [fleft], cx
        ret

f_write:                        ; BX = handle, CX = count from [ubuf_seg]:[ubuf]
        call h_get
        jc .x
        cmp byte [di+H_MODE], 1
        jne .bad
        mov ax, [di+H_POS]      ; files are limited to 64K
        add ax, cx
        jc .bad
        mov [fleft], cx
.l:     cmp word [fleft], 0
        je .ok
        call h_sector
        jc .x
        test word [di+H_POS], 511
        jnz .old
        call new_sec
        jmp .g
.old:   call get_sec
.g:     jc .x
        call h_chunk
        push di
        push ds
        mov di, si
        mov si, [ubuf]
        add [ubuf], cx
        mov ds, [ubuf_seg]
        rep movsb               ; ES = DS = kernel on entry
        pop ds
        pop di
        mov byte [sec_dirty], 1
        mov ax, [di+H_POS]
        mov [di+H_SIZE], ax
        jmp .l
.ok:    clc
        ret
.bad:   mov al, 7
        stc
.x:     ret

; BX = handle, AL = 1 to abandon a write. CF, AL
f_close:
        mov [fabort], al
        call h_get
        jc .gone
        cmp byte [di+H_MODE], 0
        je .free
        cmp byte [fabort], 0
        jne .abort
        ; 1. data and FAT, 2. directory entry, 3. release the old chain
        call flush_sec
        jc .abort
        call flush_fat
        jc .abort
        mov ax, [di+H_LBA]
        call get_sec
        jc .abort
        mov bx, [di+H_OFS]
        add bx, secbuf
        push di
        mov si, di
        add si, H_NAME
        mov di, bx
        mov cx, 11
        rep movsb
        pop di
        mov byte [bx+11], 0x20
        push di
        push bx
        lea di, [bx+12]
        mov cx, 20
        xor al, al
        rep stosb
        pop bx
        pop di
        mov word [bx+24], 0x0E21 ; date: MiniSys has no clock yet (1987-01-01)
        mov ax, [di+H_FIRST]
        mov [bx+26], ax
        mov ax, [di+H_SIZE]
        mov [bx+28], ax
        mov byte [sec_dirty], 1
        call flush_sec
        jc .abort
        mov ax, [di+H_OLD]
        call free_chain
        call flush_fat
        jc .gone
.free:  mov byte [di+H_USED], 0
        clc
        ret
.abort: push ax
        mov ax, [di+H_FIRST]
        call free_chain
        call flush_fat
        pop ax
        mov byte [di+H_USED], 0
        cmp byte [fabort], 0
        jne .q
        stc
        ret
.q:     clc
        ret
.gone:  mov byte [di+H_USED], 0
        stc
        ret

drive_no db 0
g_spt   dw 9
g_heads dw 2
g_spc   dw 1
nfats   dw 2
spf     dw 1
fat_start  dw 0
root_start dw 0
root_secs  dw 0
data_start dw 0
max_clus   dw 0
hint       dw 2
fat_cached dw 0xFFFF
sec_lba    dw 0xFFFF
sec_dirty  db 0
fat_dirty  db 0
d_clus  dw 0
d_lba   dw 0
d_left  dw 0
d_idx   dw 0
d_guard dw 0
d_raw   db 0
fname   times 11 db 0
fdir    dw 0
fdrv    db 0
fmode   db 0
fabort  db 0
hptr    dw 0
hnum    dw 0
ubuf    dw 0
ubuf_seg dw 0
fleft   dw 0
fdone   dw 0
handles times NH*HSIZE db 0
