# restart: return to the program that launched this one

The [restart record](docs/RESTART.md) in Prog8, a p8lib package
(`restart`) for the C64 and the Commander X16.  A launcher leaves a small
loader in memory; a program that ends jumps to it, and the launcher is
loaded and run again.

## Adding it to a project

In the program's `p8lib.toml`:

```toml
[dependencies]
restart = "p8ug/prog8restart"
```

Then `p8lib install`, and `p8lib srcdirs -target c64 -own` gives the
directories for the compiler's `-srcdirs`.  By hand: this repository's
`src` and the target's directory (`src/c64` or `src/cx16`).

## A program that ends

```prog8
%import restart

    ...
    socket.close_all()      ; and files: nothing of the program runs after go()
    restart.go()            ; does not come back if a launcher left a record
    return                  ; started by hand: the usual end
```

That costs about 270 bytes in a Prog8 program on the C64 (the check and
the jump, as the compiler writes them); none of the loader.

## A launcher

```prog8
    if restart.install("lobby", restart_platform.device())   ; this program's own name
        void restart.launch("game")                          ; load and run it
    ; here: no record could be written, or the name is too long
```

`install()` writes the record, whose loader loads this launcher;
`launch()` uses the same loader once for another program, and the record
stays for that program's way back.  A launcher that is started again
finds no record (`go()` takes it away), and installs it again.

| Subroutine | |
|---|---|
| `check() -> bool` | Is there a record? |
| `go()` | Clear the record's first byte and jump to its loader.  Returns only when there is no record |
| `clear()` | Take the record away |
| `install(name, device) -> bool` | Write the record: its loader loads `name` from `device`.  False: the name is empty or too long (16 characters on the C64, 48 on the X16) |
| `launch(name) -> bool` | Load and run `name` with the record's loader.  Returns, with false, only when there is no record or the name is too long |
| `restart_platform.device()` | The device this program was loaded from (8 when the KERNAL has none) |

A file name is as the program has it (PETSCII, or ISO for a program
built so); on the X16 it may have a path.

## What the loaders do

See [RESTART.md](docs/RESTART.md), "The library's loaders".  The X16's
starts a program at the `SYS` of its first line, so it cannot start a
program written in BASIC.

## Trying it

```
make            # test/chain.p8 as a launcher (rta) and a program (rtb), for both machines
make test-cx16  # in x16emu, without a window: rta starts rtb, rtb goes back, rta says so
make test-c64   # the same in VICE (a window opens for half a minute)
```

Both pass.  On hardware the C64's loader has run on a C64 Ultimate: from
its SoftIEC drive, and from its emulated 1581 with JiffyDOS in the C64 and
in the drive.  The X16's has run in x16emu only.

## File names of one character and the 1581

Give a launcher and its programs names of two characters or more.  A 1581
that has listed its directory with a pattern after a colon answers the
next load of a one character name wrongly:

```
LOAD"$:*",8
LOAD"A",8           the first file of the disk is loaded, not "a"
```

After `LOAD"$:NK*",8` the same `LOAD"A",8` gives `?FILE NOT FOUND`.  A
second try loads the right file, and so does a directory without the
colon (`LOAD"$",8`).  JiffyDOS's F1 lists the directory with `$:*`, so
there it is one key away.

This is the drive, not this library: seen on a C64 Ultimate's 1581 with
JiffyDOS's drive ROM and with the stock one, and in VICE with a stock
KERNAL.  Names of two characters and more load correctly in the cases
tried.  Why is not known.

## Other targets

A new target needs a `src/<target>/restart_platform.p8` of its own: the
record's address and size (`RECORD`, `MAXIMUM`, `record()`), the longest
name (`NAME`), the loader and the places of the device, the name's length
and the name in it (`loader()`, `DEVICE`, `LENGTH`, `NAMEAT`), `device()`
and `enter()`.  `src/c64/restart_platform.p8` is the one to start from.
The target also goes into `p8lib.toml`, under `[targets]`.
