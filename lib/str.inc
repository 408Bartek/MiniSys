; append DX:AX in decimal at DI
putnum: push bx
        push cx
        push si
        mov bx, 10
        xor cx, cx
.d:     mov si, ax
        mov ax, dx
        xor dx, dx
        div bx
        xchg ax, si
        div bx
        push dx
        inc cx
        mov dx, si
        mov si, ax
        or si, dx
        jnz .d
.o:     pop ax
        add al, '0'
        mov [di], al
        inc di
        loop .o
        mov byte [di], 0
        pop si
        pop cx
        pop bx
        ret
; append string SI at DI
puts:   lodsb
        mov [di], al
        inc di
        or al, al
        jnz puts
        dec di
        ret
