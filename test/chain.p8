;
; restart's test, as two programs from one source: "rta" is the launcher,
; "rtb" the program it starts.  rta installs the record and launches rtb;
; rtb goes back; rta, started the second time, says so and stops.
; (MARK counts rta's starts in a byte that a restart leaves alone.)
;
; Names of three characters, not one: a 1581 that has listed its directory
; with "$:*" (JiffyDOS's F1) answers the next load of a one character name
; with the wrong file.  See the README.
;
%zeropage basicsafe
%import textio
%import restart
%import chain_config

main {
    sub start() {
        if chain.LAUNCHER {
            if @(chain.MARK) == $a5 {
                @(chain.MARK) = 0
                txt.print("back in the launcher\n")
                if restart.check()
                    txt.print("the record is still there!\n")
                else
                    txt.print("no record: ok\n")
                chain.finish()
                return
            }
            @(chain.MARK) = $a5
            txt.print("the launcher\n")
            if not restart.install("rta", restart_platform.device()) {
                txt.print("install failed\n")
                return
            }
            void restart.launch("rtb")
            txt.print("launch failed\n")
        } else {
            txt.print("the game\n")
            if not restart.check()
                txt.print("no record!\n")
            restart.go()
            txt.print("go came back\n")
        }
    }
}
