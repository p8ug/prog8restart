;
; restart: the restart record (docs/RESTART.md).  A launcher leaves a
; small block of memory with a loader in it; a program that ends looks
; for it and jumps there, and the launcher is loaded and run again.
;
; A program that ends:
;
;     restart.go()          ; does not come back if there is a record
;     return                ; started by hand: the usual way out
;
; A launcher:
;
;     restart.install("launcher", restart_platform.device())
;     restart.launch("game")        ; load and run it; the record stays
;
; The record: "STRT", a version, the number of bytes of code, a check
; byte, the code.  The program that ends knows nothing of the code: how a
; program is loaded is the launcher's business, and a fault in it is
; mended in the launcher alone.
;
; The target's restart_platform.p8 has the record's place and the loader.
;

%import restart_platform

restart {
    %option ignore_unused

    const ubyte VERSION = 1
    const ubyte HEADER = 7          ; the code starts here: the entry

    sub checkbyte(^^ubyte rec) -> ubyte {
        ; -- over the record without its check byte (offset 6); rec[5] is not 0
        ubyte check = 0
        ubyte i
        for i in 0 to 5 {
            check = (check << 1) | (check >> 7)
            check ^= rec[i]
        }
        ^^ubyte code = rec + HEADER
        for i in 0 to rec[5] - 1 {
            check = (check << 1) | (check >> 7)
            check ^= code[i]
        }
        return check
    }

    sub check() -> bool {
        ; -- is there a record?
        ^^ubyte rec = restart_platform.record()
        if rec[0] != $53 or rec[1] != $54 or rec[2] != $52 or rec[3] != $54 or rec[4] != VERSION
            return false
        uword size = rec[5]
        if size == 0 or size + HEADER > restart_platform.MAXIMUM
            return false
        return checkbyte(rec) == rec[6]
    }

    sub go() {
        ; -- start the launcher again.  Comes back only when there is no
        ;    record.  Close files and sockets first: nothing of this
        ;    program runs afterwards (no defer either).
        if check() {
            ^^ubyte rec = restart_platform.record()
            rec[0] = 0              ; a load that fails ends in BASIC, not here again
            ; a program often ends by the STOP key, and the KERNAL's LOAD
            ; gives up when it finds that key down
            restart_platform.unstop()
            restart_platform.enter()
        }
    }

    sub clear() {
        ; -- no restart: the next program that ends just ends
        ^^ubyte rec = restart_platform.record()
        if rec[0] == $53 and rec[1] == $54 and rec[2] == $52 and rec[3] == $54
            rec[0] = 0
    }

    ; ---- for a launcher ----

    sub install(str name, ubyte device) -> bool {
        ; -- write the record: its loader loads and runs the program of
        ;    this name from this device.  False: the name is too long.
        ^^ubyte rec = restart_platform.record()
        ^^ubyte code
        ubyte size
        code, size = restart_platform.loader()
        ubyte length = 0
        while name[length] != 0
            length++
        if length == 0 or length > restart_platform.NAME
            return false
        ubyte i
        rec[0] = 0
        for i in 0 to size - 1
            rec[HEADER + i] = code[i]
        rec[HEADER + restart_platform.DEVICE] = device
        rec[HEADER + restart_platform.LENGTH] = length
        for i in 0 to length - 1
            rec[HEADER + restart_platform.NAMEAT + i] = name[i]
        rec[HEADER + size] = 0      ; no other program to load first
        rec[1] = $54
        rec[2] = $52
        rec[3] = $54
        rec[4] = VERSION
        rec[5] = size
        rec[0] = $53
        rec[6] = checkbyte(rec)
        return true
    }

    sub launch(str name) -> bool {
        ; -- load and run another program with the record's loader; the
        ;    record stays, for that program's way back.  Comes back, with
        ;    false, only when there is no record or the name is too long.
        if not check()
            return false
        ^^ubyte rec = restart_platform.record()
        ^^ubyte once = rec + HEADER + rec[5]    ; behind the code: not in the check
        ubyte length = 0
        while name[length] != 0
            length++
        if length == 0 or length > restart_platform.NAME
            return false
        ubyte i
        for i in 0 to length - 1
            once[1 + i] = name[i]
        once[0] = length
        restart_platform.enter()
        return false
    }
}
