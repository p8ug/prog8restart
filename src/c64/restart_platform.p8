;
; The restart record on the C64: in the cassette buffer, between the
; socket library's record ($033c, 13 bytes) and Vapor's handoff record
; ($03e8).  Its loader brings the machine back to what BASIC has after a
; reset (but for the memory test, which would clear the record), loads
; the program as LOAD"name",device does, and runs it.
;
%import syslib

restart_platform {
    %option ignore_unused

    const uword RECORD = $0349
    const uword MAXIMUM = 159       ; bytes up to $03e7, the "other program" field too
    const ubyte NAME = 16           ; the longest file name

    ; places in the loader (from the entry)
    const ubyte DEVICE = 3
    const ubyte LENGTH = 4
    const ubyte NAMEAT = 5

    sub record() -> ^^ubyte {
        return RECORD
    }

    sub device() -> ubyte {
        ; -- the device this program was loaded from; 8 when the KERNAL
        ;    has none (a program that was put into memory)
        if @($ba) < 8
            return 8
        return @($ba)
    }

    asmsub unstop() {
        ; -- before a load: the KERNAL's LOAD gives up while the STOP key
        ;    is down, so until it is let go
        %asm {{
-           jsr  $ffe1              ; STOP
            beq  -
            rts
        }}
    }

    asmsub enter() {
        %asm {{
            jmp  $0350              ; RECORD + restart.HEADER
        }}
    }

    asmsub loader() -> uword @AY, ubyte @X {
        ; -- the loader as it must be at the record's entry, and its size.
        ;    Behind it in the record: the length (1) and the name (NAME)
        ;    of a program to load once in place of the record's own.
        %asm {{
            lda  #<_begin
            ldy  #>_begin
            ldx  #_end-_begin
            rts
_begin      .logical $0350
            jmp  _start
_device     .byte 8
_length     .byte 0
_name       .fill 16, 0
_start      sei
            cld
            ldx  #$ff
            txs
            lda  #$37
            sta  $01                ; BASIC and KERNAL
            lda  #$2f
            sta  $00
            jsr  $ff84              ; IOINIT: CIAs, SID
            jsr  $ff8a              ; RESTOR: the KERNAL's vectors
            jsr  $ff81              ; CINT: the screen
            ldx  #$00
            ldy  #$a0
            clc
            jsr  $ff99              ; MEMTOP: $a000
            ldx  #$00
            ldy  #$08
            clc
            jsr  $ff9c              ; MEMBOT: $0800
            cli
            jsr  $e453              ; BASIC's vectors
            jsr  $e3bf              ; BASIC's zero page
            jsr  $a644              ; NEW (what $e422 ends in, without its start message)
            ldx  #<_name
            ldy  #>_name
            lda  _once
            beq  +
            ldx  #<(_once+1)
            ldy  #>(_once+1)
            pha
            lda  #0
            sta  _once              ; once
            pla
            bne  ++
+           lda  _length
+           jsr  $ffbd              ; SETNAM
            lda  #1
            ldx  _device
            ldy  #0                 ; to the start of BASIC
            jsr  $ffba              ; SETLFS
            lda  #0
            ldx  $2b
            ldy  $2c
            jsr  $ffd5              ; LOAD
            bcs  _failed
            stx  $2d
            sty  $2e
            jsr  $a659              ; CLR
            jsr  $a533              ; link the lines
            jmp  $a7ae              ; RUN
_failed     jmp  ($a002)            ; BASIC's warm start
_once
            .here
_end
            ; !notreached!
        }}
    }
}
