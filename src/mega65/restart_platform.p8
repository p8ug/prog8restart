;
; The restart record on the MEGA65: at $1c00, in the memory below a
; program ($2001) that neither the KERNAL nor BASIC 65 uses ($1600 to
; $1eff; the socket library's stub for mega-ip is at $1e00), with Vapor's
; handoff record behind it ($1dc0).  Its loader loads the program to
; $2001 and jumps to the address of the SYS in its first line (which is
; BANK 0:SYS address), as the X16's does: nothing of BASIC 65's insides.
; A program that is BASIC itself cannot be started this way.  When the
; program returns, the machine is reset.
;
%import syslib

restart_platform {
    %option ignore_unused

    const uword RECORD = $1c00
    const uword MAXIMUM = 448       ; bytes up to $1dbf, the fields behind the code too
    const ubyte NAME = 16           ; the longest file name

    ; places in the loader (from the entry)
    const ubyte DEVICE = 3
    const ubyte LENGTH = 4
    const ubyte NAMEAT = 5

    sub record() -> ^^ubyte {
        return RECORD
    }

    sub device() -> ubyte {
        ; -- the device this program was loaded from
        if @($ba) < 8
            return 8                ; the KERNAL has none (a program sent with etherload): the first drive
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
            jmp  $1c07              ; RECORD + restart.HEADER
        }}
    }

    asmsub loader() -> uword @AY, ubyte @X {
        ; -- the loader as it must be at the record's entry, and its size.
        ;    Behind it in the record: the length (1) and the name (NAME)
        ;    of a program to load once in place of the record's own, and
        ;    the address it jumps to (2).
        %asm {{
            lda  #<_begin
            ldy  #>_begin
            ldx  #_end-_begin
            rts
_begin      .logical $1c07
            jmp  _start
_device     .byte 8
_length     .byte 0
_name       .fill 16, 0
_start      sei
            cld
            ldx  #$ff
            txs
            lda  #0
            tab                     ; the base page: 0
            tax
            tay
            ldz  #$83
            map                     ; all of it RAM, but for the KERNAL at $e000
            eom
            ldz  #0
            lda  #$35
            sta  $01                ; and the I/O at $d000
            lda  #$47
            sta  $d02f
            lda  #$53
            sta  $d02f              ; the MEGA65's own I/O
            jsr  $ff84              ; IOINIT
            jsr  $ff8a              ; RESTOR: the KERNAL's vectors
            jsr  $ff81              ; CINT: the screen
            cli
            lda  #0
            tax
            jsr  $ff6b              ; SETBNK: the program and its name in bank 0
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
+           pha
            lda  #0
            sta  $bd
            sta  $be                ; the name's bank, which SETNAM leaves as it is
            pla
            jsr  $ffbd              ; SETNAM
            lda  #1
            ldx  _device
            ldy  #0                 ; to the address in X and Y
            jsr  $ffba              ; SETLFS
            lda  #0
            ldx  #$01
            ldy  #$20
            jsr  $ffd5              ; LOAD
            bcs  _reset
            ; the first line: link (2), number (2), then up to its SYS
            ldy  #3
-           iny
            lda  $2001,y
            beq  _reset
            cmp  #$9e
            bne  -
            lda  #0
            sta  _addr
            sta  _addr+1
-           iny
            lda  $2001,y
            cmp  #$20
            beq  -
_digit      lda  $2001,y
            sec
            sbc  #$30
            cmp  #10
            bcs  _run
            pha
            asl  _addr
            rol  _addr+1            ; times 2
            lda  _addr
            ldx  _addr+1
            asl  _addr
            rol  _addr+1
            asl  _addr
            rol  _addr+1            ; times 8
            clc
            adc  _addr
            sta  _addr
            txa
            adc  _addr+1
            sta  _addr+1            ; times 10
            pla
            clc
            adc  _addr
            sta  _addr
            bcc  +
            inc  _addr+1
+           iny
            bne  _digit
_run        jsr  _call
_reset      sei
            jmp  ($fffc)            ; the machine's reset: BASIC
_call       jmp  (_addr)
_once
            .here
_end
_addr = $1c07 + (_end - _begin) + 17
            ; !notreached!
        }}
    }
}
