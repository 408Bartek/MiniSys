; ---------------------------------------------------------------- mouse
; bus_type: 0 = interrupt driven or none, 1 = InPort, 2 = Logitech bus
; buttons: bit 0 = left. dxacc/dyacc: movement, y positive = down
BUS     equ 0x23C

mouse_detect:
        xor bp, bp              ; BP = COM index 0,1
.serial:
        call com_base           ; DX = base
        jz .nextc
        mov bl, 0x02            ; 7N1
        call uart_init
        call probe_m
        jne .nextc
        mov byte [proto], 1     ; Microsoft
        call com_hook
        mov ax, s_com1
        or bp, bp
        jz .nm
        mov ax, s_com2
.nm:    mov [mname], ax
        ret
.nextc: inc bp
        cmp bp, 2
        jb .serial

        call ps2_init
        jc .inport
        mov word [mname], s_ps2
        ret

.inport:                        ; signature alternates DEh / 12h
        mov dx, BUS+2
        in al, dx
        mov ah, al
        in al, dx
        cmp ax, 0xDE12
        je .isinp
        cmp ax, 0x12DE
        jne .logi
.isinp: mov dx, BUS
        mov al, 0x80            ; reset
        out dx, al
        mov al, 7               ; mode register
        out dx, al
        inc dx
        xor al, al              ; no interrupts
        out dx, al
        mov byte [bus_type], 1
        mov word [mname], s_inp
        ret

.logi:  mov dx, BUS+3
        mov al, 0x91            ; 8255 setup
        out dx, al
        mov dx, BUS+1
        mov al, 0xA5
        out dx, al
        jmp short $+2
        in al, dx
        cmp al, 0xA5
        jne .msys
        mov dx, BUS+2
        mov al, 0x10            ; no interrupts
        out dx, al
        mov byte [bus_type], 2
        mov word [mname], s_logi
        ret

.msys:  xor bp, bp              ; Mouse Systems mice do not identify
.m:     call com_base           ; themselves: listen on every port
        jz .mn
        mov bl, 0x03            ; 8N1
        call uart_init
        mov byte [proto], 2
        call com_hook
        mov word [mname], s_msys
.mn:    inc bp
        cmp bp, 2
        jb .m
        ret

com_base:                       ; BP = index -> DX (ZF if absent)
        push es
        mov ax, 0x40
        mov es, ax
        mov bx, bp
        shl bx, 1
        mov dx, [es:bx]
        pop es
        mov si, bx
        mov [ports+si], dx
        or dx, dx
        ret

uart_init:                      ; DX = base, BL = line control
        push dx
        add dx, 3
        mov al, 0x80
        out dx, al
        sub dx, 3
        mov al, 96              ; 1200 baud
        out dx, al
        inc dx
        xor al, al
        out dx, al              ; divisor high
        add dx, 2
        mov al, bl
        out dx, al
        sub dx, 2
        xor al, al
        out dx, al              ; interrupts off
        pop dx
        ret

; drop DTR/RTS, raise them, wait for the mouse to say "M". ZF = found
probe_m:
        push dx
        add dx, 4
        xor al, al
        out dx, al
        mov cx, 4
        call delay
        sub dx, 4
        in al, dx               ; flush
        add dx, 4
        mov al, 0x03
        out dx, al
        sub dx, 4
        call ticks
        mov bx, ax
.w:     add dx, 5
        in al, dx
        sub dx, 5
        test al, 1
        jz .t
        in al, dx
        and al, 0x7F
        cmp al, 'M'
        je .x                   ; ZF set
.t:     call ticks
        sub ax, bx
        cmp ax, 12
        jb .w
        or al, 1                ; clear ZF
.x:     pop dx
        ret

com_hook:                       ; BP = index, DX = base
        cli
        mov bx, bp
        mov si, bp
        shl si, 1
        push es
        xor ax, ax
        mov es, ax
        mov di, 0x0C*4          ; COM1 = IRQ4
        mov ax, isr4
        or bx, bx
        jz .v
        mov di, 0x0B*4          ; COM2 = IRQ3
        mov ax, isr3
