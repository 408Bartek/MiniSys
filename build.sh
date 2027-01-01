#!/bin/sh
set -e
# logo.inc and icons come from mkart.py (needs Pillow); they are already generated
nasm -f bin ${DEFS} kernel.asm -o kernel.bin
nasm -f bin fman.asm -o fman.app
nasm -f bin memuse.asm -o memuse.app
nasm -f bin swrite.asm -o swrite.app
nasm -f bin brush.asm -o brush.app
nasm -f bin calc.asm -o calc.app
nasm -f bin clock.asm -o clock.app
nasm -f bin calendar.asm -o calendar.app
nasm -f bin puzzle.asm -o puzzle.app
nasm -f bin reversi.asm -o reversi.app
S=$(( ($(wc -c < kernel.bin) + 511) / 512 ))
nasm -f bin -DKSECTORS=$S boot.asm -o boot.bin
python3 mkdisk.py
# image + 11.4K of buffers must leave 2K of stack in the 32K kernel segment
test $(wc -c < kernel.bin) -lt 17500
wc -c kernel.bin *.app
