; MiniSys SDK - system calls and helpers for applications
        cpu 8086
        bits 16
        org 0
EV_INIT  equ 1
EV_PAINT equ 2
EV_CLICK equ 3
EV_KEY   equ 4
EV_TICK  equ 5
EV_OPEN  equ 6
EV_DRAG  equ 7
EV_UP    equ 8
BLACK    equ 0
WHITE    equ 15
SYS_INFO    equ 0
SYS_RECT    equ 1
SYS_TEXT    equ 2
SYS_DRIVES  equ 3
SYS_MOUNT   equ 4
SYS_DIROPEN equ 5
SYS_DIRNEXT equ 6
SYS_OPEN    equ 7
SYS_READ    equ 8
SYS_WRITE   equ 9
SYS_CLOSE   equ 10
SYS_MEMWALK equ 11
SYS_BLIT    equ 12
SYS_OPENDOC equ 13
SYS_GETDOC  equ 14
SYS_DIRTY   equ 15
SYS_TICKS   equ 16
SYS_PATTERN equ 17
%macro API 1
        mov ah, %1
        int 0x60
%endmacro
%macro HEADER 1-2 0             ; title, flags (1 = app uses Esc)
        db 'MA'
        dw entry, %1, mem_end, %2
%endmacro
%macro RECT 5                   ; x, y, w, h, colour
        mov bx, %1
        mov cx, %2
        mov si, %3
        mov di, %4
        mov al, %5
        API SYS_RECT
%endmacro
%macro TEXT 4                   ; string, x, y, colour
        mov si, %1
        mov bx, %2
        mov cx, %3
        mov al, %4
        xor dl, dl
        API SYS_TEXT
%endmacro
