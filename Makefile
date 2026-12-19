IVERILOG = iverilog
VVP      = vvp
GTKWAVE  = gtkwave
SIM_BIN  = sim.vvp
VCD_FILE = fifo_tb.vcd
SRCS     = rtl/sync_fifo.v tb/fifo_tb.v
.PHONY: sim wave clean
sim:
	$(IVERILOG) -g2012 -Wall -o $(SIM_BIN) $(SRCS)
	$(VVP) $(SIM_BIN)
wave:
	$(GTKWAVE) $(VCD_FILE) &
clean:
	rm -f $(SIM_BIN) $(VCD_FILE)
