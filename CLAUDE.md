# MiniSys OS — Architecture, File Map & Build Rules

## Repository Map (27 Source Files)

### Root (`./`) — Bootloader, Kernel & Standalone Apps
- **Boot & Build:**
  - `boot.asm` (1.5 KB): Boot sector; compiled with `-DKSECTORS=$S` into `boot.bin` (512B).
  - `build.sh` (533 B): Master build script (assembles kernel + apps, enforces `< 17,500` byte kernel limit, runs `mkdisk.py`).
  - `mkdisk.py` (1.4 KB): Pure-Python 360 KB (368,640 B) FAT12 floppy image builder (`minisys.img`).
  - `mkart.py` (3.4 KB): Asset generator (requires Pillow) for `logo.inc` and icons. Do not run unless artwork changes.
  - `README.txt` (298 B): Bundled onto root of `minisys.img`.
- **Kernel & Kernel Includes (Keep combined `kernel.bin` < 17,500 bytes):**
  - `kernel.asm` (21.3 KB): Core kernel entry, interrupt/syscall dispatch, and top-level includes.
  - `main.inc` (7.1 KB): Kernel main loop / desktop shell logic.
  - `fs.inc` (18.8 KB): FAT12 filesystem driver.
  - `mem.inc` (2.6 KB): Memory manager / segment allocation.
  - `apps.inc` (15.1 KB): `.app` binary loader & execution manager.
  - `mouse.inc` (10.9 KB): Mouse driver & cursor handling.
  - `ui.inc` (7.4 KB): Kernel-level window/desktop UI routines.
  - `about.inc` (8.8 KB): About dialog/module.
  - `logo.inc` (6.9 KB), `icons.inc` (4.6 KB), `kicons.inc` (613 B): Pre-generated bitmap/icon data.
- **User Applications (`*.app` flat binaries):**
  - `brush.asm` (27.1 KB) -> `brush.app` (Paint/drawing app)
  - `swrite.asm` (18.2 KB) -> `swrite.app` (Text editor/writer)
  - `fman.asm` (14.6 KB) -> `fman.app` (File manager)
  - `memuse.asm` (4.4 KB) -> `memuse.app` (Memory usage viewer)
  - `calc.asm`, `clock.asm`, `calendar.asm`, `puzzle.asm`, `reversi.asm` -> desk accessories and games
- **App slots:** up to 255 apps; each is one memory block of at most 32 KB (`mem_end` <= 32768). Launching needs a free block of 32 KB.

### `lib/` — Shared App SDK & BSS Includes
Always inspect `lib/` before modifying app UI, file dialogs, or syscalls so shared code stays centralized and out of `kernel.bin`:
- `lib/minisys.inc` (1.1 KB): Syscall numbers, constants, and ABI definitions.
- `lib/gui.inc` (6.2 KB) & `lib/gui_bss.inc` (256 B): Shared app GUI widgets/rendering and uninitialized BSS buffers.
- `lib/filedlg.inc` (12.4 KB) & `lib/filedlg_bss.inc` (475 B): Shared Open/Save file dialog and its BSS state.
- `lib/str.inc` (633 B): String manipulation helpers.
- `lib/app.inc`: button placement, window clearing and click feedback for small apps.
- `lib/errors.inc` (645 B): Shared error codes/messages.

## Build & Workflow Rules
1. **No In-Chat Compilation (Browser/Desktop Chat):** Do NOT run bash, code execution, or compile `minisys.img` inside chat—the user builds locally via `./build.sh`. Output only the updated assembly code or targeted edits for the specific file(s) requested.
2. **Local Claude Code Mode:** When running inside Claude Code in the local directory, run `./build.sh` after editing any `.asm`, `.inc`, `README.txt`, or `mkdisk.py` file to verify assembly and size limits.
3. **Token Discipline:** Never read all files indiscriminately. Open/request only the 1–2 `.asm`/`.inc` file(s) relevant to the current task.
4. **Kernel Segment Budget:** `kernel.bin` MUST stay strictly under **17,500 bytes** (`17500` + `11.4K` buffers + `2K` stack = 32K kernel segment). If a change pushes `kernel.bin` close to 17,500 bytes, optimize size or move non-kernel logic into `lib/` or `.app` binaries.
5. **FAT12 Image Layout (`mkdisk.py`):**
   - Sector 0: `boot.bin`; Sectors 1–4: Dual FAT12 tables (`0xFFD`, 1024B clusters); Sectors 5–11: Root dir (`MINISYS    `).
   - Data starts at Sector 12 (Cluster 2): **`KERNEL.SYS` (`kernel.bin`, attr `0x07`) MUST remain first at Cluster 2, unfragmented**, followed by `FMAN.APP`, `MEMUSE.APP`, `SWRITE.APP`, `BRUSH.APP`, `CALC.APP`, `CLOCK.APP`, `CALENDAR.APP`, `PUZZLE.APP`, `REVERSI.APP`, `README.TXT`, and `DOCS/NOTES.TXT`.
   - Adding any new `.app` or root file requires updating both `build.sh` and `mkdisk.py`.
