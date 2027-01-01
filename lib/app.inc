; MiniSys library: what every small app does with lib/gui.inc
; gui_init, then give the buttons of table SI the standard height and move
; them below the title bar
app_buttons:
        push si
        call gui_init
        pop si
        push si
        mov ax, [g_fh]
        add ax, 6
.h:     cmp word [si], 0xFFFF
        je .d
        mov [si+6], ax
        add si, 10
        jmp .h
.d:     pop si
        jmp gui_place

app_clear:                      ; white out everything under the title bar
        mov cx, [g_top]
        mov di, [g_scrh]
        sub di, cx
        xor bx, bx
        mov si, 640
        jmp gui_clear

; BX,CX = click, SI = table -> AL = button (0FFh none), which blinks
app_click:
        push si
        call gui_which
        pop si
        cmp al, 0xFF
        je .x
        push ax
        mov ah, 10
        mul ah
        add si, ax
        push si
        mov al, 1
        call gui_button
        pop si
        xor al, al
        call gui_button
        pop ax
.x:     ret
