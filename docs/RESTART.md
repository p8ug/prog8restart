# The restart record, version 1 (draft)

A launcher (a lobby client, a menu) loads a program over itself.  When
that program ends, the launcher should be back.  The launcher leaves a
block of memory with a small loader in it; a program that ends looks for
the block and, if it is there, jumps into it.

The program that ends knows nothing about how the launcher is loaded.  It
checks the block and jumps: about 40 bytes in assembler, about 270 as the
Prog8 library has it.  The loader is the launcher's: a new way to load,
or a fault in the loader, is a change to the launcher alone, and no
program that was built before needs to be built again.

Any two programs can use it.  It was made for Vapor (a game server for
retro computers), whose client library uses it to go from a game back to
the lobby client; nothing in the record is about that.

## The record

At an address that this document fixes for each machine.

| Offset | Bytes | |
|---|---|---|
| 0 | 4 | `STRT` in ASCII ($53 $54 $52 $54) |
| 4 | 1 | the layout's version: 1 |
| 5 | 1 | n: the number of bytes of code, 1 to what the machine's block holds |
| 6 | 1 | the check byte |
| 7 | n | the code.  The entry is its first byte |

The check byte: start with 0; for each byte of the record but the check
byte itself (offsets 0 to 5, then the n bytes of code), rotate the check
left by one bit (bit 7 into bit 0) and exclusive-or the byte in.

| Machine | The record | The entry | Most code | Where |
|---|---|---|---|---|
| C64 | `$0349`-`$03e7` | `$0350` | 152 | the cassette buffer, between the socket library's record of open sockets (`$033c`, 13 bytes) and Vapor's handoff record (`$03e8`, 20 bytes) |
| Commander X16 | `$0680`-`$07df` | `$0687` | 255 | golden RAM, below Vapor's handoff record (`$07e0`, 20 bytes) |
| MEGA65 | `$1c00`-`$1dbf` | `$1c07` | 255 | the memory below a program that neither the KERNAL nor BASIC 65 uses (`$1600`-`$1eff`), below Vapor's handoff record (`$1dc0`, 20 bytes) and the socket library's stub for mega-ip (`$1e00`) |

The code may use the rest of the block behind its n bytes for what it
changes while it runs (those bytes are not in the check).

## A program that ends

1. Closes its files and connections, and whatever else it must: none of
   its code runs afterwards.
2. Looks at the record: the signature, the version, n in range, the check
   byte.  Not all right: it ends as it always did.
3. Clears the record's first byte, so that a loader that fails ends in
   BASIC and not in itself again.
4. Jumps to the entry (`JMP`, not `JSR`: it does not return).

It may do so in any state of the machine: the loader does not rely on
the stack, the interrupt flag, the decimal flag, the memory configuration
or the interrupt vectors.  It does rely on the KERNAL's own memory (pages
0 to 3 as far as the KERNAL uses them) and on the ROMs being there.

## A launcher

Writes the record with its loader, the first byte last, and then loads
the program.  When it is started again it finds no record (step 3) and
writes it again.

A loader should bring the machine to where a program that is started
from BASIC expects it: the stack empty, interrupts on and at the KERNAL's,
the ROMs in.  What it loads and how is its own business: the name and the
device are part of the code.

The same loader can be the launcher's way to start the program in the
first place: the launcher jumps to the entry without step 3, having told
its loader what to load this once.  How it tells it is between the
launcher and its loader (the library below uses the bytes behind the
code).

## The library's loaders

The loaders of this repository's library (`src/`, see the
[README](../README.md)):

- **C64**: sets the machine up as BASIC's cold start does, but without
  the KERNAL's memory test (which would clear the record): the processor
  port, `IOINIT`, `RESTOR`, `CINT`, the limits of BASIC's memory, BASIC's
  vectors and zero page, `NEW`.  Then it loads the file as `LOAD"name",dev`
  does and runs it as `RUN` does.  The screen is cleared and stays
  empty while the file loads (BASIC's start message is not printed: in
  the middle of a session it looks like a crash).
- **Commander X16**: `RESTOR`, the BASIC ROM and RAM bank 1 in, VERA's
  VSYNC interrupt only; loads the file to `$0801` and jumps to the address
  of the `SYS` in its first line.  So it needs no address inside BASIC,
  which differ between ROM versions; a program that is BASIC itself
  cannot be started.  When the program returns, BASIC is started.

- **MEGA65**: the memory map with only the KERNAL in, the MEGA65's own
  I/O, `IOINIT`, `RESTOR`, `CINT`; loads the file to `$2001` in bank 0 and
  jumps to the address of the `SYS` in its first line (a Prog8 program's
  is `BANK 0:SYS address`), as the X16's does.  When the program
  returns, the machine is reset.

No loader changes the directory.  A launcher that keeps its programs
in directories changes into the program's directory itself before it
starts the program, and gives its loader its own name from the root
(`//:name`); see the README, "Directories".

## Open points

- The C64's loader has run in VICE with a 1541, and on a C64 Ultimate
  from its SoftIEC drive and from its emulated 1581 with JiffyDOS (the
  KERNAL and the drive's ROM); not with another fast loader or a
  cartridge.  The X16's has run in x16emu with the host file system and on
  an X16 from its SD card, with the program in a directory.
- The C64's KERNAL clears the cassette buffer at a reset, so the record
  does not outlive one.  What else uses that buffer (a datasette, some
  cartridges) is not looked into.
- The X16's loader does not reset the screen mode or the character set;
  the program that is loaded is trusted to set what it needs.
- The MEGA65's loader has run in Xemu from a D81 image only: not on a
  machine.
- No C128 loader.
