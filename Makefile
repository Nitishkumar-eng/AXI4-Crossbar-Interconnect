IVERILOG ?= iverilog
VVP ?= vvp
.PHONY: check measure sim formal synth clean
check: measure
	diff -u reports/results.txt build/results.txt
	diff -u reports/events.txt build/events.txt
	diff -u reports/wave.svg build/wave.svg

measure: sim synth formal
	cat build/sim.log build/cells.txt build/proofs.txt >build/results.txt
	cat build/results.txt

sim:
	mkdir -p build
	$(IVERILOG) -g2012 -s bridge -o build/sim rtl/*.sv tb/bridge.sv
	VVP="$(VVP)" python3 -B tb/check.py >build/sim.log
	python3 tb/wave.py

synth:
	mkdir -p build
	yosys -ql build/synth.log -p 'read_verilog -sv rtl/*.sv; synth -top axi_crossbar -flatten -noabc; check -assert; stat'
	awk '/Number of cells:/ {n=$$NF} END {if(!n)exit 1; print "Yosys generic cells including scope metadata =",n}' build/synth.log >build/cells.txt

formal:
	mkdir -p build
	yosys -ql build/formal.log tb/formal.ys
	test "$$(grep -c 'SAT proof finished - no model found: SUCCESS' build/formal.log)" = 2
	echo 'PASS bounded safety checks on write and read planes' >build/proofs.txt

clean:
	rm -rf build