.v:     push ax
        mov ax, [es:di]
        mov [oldvec+si], ax     ; offsets and segments kept apart
        mov ax, [es:di+2]
        mov [oldseg+si], ax
        pop ax
        mov [es:di], ax
        mov [es:di+2], cs
        pop es
        mov byte [hooked+bx], 1
        push dx
        add dx, 4
        mov al, 0x0B            ; DTR, RTS, OUT2
        out dx, al
        sub dx, 4
        in al, dx
        inc dx
        mov al, 1               ; receive interrupt
        out dx, al
        pop dx
        in al, 0x21
        mov ah, 0xEF
        or bp, bp
        jz .m
        mov ah, 0xF7
.m:     and al, ah
        out 0x21, al
        sti
        ret

isr4:   push dx
        push ax
        mov dx, [cs:ports]
        jmp short isr
isr3:   push dx
        push ax
        mov dx, [cs:ports+2]
isr:    push bx
        push ds
        push cs
        pop ds
.more:  add dx, 5
        in al, dx
        sub dx, 5
        test al, 1
        jz .eoi
        test al, 0x0E           ; overrun / parity / framing error
        jz .good
        mov byte [pcount], 0
        in al, dx
        jmp .more
.good:  in al, dx
        call mbyte
        jmp .more
.eoi:   mov al, 0x20
        out 0x20, al
        pop ds
        pop bx
        pop ax
        pop dx
        iret

mbyte:  cmp byte [proto], 2
        je .msys
        ; Microsoft: 1st byte has bit 6 set
        test al, 0x40
        jz .cont
        mov [pkt], al
        mov byte [pcount], 1
        ret
.cont:  cmp byte [pcount], 0
        je .x
        mov bl, [pcount]
        xor bh, bh
        mov [pkt+bx], al
        inc byte [pcount]
        cmp byte [pcount], 3
        jb .x
        mov byte [pcount], 0
        mov al, [pkt]
        mov bl, al
        mov bh, al
        and al, 0x20            ; left button
        mov al, 0
        jz .b
        inc al
.b:     mov [buttons], al
        ror bl, 1
        ror bl, 1               ; X7..X6 to bits 7..6
        and bl, 0xC0
        mov al, [pkt+1]
        and al, 0x3F
        or al, bl
        cbw
        add [dxacc], ax
        shl bh, 1               ; Y7..Y6 (bits 3..2) to 7..6
        shl bh, 1
        shl bh, 1
        shl bh, 1
        and bh, 0xC0
        mov al, [pkt+2]
        and al, 0x3F
        or al, bh
        cbw
        add [dyacc], ax
.x:     ret
        ; Mouse Systems: 10000LMR dx dy dx dy, buttons active low, y up
.msys:  cmp byte [pcount], 0
        jne .d
        mov ah, al
        and ah, 0xF8
        cmp ah, 0x80
        jne .x
        test al, 4
        mov al, 0
        jnz .b2
        inc al
.b2:    mov [buttons], al
        mov byte [pcount], 1
        ret
.d:     cbw
        test byte [pcount], 1
        jz .yy
        add [dxacc], ax
        jmp .n
.yy:    sub [dyacc], ax
.n:     inc byte [pcount]
        cmp byte [pcount], 5
        jb .x
        mov byte [pcount], 0
        ret

; PS/2 mouse through the BIOS (INT 15h AH=C2h). CF = none
ps2_init:
        int 0x11
        test al, 4
        jz .no
        push es
        mov ax, 0xC205          ; 3-byte packets
        mov bh, 3
        int 0x15
        jc .f
        push cs
        pop es
        mov bx, ps2_cb
        mov ax, 0xC207
        int 0x15
        jc .f
        mov ax, 0xC200
        mov bh, 1               ; enable
        int 0x15
        jc .f
        mov byte [ps2_on], 1
        pop es
        clc
        ret
.f:     pop es
.no:    stc
        ret

