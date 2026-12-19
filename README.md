# sync_fifo_project
Parameterized synchronous FIFO in Verilog (DATA_WIDTH=8, DEPTH=16) with 1-cycle registered read, full/empty flags and overflow/underflow protection. Self-checking Icarus Verilog testbench with 6 tests: reset, FIFO order, full/overflow, empty/underflow, simultaneous read+write and 200-cycle randomized stress vs golden model. Run: make sim. Verified.
