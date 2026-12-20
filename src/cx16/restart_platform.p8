;
; The restart record on the Commander X16: in golden RAM, below Vapor's
; handoff record ($07e0).  Its loader loads the program to $0801 and
; jumps to the address of the SYS in its first line: that needs nothing
; of BASIC's insides, which move from one ROM to the next.  A program
; that is BASIC itself cannot be started this way.  When the program
; returns, BASIC is started.
;
%import syslib

restart_platform {
    %option ignore_unused

    const uword RECORD = $0680
    const uword MAXIMUM = 352       ; bytes up to $07df, the fields behind the code too
    const ubyte NAME = 48           ; the longest file name, with its path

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
            return 8                ; the KERNAL has none: the SD card
        return @($ba)
    }

    asmsub unstop() {
        ; -- before a load: the KERNAL's LOAD gives up while its STOP flag
        ;    is set, and on this machine the flag stays set from the STOP
        ;    key going down until another key comes.  So another key is
        ;    put into the keyboard's queue, and the queue is emptied.
        %asm {{
            lda  #$20
            jsr  $fec3              ; kbdbuf_put
-           jsr  $ffe4              ; GETIN
            bne  -
            rts
        }}
    }

    asmsub enter() {
        %asm {{
            jmp  $0687              ; RECORD + restart.HEADER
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
_begin      .logical $0687
            jmp  _start
_device     .byte 8
_length     .byte 0
_name       .fill 48, 0
_start      sei
            cld
            ldx  #$ff
            txs
            lda  #4
            sta  $01                ; BASIC's ROM, as after RUN
            lda  #1
            sta  $00
            jsr  $ff8a              ; RESTOR: the KERNAL's vectors
            lda  #1
            sta  $9f26              ; VERA: the VSYNC interrupt only
            cli
            ldx  #<_name
            ldy  #>_name
            lda  _once
            beq  +
            ldx  #<(_once+1)
            ldy  #>(_once+1)
            pha
            stz  _once              ; once
            pla
            bne  ++
+           lda  _length
+           jsr  $ffbd              ; SETNAM
            lda  #1
            ldx  _device
            ldy  #0                 ; to the address in X and Y
            jsr  $ffba              ; SETLFS
            lda  #0
            ldx  #$01
            ldy  #$08
            jsr  $ffd5              ; LOAD
            bcs  _basic
            ; the first line: link (2), number (2), SYS, digits
            ldy  #4
            lda  $0801,y
            cmp  #$9e
            bne  _basic
            stz  _addr
            stz  _addr+1
-           iny
            lda  $0801,y
            cmp  #$20
            beq  -
_digit      lda  $0801,y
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
_basic      sec
            jmp  $ff47              ; enter_basic, a cold start
_call       jmp  (_addr)
_once
            .here
_end
_addr = $0687 + (_end - _begin) + 49
            ; !notreached!
        }}
    }
}
