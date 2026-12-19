#
# restart: the restart record in Prog8, and its test (test/chain.p8: one
# source, built as the launcher "rta" and as the program "rtb" it starts).
#
#   make            both, for the C64 and the X16
#   make check      with p8c and prog8c
#   make test-cx16  in x16emu, without a window
#   make test-c64   in VICE
#   make test-mega65   in Xemu (xmega65), from a D81 image
#   make test-cx16-dir   test/chaindir.p8 in x16emu: the program in a directory
#

PCC      = p8c
PCCCHECK = prog8c
SRCS     = $(wildcard src/*.p8 src/*/*.p8 test/*.p8)
PROGS    = build/c64/rta.prg build/c64/rtb.prg build/cx16/rta.prg build/cx16/rtb.prg

# where the launcher keeps count of its starts, and how the test ends
MARK_c64  = $$c000
MARK_cx16 = $$0400
END_c64   =
END_cx16  = sys.poweroff_system()

.PHONY: all check test-cx16 test-cx16-dir test-c64 test-mega65 clean
.SECONDARY:

all: $(PROGS)

build/%/gen/rta/chain_config.p8 build/%/gen/rtb/chain_config.p8: Makefile
	mkdir -p build/$*/gen/rta build/$*/gen/rtb
	printf 'chain {\n    %%option ignore_unused\n    const bool LAUNCHER = true\n    const uword MARK = %s\n    sub finish() {\n        %s\n    }\n}\n' '$(MARK_$*)' '$(END_$*)' > build/$*/gen/rta/chain_config.p8
	printf 'chain {\n    %%option ignore_unused\n    const bool LAUNCHER = false\n    const uword MARK = %s\n    sub finish() {\n        %s\n    }\n}\n' '$(MARK_$*)' '$(END_$*)' > build/$*/gen/rtb/chain_config.p8

build/c64/%.prg: $(SRCS) build/c64/gen/%/chain_config.p8
	$(PCC) -target c64 -asmlist -srcdirs "build/c64/gen/$*:src:src/c64" -o $@ test/chain.p8

build/cx16/%.prg: $(SRCS) build/cx16/gen/%/chain_config.p8
	$(PCC) -target cx16 -asmlist -srcdirs "build/cx16/gen/$*:src:src/cx16" -o $@ test/chain.p8

build/cx16/dir/%.prg: $(SRCS) build/cx16/gen/%/chain_config.p8
	mkdir -p build/cx16/dir
	$(PCC) -target cx16 -srcdirs "build/cx16/gen/$*:src:src/cx16" -o $@ test/chaindir.p8

check: build/c64/gen/rta/chain_config.p8 build/cx16/gen/rta/chain_config.p8
	$(PCC) -check -target c64 -srcdirs "build/c64/gen/rta:src:src/c64" test/chain.p8
	$(PCC) -check -target cx16 -srcdirs "build/cx16/gen/rta:src:src/cx16" test/chain.p8
	$(PCCCHECK) -check -target c64 -srcdirs "build/c64/gen/rta:src:src/c64" test/chain.p8
	$(PCCCHECK) -check -target cx16 -srcdirs "build/cx16/gen/rta:src:src/cx16" test/chain.p8

# x16emu's host file system has the programs under the names they are loaded by
test-cx16: build/cx16/rta.prg build/cx16/rtb.prg
	mkdir -p build/cx16/fs
	cp build/cx16/rta.prg build/cx16/fs/rta
	cp build/cx16/rtb.prg build/cx16/fs/rtb
	cd build/cx16/fs && x16emu -testbench -zeroram -fsroot . -prg ../rta.prg -run -echo iso | tr -d '\000' > ../out.txt
	@grep -a "THE GAME" build/cx16/out.txt
	@grep -a "NO RECORD: OK" build/cx16/out.txt && echo "restart on the X16: ok"

# the launcher in the root, the program in the directory rtd
test-cx16-dir: build/cx16/dir/rta.prg build/cx16/dir/rtb.prg
	mkdir -p build/cx16/fsdir/rtd
	cp build/cx16/dir/rta.prg build/cx16/fsdir/rta
	cp build/cx16/dir/rtb.prg build/cx16/fsdir/rtd/rtb
	cd build/cx16/fsdir && x16emu -testbench -zeroram -fsroot . -prg ../dir/rta.prg -run -echo iso | tr -d '\000' > ../outdir.txt
	@grep -a "IN ITS DIRECTORY: OK" build/cx16/outdir.txt
	@grep -a "NO RECORD: OK" build/cx16/outdir.txt && echo "restart with a directory on the X16: ok"

# The MEGA65 in Xemu, without a window: the launcher, back in itself, writes
# a file "rtres" to the disk ("OK", or "O!" when the record was still
# there) and returns; its loader then resets the machine, and Xemu ends at
# READY.  The file is read from the image.
build/mega65/gen/rta/chain_config.p8 build/mega65/gen/rtb/chain_config.p8: Makefile
	mkdir -p build/mega65/gen/rta build/mega65/gen/rtb
	printf '%%import diskio\nchain {\n    %%option ignore_unused\n    const bool LAUNCHER = true\n    const uword MARK = $$1bf0\n    sub finish() {\n        ubyte[2] r\n        r[0] = $$4f\n        r[1] = $$4b\n        if restart.check()\n            r[1] = $$21\n        void diskio.save("rtres", &r, 2)\n    }\n}\n' > build/mega65/gen/rta/chain_config.p8
	printf 'chain {\n    %%option ignore_unused\n    const bool LAUNCHER = false\n    const uword MARK = $$1bf0\n    sub finish() {\n    }\n}\n' > build/mega65/gen/rtb/chain_config.p8

build/mega65/%.prg: $(SRCS) build/mega65/gen/%/chain_config.p8
	$(PCC) -target mega65 -asmlist -srcdirs "build/mega65/gen/$*:src:src/mega65" -o $@ test/chain.p8

test-mega65: build/mega65/rta.prg build/mega65/rtb.prg
	rm -f build/mega65/chain.d81 build/mega65/rtres
	c1541 -format "chain,01" d81 build/mega65/chain.d81 -write build/mega65/rta.prg rta -write build/mega65/rtb.prg rtb > /dev/null
	cd build/mega65 && xmega65 -headless -besure -sleepless -8 chain.d81 -prg rta.prg -prgmode 65 -prgexit > xemu.log 2>&1
	c1541 build/mega65/chain.d81 -read rtres build/mega65/rtres > /dev/null 2>&1
	@tail -c 2 build/mega65/rtres | grep -q OK && echo "restart on the MEGA65: ok"

# VICE has no mode without a window: its monitor is asked for the screen after 25 seconds
test-c64: build/c64/rta.prg build/c64/rtb.prg
	rm -f build/c64/chain.d64
	c1541 -format "chain,01" d64 build/c64/chain.d64 -write build/c64/rta.prg rta -write build/c64/rtb.prg rtb > /dev/null
	x64sc -default -warp +sound -remotemonitor -remotemonitoraddress 127.0.0.1:6510 -8 build/c64/chain.d64 -autostart build/c64/rta.prg > /dev/null 2>&1 & \
	  vice=$$!; sleep 25; (printf 'sc\n'; sleep 2) | nc 127.0.0.1 6510 > build/c64/out.txt; kill $$vice
	@grep "no record: ok" build/c64/out.txt && echo "restart on the C64: ok"

clean:
	rm -rf build
