# ============================================================================
# PowerShell Simulation Script for Lift Controller
# Supports Icarus Verilog, ModelSim, and Vivado
# ============================================================================

param(
    [Parameter(Position=0)]
    [ValidateSet("iverilog", "modelsim", "vivado")]
    [string]$Simulator = "iverilog",
    
    [Parameter()]
    [switch]$ViewWaveform,
    
    [Parameter()]
    [switch]$Clean
)

# Color output functions
function Write-Success {
    param([string]$Message)
    Write-Host $Message -ForegroundColor Green
}

function Write-Info {
    param([string]$Message)
    Write-Host $Message -ForegroundColor Cyan
}

function Write-Warning {
    param([string]$Message)
    Write-Host $Message -ForegroundColor Yellow
}

function Write-Error-Custom {
    param([string]$Message)
    Write-Host $Message -ForegroundColor Red
}

# Project paths
$ProjectRoot = $PSScriptRoot | Split-Path
$SrcDir = Join-Path $ProjectRoot "src"
$TbDir = Join-Path $ProjectRoot "tb"
$SimDir = Join-Path $ProjectRoot "sim"

# Create sim directory if it doesn't exist
if (-not (Test-Path $SimDir)) {
    New-Item -ItemType Directory -Path $SimDir | Out-Null
}

Set-Location $SimDir

# Clean build artifacts
if ($Clean) {
    Write-Info "Cleaning build artifacts..."
    Remove-Item -Path "*.vcd" -ErrorAction SilentlyContinue
    Remove-Item -Path "*.vvp" -ErrorAction SilentlyContinue
    Remove-Item -Path "work" -Recurse -ErrorAction SilentlyContinue
    Remove-Item -Path "transcript" -ErrorAction SilentlyContinue
    Remove-Item -Path "vsim.wlf" -ErrorAction SilentlyContinue
    Remove-Item -Path "*.log" -ErrorAction SilentlyContinue
    Write-Success "Clean complete!"
    exit 0
}

Write-Host ""
Write-Host "========================================================================" -ForegroundColor Magenta
Write-Host "  HDL-Based 4-Floor Lift Controller - Simulation" -ForegroundColor Magenta
Write-Host "  Simulator: $Simulator" -ForegroundColor Magenta
Write-Host "========================================================================" -ForegroundColor Magenta
Write-Host ""

# ============================================================================
# Icarus Verilog Simulation
# ============================================================================
if ($Simulator -eq "iverilog") {
    Write-Info "Checking for Icarus Verilog..."
    
    $iverilogPath = Get-Command iverilog -ErrorAction SilentlyContinue
    if (-not $iverilogPath) {
        Write-Error-Custom "Icarus Verilog not found in PATH!"
        Write-Warning "Please install Icarus Verilog from: http://iverilog.icarus.com/"
        exit 1
    }
    
    Write-Success "Found Icarus Verilog: $($iverilogPath.Source)"
    
    Write-Info "Compiling Verilog files..."
    $srcFile = Join-Path $SrcDir "lift_controller.v"
    $tbFile = Join-Path $TbDir "lift_controller_tb.v"
    
    & iverilog -o lift_sim.vvp -s lift_controller_tb $tbFile $srcFile
    
    if ($LASTEXITCODE -ne 0) {
        Write-Error-Custom "Compilation failed!"
        exit 1
    }
    
    Write-Success "Compilation successful!"
    
    Write-Info "Running simulation..."
    & vvp lift_sim.vvp
    
    if ($LASTEXITCODE -ne 0) {
        Write-Error-Custom "Simulation failed!"
        exit 1
    }
    
    Write-Success "Simulation complete!"
    
    if ($ViewWaveform) {
        Write-Info "Launching GTKWave..."
        $gtkwavePath = Get-Command gtkwave -ErrorAction SilentlyContinue
        if ($gtkwavePath) {
            & gtkwave lift_controller_tb.vcd &
        } else {
            Write-Warning "GTKWave not found. Please install to view waveforms."
            Write-Info "VCD file location: $(Join-Path $SimDir 'lift_controller_tb.vcd')"
        }
    }
}

