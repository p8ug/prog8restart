;
; restart's test with a directory: the launcher "rta" in the root, the
; program "rtb" in the directory "rtd".  The loader knows nothing of
; directories: the launcher changes into the program's directory before
; it launches it by its bare name, and the record has the launcher's name
; from the root ("//:rta"), which a drive takes from any directory (and a
; 1541, which has none, takes as "rta").
;
; Built from the same chain_config as test/chain.p8.
;
%zeropage basicsafe
%import textio
%import diskio
%import restart
%import chain_config

main {
    sub start() {
        ; before any other use of the disk, which changes what the KERNAL has
        diskio.drivenumber = restart_platform.device()
        if chain.LAUNCHER {
            if @(chain.MARK) == $a5 {
                @(chain.MARK) = 0
                txt.print("back in the launcher\n")
                if restart.check()
                    txt.print("the record is still there!\n")
                else
                    txt.print("no record: ok\n")
                if @(chain.MARK + 1) == 1
                    txt.print("the game was in its directory: ok\n")
                diskio.send_command("cd//")     ; the launcher is started in the program's directory
                chain.finish()
                return
            }
            @(chain.MARK) = $a5
            @(chain.MARK + 1) = 0
            txt.print("the launcher\n")
            diskio.send_command("cd:rtd")
            if not restart.install("//:rta", diskio.drivenumber) {
                txt.print("install failed\n")
                return
            }
            void restart.launch("rtb")
            txt.print("launch failed\n")
        } else {
            txt.print("the game\n")
            if not restart.check()
                txt.print("no record!\n")
            if diskio.f_open("rtb") {           ; its own file, by its bare name
                diskio.f_close()
                @(chain.MARK + 1) = 1
            }
            restart.go()
            txt.print("go came back\n")
        }
    }
}
