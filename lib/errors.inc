; AL = file system error -> SI = message
errmsg: mov si, e_disk
        cmp al, 2
        jne .3
        mov si, e_nodos
.3:     cmp al, 3
        jne .4
        mov si, e_full
.4:     cmp al, 4
        jne .5
        mov si, e_wp
.5:     cmp al, 5
        jne .6
        mov si, e_nf
.6:     cmp al, 6
        jne .7
        mov si, e_dir
.7:     cmp al, 7
        jne .r
        mov si, e_ro
.r:     ret
e_disk  db '  Drive not ready', 0
e_nodos db '  Not a DOS disk', 0
e_full  db '  Disk full', 0
e_wp    db '  Write protected', 0
e_nf    db '  File not found', 0
e_dir   db '  Folder full', 0
e_ro    db '  File is read only or too big', 0
