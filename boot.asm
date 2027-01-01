; MiniSys 1.0 boot sector - 360K 5.25" floppy (9 spt, 2 heads)
        cpu 8086
        bits 16
        org 0x7C00
KSEG    equ 0x0060
        jmp short start
        nop
        db 'MINISYS '
        dw 512
        db 2
        dw 1
        db 2
        dw 112, 720
        db 0xFD
        dw 2, 9, 2
        dd 0, 0
        db 0, 0, 0x29
        dd 0x19861230
        db 'MINISYS    ', 'FAT12   '
start:  cli
        xor ax, ax
        mov ds, ax
        mov ss, ax
        mov sp, 0x7C00
        sti
        cld
        mov [drive], dl
        mov ax, KSEG
        mov es, ax
        xor bx, bx
        mov si, 12              ; KERNEL.SYS: first data cluster
        mov bp, KSECTORS
.next:  mov di, 4               ; retries
.try:   mov ax, si
        mov cl, 18
        div cl                  ; al = cylinder, ah = 0..17
        mov ch, al
        xor dh, dh
        mov cl, ah
        cmp cl, 9
        jb .h0
        sub cl, 9
        inc dh
.h0:    inc cl
        mov dl, [drive]
        mov ax, 0x0201
        int 0x13
        jnc .ok
        xor ax, ax
        int 0x13
        dec di
        jnz .try
        mov si, msg
.pr:    lodsb
        or al, al
        jz .dead
        mov ah, 0x0E
        mov bx, 7
        int 0x10
        jmp .pr
.dead:  hlt
        jmp .dead
.ok:    mov ax, es
        add ax, 0x20
        mov es, ax
        inc si
        dec bp
        jnz .next
        mov dl, [drive]
        jmp KSEG:0
msg     db 'Disk error', 0
drive   db 0
        times 510-($-$$) db 0
        dw 0xAA55