ps2_cb: push bp                 ; far call: status, x, y, z on stack
        mov bp, sp
        push ax
        push bx
        push ds
        push cs
        pop ds
        mov bx, [bp+12]         ; status
        mov al, bl
        and al, 1
        mov [buttons], al
        mov al, [bp+10]         ; x, sign in status bit 4
        xor ah, ah
        test bl, 0x10
        jz .x
        dec ah
.x:     add [dxacc], ax
        mov al, [bp+8]          ; y, positive = up
        xor ah, ah
        test bl, 0x20
        jz .y
        dec ah
.y:     sub [dyacc], ax
        pop ds
        pop bx
        pop ax
        pop bp
        retf

mouse_poll:                     ; bus mice only
        cmp byte [bus_type], 0
        je .x
        cmp byte [bus_type], 2
        je .logi
        mov dx, BUS
        mov al, 7
        out dx, al
        inc dx
        mov al, 0x20            ; hold counters
        out dx, al
        dec dx
        mov al, 1
        out dx, al
        inc dx
        in al, dx
        cbw
        add [dxacc], ax
        dec dx
        mov al, 2
        out dx, al
        inc dx
        in al, dx
        cbw
        add [dyacc], ax
        dec dx
        xor al, al
        out dx, al
        inc dx
        in al, dx
        shr al, 1
        shr al, 1               ; bit 2 = left
        and al, 1
        mov [buttons], al
        dec dx
        mov al, 7
        out dx, al
        inc dx
        xor al, al              ; release
        out dx, al
.x:     ret
.logi:  mov ah, 0x80            ; X low
        call lnib
        mov bl, al
        mov ah, 0xA0            ; X high
        call lnib
        mov cl, 4
        shl al, cl
        or al, bl
        cbw
        add [dxacc], ax
        mov ah, 0xC0            ; Y low
        call lnib
        mov bl, al
        mov ah, 0xE0            ; Y high + buttons
        call lnib
        mov bh, al
        mov cl, 4
        shl al, cl
        or al, bl
        cbw
        add [dyacc], ax
        mov dx, BUS
        in al, dx
        not al
        mov cl, 7
        shr al, cl              ; bit 7 low = left pressed
        mov [buttons], al
        mov dx, BUS+2
        mov al, 0x10            ; release hold
        out dx, al
        ret
lnib:   mov dx, BUS+2
        mov al, ah
        or al, 0x10
        out dx, al
        mov dx, BUS
        in al, dx
        and al, 0x0F
        ret

mouse_off:
        cmp byte [ps2_on], 0
        je .s
        mov ax, 0xC200
        xor bh, bh
        int 0x15
.s:     cli
        xor bx, bx
.c:     cmp byte [hooked+bx], 0
        je .n
        mov si, bx
        shl si, 1
        mov dx, [ports+si]
        inc dx
        xor al, al
        out dx, al              ; UART interrupts off
        add dx, 3
        out dx, al              ; DTR/RTS off (mouse powers down)
        in al, 0x21
        mov ah, 0x10
        or bx, bx
        jz .m
        mov ah, 0x08
.m:     or al, ah
        out 0x21, al
        mov di, 0x0C*4
        or bx, bx
        jz .v
        mov di, 0x0B*4
.v:     push es
        xor ax, ax
        mov es, ax
        mov ax, [oldvec+si]
        mov [es:di], ax
        mov ax, [oldseg+si]
        mov [es:di+2], ax
        pop es
.n:     inc bx
        cmp bx, 2
        jb .c
        sti
        ret

s_com1  db 'Mouse: serial COM1', 0
s_com2  db 'Mouse: serial COM2', 0
s_ps2   db 'Mouse: PS/2', 0
s_inp   db 'Mouse: InPort bus', 0
s_logi  db 'Mouse: Logitech bus', 0
s_msys  db 'Mouse Systems serial', 0
s_none  db 'No mouse: Alt+Space', 0

mname   dw s_none
bus_type db 0
proto   db 0
ps2_on  db 0
buttons db 0
pcount  db 0
pkt     db 0, 0, 0
hooked  db 0, 0
ports   dw 0, 0
oldvec  dw 0, 0
oldseg  dw 0, 0
dxacc   dw 0
dyacc   dw 0
