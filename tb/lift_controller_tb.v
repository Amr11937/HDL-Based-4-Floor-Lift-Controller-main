// ============================================================================
// Testbench for HDL-Based 4-Floor Lift Controller
// Comprehensive verification with multiple test scenarios
// ============================================================================

`timescale 1ns / 1ps

module lift_controller_tb;

    // ========================================================================
    // Test Parameters
    // ========================================================================
    parameter CLK_PERIOD = 10;  // 100MHz clock
    parameter FLOOR_MOVE_TIME = 50;  // Time to move between floors
    parameter DOOR_OPEN_TIME = 100;  // Time door stays open
    
    // ========================================================================
    // DUT Signals
    // ========================================================================
    reg clk;
    reg rst_n;
    reg [3:0] floor_req;
    reg [3:0] call_up;
    reg [3:0] call_down;
    reg door_sensor;
    reg limit_switch_up;
    reg limit_switch_down;
    reg emergency_stop;
    
    wire [3:0] current_floor;
    wire [1:0] motor_dir;
    wire door_open_cmd;
    wire [3:0] floor_indicator;
    wire moving;
    wire [3:0] request_served;
    
    // ========================================================================
    // Test Variables
    // ========================================================================
    integer test_num;
    integer errors;
    reg [8*50:1] test_name;
    
    // ========================================================================
    // DUT Instantiation
    // ========================================================================
    lift_controller DUT (
        .clk(clk),
        .rst_n(rst_n),
        .floor_req(floor_req),
        .call_up(call_up),
        .call_down(call_down),
        .door_sensor(door_sensor),
        .limit_switch_up(limit_switch_up),
        .limit_switch_down(limit_switch_down),
        .emergency_stop(emergency_stop),
        .current_floor(current_floor),
        .motor_dir(motor_dir),
        .door_open_cmd(door_open_cmd),
        .floor_indicator(floor_indicator),
        .moving(moving),
        .request_served(request_served)
    );
    
    // ========================================================================
    // Clock Generation
    // ========================================================================
    initial begin
        clk = 0;
        forever #(CLK_PERIOD/2) clk = ~clk;
    end
    
    // ========================================================================
    // Door Sensor Simulation (responds to door_open_cmd)
    // ========================================================================
    always @(posedge clk) begin
        if (door_open_cmd) begin
            #15 door_sensor = 1'b1;  // Door opens with delay
        end else begin
            #15 door_sensor = 1'b0;  // Door closes with delay
        end
    end
    
    // ========================================================================
    // VCD Dump for Waveform Viewing
    // ========================================================================
    initial begin
        $dumpfile("lift_controller_tb.vcd");
        $dumpvars(0, lift_controller_tb);
    end
    
    // ========================================================================
    // Test Monitoring and Display
    // ========================================================================
    always @(posedge clk) begin
        if (motor_dir == 2'b01) begin
            $display("[%0t] Lift moving UP   | Current Floor: %0d | Pending: %b", 
                     $time, decode_floor(current_floor), floor_req|call_up|call_down);
        end else if (motor_dir == 2'b10) begin
            $display("[%0t] Lift moving DOWN | Current Floor: %0d | Pending: %b", 
                     $time, decode_floor(current_floor), floor_req|call_up|call_down);
        end
        
        if (request_served != 4'b0000) begin
            $display("[%0t] *** REQUEST SERVED at Floor %0d ***", 
                     $time, decode_floor(request_served));
        end
    end
    
    // ========================================================================
    // Helper Function - Decode one-hot floor encoding
    // ========================================================================
    function integer decode_floor;
        input [3:0] floor_onehot;
        begin
            case (floor_onehot)
                4'b0001: decode_floor = 0;
                4'b0010: decode_floor = 1;
                4'b0100: decode_floor = 2;
                4'b1000: decode_floor = 3;
                default: decode_floor = -1;
            endcase
        end
    endfunction
    
    // ========================================================================
    // Helper Task - Initialize signals
    // ========================================================================
    task initialize;
        begin
            rst_n = 1;
            floor_req = 4'b0000;
            call_up = 4'b0000;
            call_down = 4'b0000;
            door_sensor = 0;
            limit_switch_up = 1;
            limit_switch_down = 1;
            emergency_stop = 1;
            test_num = 0;
            errors = 0;
        end
    endtask
    
    // ========================================================================
    // Helper Task - Reset DUT
    // ========================================================================
    task reset_dut;
        begin
            $display("\n[%0t] === Applying Reset ===", $time);
            rst_n = 0;
            #(CLK_PERIOD * 5);
            rst_n = 1;
            #(CLK_PERIOD * 2);
            $display("[%0t] === Reset Complete ===\n", $time);
        end
    endtask
    
    // ========================================================================
    // Helper Task - Wait for door cycle (open -> stay open -> close)
    // ========================================================================
    task wait_for_door_cycle;
        begin
            wait(door_open_cmd == 1'b1);
            $display("[%0t] Door opening...", $time);
            wait(door_sensor == 1'b1);
            $display("[%0t] Door fully open", $time);
            wait(door_open_cmd == 1'b0);
            $display("[%0t] Door closing...", $time);
            wait(door_sensor == 1'b0);
            $display("[%0t] Door fully closed", $time);
        end
    endtask
    
    // ========================================================================
    // Helper Task - Request floor and wait for service
    // ========================================================================
    task request_and_wait;
        input [3:0] floor_request;
        input integer expected_floor;
        begin
            floor_req = floor_request;
            $display("[%0t] Floor request: %b (Floor %0d)", $time, floor_request, expected_floor);
            
            // Wait for lift to serve the request
            wait(request_served == floor_request);
            #(CLK_PERIOD * 2);
            
            // Clear request
            floor_req = 4'b0000;
            
            // Wait for door cycle to complete
            #(CLK_PERIOD * 20);
        end
    endtask
    
    // ========================================================================
    // Helper Task - Check if lift is at expected floor
    // ========================================================================
    task check_floor;
        input [3:0] expected_floor;
        input [8*50:1] msg;
        begin
            if (current_floor !== expected_floor) begin
                $display("ERROR: %s - Expected floor %b, got %b", msg, expected_floor, current_floor);
                errors = errors + 1;
            end else begin
                $display("PASS: %s - Lift at correct floor %b", msg, current_floor);
            end
        end
    endtask
    
    // ========================================================================
    // MAIN TEST SEQUENCE
    // ========================================================================
    initial begin
        $display("\n");
        $display("========================================================================");
        $display("  HDL-Based 4-Floor Lift Controller - Testbench");
        $display("  Testing FSM, Priority Handling, and Safety Interlocks");
        $display("========================================================================");
        $display("\n");
        
        initialize();
        reset_dut();
        
        // ====================================================================
        // TEST 1: Basic Single Floor Request (Floor 0 -> Floor 2)
        // ====================================================================
        test_num = test_num + 1;
        $display("\n[TEST %0d] Basic Single Floor Request (0->2)", test_num);
        $display("----------------------------------------------------------------------");
        request_and_wait(4'b0100, 2);  // Request Floor 2
        check_floor(4'b0100, "After moving to Floor 2");
        
        // ====================================================================
        // TEST 2: Multiple Sequential Requests (Floor 2 -> 0 -> 3)
        // ====================================================================
        test_num = test_num + 1;
        $display("\n[TEST %0d] Multiple Sequential Requests (2->0->3)", test_num);
        $display("----------------------------------------------------------------------");
        request_and_wait(4'b0001, 0);  // Request Floor 0
        check_floor(4'b0001, "After moving to Floor 0");
        request_and_wait(4'b1000, 3);  // Request Floor 3
        check_floor(4'b1000, "After moving to Floor 3");
        
        // ====================================================================
        // TEST 3: Priority-Based Handling (Multiple simultaneous requests)
        // ====================================================================
        test_num = test_num + 1;
        $display("\n[TEST %0d] Priority-Based Request Handling", test_num);
        $display("----------------------------------------------------------------------");
        // Start at Floor 3, request Floor 0, 1, and 2 simultaneously
        floor_req = 4'b0111;  // Request floors 0, 1, 2
        $display("[%0t] Simultaneous requests: Floors 0, 1, 2", $time);
        #(CLK_PERIOD * 5);
        
        // Lift should serve floors in order while moving down
        wait(request_served == 4'b0100);  // Floor 2 served first
        $display("[%0t] Floor 2 served (moving down)", $time);
        floor_req = 4'b0011;  // Keep floors 0,1 requested
        #(CLK_PERIOD * 50);
        
        wait(request_served == 4'b0010);  // Floor 1 served next
        $display("[%0t] Floor 1 served (moving down)", $time);
        floor_req = 4'b0001;  // Keep floor 0 requested
        #(CLK_PERIOD * 50);
        
        wait(request_served == 4'b0001);  // Floor 0 served last
        $display("[%0t] Floor 0 served (moving down)", $time);
        floor_req = 4'b0000;
        #(CLK_PERIOD * 50);
        
        check_floor(4'b0001, "After serving all requests");
        
        // ====================================================================
        // TEST 4: Emergency Stop Safety Interlock
        // ====================================================================
        test_num = test_num + 1;
        $display("\n[TEST %0d] Emergency Stop Safety Interlock", test_num);
        $display("----------------------------------------------------------------------");
        floor_req = 4'b1000;  // Request Floor 3
        #(CLK_PERIOD * 10);
        
        // Trigger emergency stop during movement
        emergency_stop = 0;
        $display("[%0t] EMERGENCY STOP activated!", $time);
        #(CLK_PERIOD * 5);
        
        if (motor_dir == 2'b00) begin
            $display("PASS: Motor stopped during emergency");
        end else begin
            $display("ERROR: Motor still running during emergency!");
            errors = errors + 1;
        end
        
        // Release emergency stop
        emergency_stop = 1;
        $display("[%0t] Emergency stop released", $time);
        #(CLK_PERIOD * 100);
        
        // ====================================================================
        // TEST 5: Door Sensor Safety Interlock
        // ====================================================================
        test_num = test_num + 1;
        $display("\n[TEST %0d] Door Sensor Safety Interlock", test_num);
        $display("----------------------------------------------------------------------");
        floor_req = 4'b1000;  // Request Floor 3
        #(CLK_PERIOD * 5);
        
        // Manually keep door open (override automatic behavior)
        force door_sensor = 1'b1;
        $display("[%0t] Door sensor forced OPEN", $time);
        #(CLK_PERIOD * 20);
        
        if (motor_dir == 2'b00) begin
            $display("PASS: Motor won't start with door open");
        end else begin
            $display("ERROR: Motor running with door open!");
            errors = errors + 1;
        end
        
        // Release door sensor
        release door_sensor;
        $display("[%0t] Door sensor released", $time);
        #(CLK_PERIOD * 100);
        
        // ====================================================================
        // TEST 6: Limit Switch Safety Interlock
        // ====================================================================
        test_num = test_num + 1;
        $display("\n[TEST %0d] Limit Switch Safety Interlock", test_num);
        $display("----------------------------------------------------------------------");
        // Move to Floor 3
        floor_req = 4'b1000;
        wait(current_floor == 4'b1000);
        floor_req = 4'b0000;
        #(CLK_PERIOD * 50);
        
        $display("[%0t] At Floor 3 (top floor)", $time);
        
        // Try to go up - should be blocked by limit switch logic
        limit_switch_up = 0;  // Simulate upper limit
        $display("[%0t] Upper limit switch triggered", $time);
        call_up = 4'b1000;  // Invalid request to go up from top
        #(CLK_PERIOD * 20);
        
        if (motor_dir != 2'b01) begin
            $display("PASS: Lift won't move up beyond upper limit");
        end else begin
            $display("ERROR: Lift trying to move beyond upper limit!");
            errors = errors + 1;
        end
        
        limit_switch_up = 1;
        call_up = 4'b0000;
        #(CLK_PERIOD * 10);
        
        // ====================================================================
        // TEST 7: External Call Buttons (Up/Down)
        // ====================================================================
        test_num = test_num + 1;
        $display("\n[TEST %0d] External Call Button Testing", test_num);
        $display("----------------------------------------------------------------------");
        // Move to Floor 0 first
        floor_req = 4'b0001;
        wait(current_floor == 4'b0001);
        floor_req = 4'b0000;
        #(CLK_PERIOD * 50);
        
        // Call from Floor 2 (up button)
        call_up = 4'b0100;
        $display("[%0t] UP call from Floor 2", $time);
        wait(current_floor == 4'b0100);
        call_up = 4'b0000;
        $display("[%0t] Lift responded to external UP call", $time);
        #(CLK_PERIOD * 50);
        
        // Call from Floor 1 (down button)
        call_down = 4'b0010;
        $display("[%0t] DOWN call from Floor 1", $time);
        wait(current_floor == 4'b0010);
        call_down = 4'b0000;
        $display("[%0t] Lift responded to external DOWN call", $time);
        #(CLK_PERIOD * 50);
        
        // ====================================================================
        // TEST 8: Stress Test - Rapid Multiple Requests
        // ====================================================================
        test_num = test_num + 1;
        $display("\n[TEST %0d] Stress Test - Rapid Multiple Requests", test_num);
        $display("----------------------------------------------------------------------");
        
        // Rapid fire requests
        repeat(3) begin
            floor_req = 4'b1000; #(CLK_PERIOD * 5);
            floor_req = 4'b0001; #(CLK_PERIOD * 5);
            floor_req = 4'b0100; #(CLK_PERIOD * 5);
            floor_req = 4'b0010; #(CLK_PERIOD * 5);
        end
        
        $display("[%0t] Multiple rapid requests issued", $time);
        
        // Wait for lift to handle all requests
        #(CLK_PERIOD * 300);
        
        // ====================================================================
        // TEST COMPLETION
        // ====================================================================
        $display("\n");
        $display("========================================================================");
        $display("  TEST SUMMARY");
        $display("========================================================================");
        $display("  Total Tests: %0d", test_num);
        $display("  Errors: %0d", errors);
        if (errors == 0) begin
            $display("  Status: ALL TESTS PASSED ✓");
        end else begin
            $display("  Status: TESTS FAILED ✗");
        end
        $display("========================================================================");
        $display("\n");
        
        #(CLK_PERIOD * 100);
        $finish;
    end
    
    // ========================================================================
    // Timeout Watchdog
    // ========================================================================
    initial begin
        #50000000;  // 50ms timeout
        $display("\nERROR: Simulation timeout!");
        $finish;
    end

endmodule
