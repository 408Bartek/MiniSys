; ---------------------------------------------------------------- memory manager
; A chain of blocks covering all RAM above the kernel. Each starts with a
; 16-byte header: owner (0 free, 1..255 app slot + 1), size in paragraphs, name.
mem_init:
        push es
        mov ax, cs
        add ax, KERN_PARAS
        mov [mem_first], ax
        mov es, ax
        int 0x12
        mov cl, 6
        shl ax, cl
        mov [mem_top], ax
        sub ax, [es_first]
        dec ax
        mov word [es:0], 0
        mov [es:2], ax
        pop es
        ret
es_first equ mem_first

; BX = paragraphs, DL = owner, DS:SI = 8-char name -> AX = segment. CF = no room
mem_alloc:
        push es
        push cx
        push di
        mov ax, [mem_first]
.n:     cmp ax, [mem_top]
        jae .no
        mov es, ax
        cmp byte [es:0], 0
        jne .nx
        cmp [es:2], bx
        jae .got
.nx:    add ax, [es:2]
        inc ax
        jmp .n
.got:   mov cx, [es:2]
        sub cx, bx
        cmp cx, 2
        jb .whole
        mov [es:2], bx
        push ax
        add ax, bx
        inc ax
        push es
        mov es, ax
        dec cx
        mov word [es:0], 0
        mov [es:2], cx
        pop es
        pop ax
.whole: mov [es:0], dl
        push ax
        mov di, 4
        mov cx, 8
        rep movsb
        xor al, al
        stosb
        pop ax
        inc ax
        clc
        jmp .x
.no:    stc
.x:     pop di
        pop cx
        pop es
        ret

mem_largest:                    ; -> AX = paragraphs in the biggest free block
        push es
        push dx
        xor dx, dx
        mov ax, [mem_first]
.n:     cmp ax, [mem_top]
        jae .x
        mov es, ax
        cmp byte [es:0], 0
        jne .nx
        cmp [es:2], dx
        jbe .nx
        mov dx, [es:2]
.nx:    add ax, [es:2]
        inc ax
        jmp .n
.x:     mov ax, dx
        pop dx
        pop es
        ret

mem_free:                       ; AX = segment returned by mem_alloc
        push es
        dec ax
        mov es, ax
        mov byte [es:0], 0
        pop es
        jmp mem_join

mem_free_owner:                 ; DL = owner: everything an app allocated
        push es
        mov ax, [mem_first]
.n:     cmp ax, [mem_top]
        jae .x
        mov es, ax
        cmp [es:0], dl
        jne .nx
        mov byte [es:0], 0
.nx:    add ax, [es:2]
        inc ax
        jmp .n
.x:     pop es
        jmp mem_join

mem_join:                       ; merge neighbouring free blocks
        push es
        push bx
        mov ax, [mem_first]
.n:     mov es, ax
        mov bx, ax
        add bx, [es:2]
        inc bx                  ; next header
        cmp bx, [mem_top]
        jae .x
        cmp byte [es:0], 0
        jne .adv
        push es
        mov es, bx
        cmp byte [es:0], 0
        mov bx, [es:2]
        pop es
        jne .adv
        inc bx
        add [es:2], bx
        jmp .n
.adv:   add ax, [es:2]
        inc ax
        jmp .n
.x:     pop bx
        pop es
        ret

mem_first dw 0
mem_top   dw 0