# ============================================================================
# ModelSim/QuestaSim Simulation
# ============================================================================
elseif ($Simulator -eq "modelsim") {
    Write-Info "Checking for ModelSim..."
    
    $vlogPath = Get-Command vlog -ErrorAction SilentlyContinue
    if (-not $vlogPath) {
        Write-Error-Custom "ModelSim not found in PATH!"
        Write-Warning "Please add ModelSim bin directory to PATH"
        exit 1
    }
    
    Write-Success "Found ModelSim: $($vlogPath.Source)"
    
    Write-Info "Creating work library..."
    if (Test-Path "work") {
        Remove-Item -Recurse -Force "work"
    }
    & vlib work
    
    Write-Info "Compiling Verilog files..."
    $srcFile = Join-Path $SrcDir "lift_controller.v"
    $tbFile = Join-Path $TbDir "lift_controller_tb.v"
    
    & vlog $srcFile $tbFile
    
    if ($LASTEXITCODE -ne 0) {
        Write-Error-Custom "Compilation failed!"
        exit 1
    }
    
    Write-Success "Compilation successful!"
    
    Write-Info "Running simulation..."
    
    if ($ViewWaveform) {
        # GUI mode
        & vsim -gui lift_controller_tb -do "add wave *; run -all"
    } else {
        # Command line mode
        & vsim -c lift_controller_tb -do "run -all; quit"
    }
    
    Write-Success "Simulation complete!"
}

# ============================================================================
# Xilinx Vivado Simulation
# ============================================================================
elseif ($Simulator -eq "vivado") {
    Write-Info "Checking for Vivado..."
    
    $vivadoPath = Get-Command vivado -ErrorAction SilentlyContinue
    if (-not $vivadoPath) {
        Write-Error-Custom "Vivado not found in PATH!"
        Write-Warning "Please add Vivado bin directory to PATH"
        exit 1
    }
    
    Write-Success "Found Vivado: $($vivadoPath.Source)"
    
    # Create TCL script for Vivado
    $tclScript = @"
# Vivado simulation script
set project_name "lift_controller_sim"
set part_name "xc7a35tcpg236-1"

# Create project
create_project `$project_name ./vivado_project -part `$part_name -force

# Add source files
add_files {$SrcDir/lift_controller.v}
add_files -fileset sim_1 {$TbDir/lift_controller_tb.v}

# Set top module
set_property top lift_controller_tb [get_filesets sim_1]
set_property top_lib xil_defaultlib [get_filesets sim_1]

# Update compile order
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

# Launch simulation
launch_simulation

# Run simulation
run all

# Close project
close_project
"@
    
    $tclScript | Out-File -FilePath "vivado_sim.tcl" -Encoding ASCII
    
    Write-Info "Running Vivado simulation..."
    & vivado -mode batch -source vivado_sim.tcl
    
    Write-Success "Simulation complete!"
}

Write-Host ""
Write-Host "========================================================================" -ForegroundColor Magenta
Write-Host "  Simulation Complete!" -ForegroundColor Green
Write-Host "========================================================================" -ForegroundColor Magenta
Write-Host ""

# Display usage examples
Write-Info "Usage Examples:"
Write-Host "  .\run_simulation.ps1 iverilog          # Run with Icarus Verilog"
Write-Host "  .\run_simulation.ps1 iverilog -ViewWaveform  # Run and view waveforms"
Write-Host "  .\run_simulation.ps1 modelsim          # Run with ModelSim"
Write-Host "  .\run_simulation.ps1 vivado            # Run with Vivado"
Write-Host "  .\run_simulation.ps1 -Clean            # Clean build artifacts"
Write-Host ""
