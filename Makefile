# Makefile for HDL-Based 4-Floor Lift Controller
# Supports multiple simulators: Icarus Verilog, ModelSim, Vivado

# Project directories
SRC_DIR = src
TB_DIR = tb
SIM_DIR = sim

# Source files
SRC_FILES = $(SRC_DIR)/lift_controller.v
TB_FILES = $(TB_DIR)/lift_controller_tb.v

# Simulation output
SIM_OUTPUT = $(SIM_DIR)/lift_sim
VCD_OUTPUT = $(SIM_DIR)/lift_controller_tb.vcd

# Default target
.PHONY: all
all: iverilog

# ============================================================================
# Icarus Verilog targets
# ============================================================================
.PHONY: iverilog
iverilog: $(SIM_DIR)
	@echo "Compiling with Icarus Verilog..."
	cd $(SIM_DIR) && iverilog -o lift_sim.vvp -s lift_controller_tb \
		../$(TB_FILES) ../$(SRC_FILES)
	@echo "Running simulation..."
	cd $(SIM_DIR) && vvp lift_sim.vvp
	@echo "Simulation complete! VCD file: $(VCD_OUTPUT)"

.PHONY: wave
wave: iverilog
	@echo "Opening waveform viewer..."
	cd $(SIM_DIR) && gtkwave lift_controller_tb.vcd &

# ============================================================================
# ModelSim targets
# ============================================================================
.PHONY: modelsim
modelsim: $(SIM_DIR)
	@echo "Compiling with ModelSim..."
	cd $(SIM_DIR) && vlib work
	cd $(SIM_DIR) && vlog ../$(SRC_FILES) ../$(TB_FILES)
	@echo "Running simulation..."
	cd $(SIM_DIR) && vsim -c lift_controller_tb -do "run -all; quit"
	@echo "Simulation complete!"

.PHONY: modelsim-gui
modelsim-gui: $(SIM_DIR)
	@echo "Launching ModelSim GUI..."
	cd $(SIM_DIR) && vlib work
	cd $(SIM_DIR) && vlog ../$(SRC_FILES) ../$(TB_FILES)
	cd $(SIM_DIR) && vsim -gui lift_controller_tb -do "add wave *; run -all"

# ============================================================================
# Vivado targets
# ============================================================================
.PHONY: vivado
vivado: $(SIM_DIR)
	@echo "Running Vivado simulation..."
	@echo "create_project lift_sim $(SIM_DIR)/vivado_project -part xc7a35tcpg236-1 -force" > $(SIM_DIR)/vivado_sim.tcl
	@echo "add_files {$(SRC_FILES)}" >> $(SIM_DIR)/vivado_sim.tcl
	@echo "add_files -fileset sim_1 {$(TB_FILES)}" >> $(SIM_DIR)/vivado_sim.tcl
	@echo "set_property top lift_controller_tb [get_filesets sim_1]" >> $(SIM_DIR)/vivado_sim.tcl
	@echo "launch_simulation" >> $(SIM_DIR)/vivado_sim.tcl
	@echo "run all" >> $(SIM_DIR)/vivado_sim.tcl
	cd $(SIM_DIR) && vivado -mode batch -source vivado_sim.tcl
	@echo "Simulation complete!"

# ============================================================================
# Utility targets
# ============================================================================
.PHONY: clean
clean:
	@echo "Cleaning build artifacts..."
	rm -rf $(SIM_DIR)/*.vcd
	rm -rf $(SIM_DIR)/*.vvp
	rm -rf $(SIM_DIR)/*.wlf
	rm -rf $(SIM_DIR)/work
	rm -rf $(SIM_DIR)/transcript
	rm -rf $(SIM_DIR)/vivado_project
	rm -rf $(SIM_DIR)/*.tcl
	rm -rf $(SIM_DIR)/*.log
	rm -rf $(SIM_DIR)/*.jou
	rm -rf $(SIM_DIR)/*.pb
	@echo "Clean complete!"

.PHONY: help
help:
	@echo "HDL-Based 4-Floor Lift Controller - Makefile"
	@echo ""
	@echo "Available targets:"
	@echo "  make iverilog      - Compile and simulate with Icarus Verilog (default)"
	@echo "  make wave          - Run simulation and open waveform viewer (GTKWave)"
	@echo "  make modelsim      - Compile and simulate with ModelSim (CLI)"
	@echo "  make modelsim-gui  - Compile and simulate with ModelSim (GUI)"
	@echo "  make vivado        - Compile and simulate with Vivado"
	@echo "  make clean         - Remove all build artifacts"
	@echo "  make help          - Show this help message"
	@echo ""
	@echo "Examples:"
	@echo "  make               # Run default simulation (Icarus Verilog)"
	@echo "  make wave          # Run simulation and view waveforms"
	@echo "  make modelsim-gui  # Run ModelSim with GUI"
	@echo ""

# Create sim directory if it doesn't exist
$(SIM_DIR):
	mkdir -p $(SIM_DIR)
