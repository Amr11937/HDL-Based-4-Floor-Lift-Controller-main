@echo off
REM ============================================================================
REM Windows Batch Script for HDL-Based 4-Floor Lift Controller Simulation
REM Supports Icarus Verilog, ModelSim, and Vivado
REM ============================================================================

setlocal enabledelayedexpansion

set "PROJECT_DIR=%~dp0"
set "SRC_DIR=%PROJECT_DIR%src"
set "TB_DIR=%PROJECT_DIR%tb"
set "SIM_DIR=%PROJECT_DIR%sim"

REM Create sim directory if it doesn't exist
if not exist "%SIM_DIR%" mkdir "%SIM_DIR%"

REM Parse command line arguments
set "SIMULATOR=iverilog"
set "VIEW_WAVE=0"
set "CLEAN_MODE=0"

:parse_args
if "%1"=="" goto :end_parse
if /i "%1"=="iverilog" set "SIMULATOR=iverilog"
if /i "%1"=="modelsim" set "SIMULATOR=modelsim"
if /i "%1"=="vivado" set "SIMULATOR=vivado"
if /i "%1"=="-wave" set "VIEW_WAVE=1"
if /i "%1"=="--wave" set "VIEW_WAVE=1"
if /i "%1"=="-clean" set "CLEAN_MODE=1"
if /i "%1"=="--clean" set "CLEAN_MODE=1"
shift
goto :parse_args
:end_parse

REM Clean mode
if "%CLEAN_MODE%"=="1" (
    echo.
    echo ========================================================================
    echo   Cleaning build artifacts...
    echo ========================================================================
    cd /d "%SIM_DIR%"
    del /q *.vcd *.vvp *.wlf transcript *.log *.jou *.pb *.tcl 2>nul
    if exist work rmdir /s /q work
    if exist vivado_project rmdir /s /q vivado_project
    echo Clean complete!
    exit /b 0
)

echo.
echo ========================================================================
echo   HDL-Based 4-Floor Lift Controller - Simulation
echo   Simulator: %SIMULATOR%
echo ========================================================================
echo.

REM ============================================================================
REM Icarus Verilog Simulation
REM ============================================================================
if /i "%SIMULATOR%"=="iverilog" (
    echo Checking for Icarus Verilog...
    where iverilog >nul 2>&1
    if errorlevel 1 (
        echo ERROR: Icarus Verilog not found in PATH!
        echo Please install from: http://iverilog.icarus.com/
        exit /b 1
    )
    echo Found Icarus Verilog
    
    echo Compiling Verilog files...
    cd /d "%SIM_DIR%"
    iverilog -o lift_sim.vvp -s lift_controller_tb "%TB_DIR%\lift_controller_tb.v" "%SRC_DIR%\lift_controller.v"
    if errorlevel 1 (
        echo ERROR: Compilation failed!
        exit /b 1
    )
    echo Compilation successful!
    
    echo Running simulation...
    vvp lift_sim.vvp
    if errorlevel 1 (
        echo ERROR: Simulation failed!
        exit /b 1
    )
    echo Simulation complete!
    
    if "%VIEW_WAVE%"=="1" (
        echo Launching GTKWave...
        where gtkwave >nul 2>&1
        if errorlevel 1 (
            echo WARNING: GTKWave not found. Please install to view waveforms.
            echo VCD file location: %SIM_DIR%\lift_controller_tb.vcd
        ) else (
            start gtkwave lift_controller_tb.vcd
        )
    )
)

REM ============================================================================
REM ModelSim Simulation
REM ============================================================================
if /i "%SIMULATOR%"=="modelsim" (
    echo Checking for ModelSim...
    where vlog >nul 2>&1
    if errorlevel 1 (
        echo ERROR: ModelSim not found in PATH!
        echo Please add ModelSim bin directory to PATH
        exit /b 1
    )
    echo Found ModelSim
    
    echo Creating work library...
    cd /d "%SIM_DIR%"
    if exist work rmdir /s /q work
    vlib work
    
    echo Compiling Verilog files...
    vlog "%SRC_DIR%\lift_controller.v" "%TB_DIR%\lift_controller_tb.v"
    if errorlevel 1 (
        echo ERROR: Compilation failed!
        exit /b 1
    )
    echo Compilation successful!
    
    echo Running simulation...
    if "%VIEW_WAVE%"=="1" (
        vsim -gui lift_controller_tb -do "add wave *; run -all"
    ) else (
        vsim -c lift_controller_tb -do "run -all; quit"
    )
    echo Simulation complete!
)

REM ============================================================================
REM Vivado Simulation
REM ============================================================================
if /i "%SIMULATOR%"=="vivado" (
    echo Checking for Vivado...
    where vivado >nul 2>&1
    if errorlevel 1 (
        echo ERROR: Vivado not found in PATH!
        echo Please add Vivado bin directory to PATH
        exit /b 1
    )
    echo Found Vivado
    
    echo Creating Vivado TCL script...
    cd /d "%SIM_DIR%"
    (
        echo create_project lift_sim ./vivado_project -part xc7a35tcpg236-1 -force
        echo add_files {%SRC_DIR%/lift_controller.v}
        echo add_files -fileset sim_1 {%TB_DIR%/lift_controller_tb.v}
        echo set_property top lift_controller_tb [get_filesets sim_1]
        echo update_compile_order -fileset sources_1
        echo update_compile_order -fileset sim_1
        echo launch_simulation
        echo run all
        echo close_project
    ) > vivado_sim.tcl
    
    echo Running Vivado simulation...
    vivado -mode batch -source vivado_sim.tcl
    echo Simulation complete!
)

echo.
echo ========================================================================
echo   Simulation Complete!
echo ========================================================================
echo.
echo Usage Examples:
echo   run_sim.bat iverilog          # Run with Icarus Verilog
echo   run_sim.bat iverilog -wave    # Run and view waveforms
echo   run_sim.bat modelsim           # Run with ModelSim
echo   run_sim.bat vivado             # Run with Vivado
echo   run_sim.bat -clean             # Clean build artifacts
echo.

exit /b 0
