// ============================================================================
// HDL-Based 4-Floor Lift Controller
// Synchronous Finite State Machine (FSM) Implementation
// ============================================================================
// Features:
// - Multi-floor elevator logic with synchronous FSM
// - Priority-based request handling
// - Safety interlocks (door sensors, limit switches)
// - Glitch-free state transitions
// ============================================================================

module lift_controller (
    // Clock and Reset
    input wire clk,                  // System clock
    input wire rst_n,                // Active-low reset
    
    // Floor Request Inputs (from buttons inside lift)
    input wire [3:0] floor_req,      // [3]=Floor3, [2]=Floor2, [1]=Floor1, [0]=Floor0
    
    // External Call Inputs (from buttons at each floor)
    input wire [3:0] call_up,        // Up call buttons at floors 0-2
    input wire [3:0] call_down,      // Down call buttons at floors 1-3
    
    // Safety Interlocks
    input wire door_sensor,          // 1=Door open, 0=Door closed
    input wire limit_switch_up,      // 1=Can move up, 0=Upper limit reached
    input wire limit_switch_down,    // 1=Can move down, 0=Lower limit reached
    input wire emergency_stop,       // 1=Normal operation, 0=Emergency stop
    
    // Outputs
    output reg [3:0] current_floor,  // One-hot encoded current floor position
    output reg [1:0] motor_dir,      // 00=Stop, 01=Up, 10=Down, 11=Reserved
    output reg door_open_cmd,        // Command to open door
    output reg [3:0] floor_indicator, // LED indicators for current floor
    output reg moving,               // Movement indicator
    output reg [3:0] request_served  // Indicates which requests are being served
);

    // ========================================================================
    // State Definitions
    // ========================================================================
    localparam [2:0] IDLE         = 3'b000,  // Lift idle, door closed
                     DOOR_OPENING = 3'b001,  // Opening door
                     DOOR_OPEN    = 3'b010,  // Door fully open
                     DOOR_CLOSING = 3'b011,  // Closing door
                     MOVING_UP    = 3'b100,  // Moving upward
                     MOVING_DOWN  = 3'b101,  // Moving downward
                     EMERGENCY    = 3'b110;  // Emergency stop state
    
    // Motor Direction
    localparam [1:0] MOTOR_STOP = 2'b00,
                     MOTOR_UP   = 2'b01,
                     MOTOR_DOWN = 2'b10;
    
    // ========================================================================
    // Internal Registers and Wires
    // ========================================================================
    reg [2:0] state, next_state;
    reg [3:0] pending_requests;      // Combined pending requests
    reg [1:0] target_floor_idx;      // Target floor index (0-3)
    reg [1:0] current_floor_idx;     // Current floor index (0-3)
    reg [3:0] door_timer;            // Timer for door open duration
    reg [2:0] move_timer;            // Timer for movement between floors
    reg direction;                   // 0=Down, 1=Up
    
    wire [3:0] all_requests;         // Combined all request signals
    wire request_at_current_floor;
    wire request_above;
    wire request_below;
    wire safe_to_move;
    
    // ========================================================================
    // Combinational Logic
    // ========================================================================
    
    // Combine all requests (floor requests and external calls)
    assign all_requests = floor_req | call_up | call_down;
    
    // Safety check - can only move when door closed, no emergency, and limits OK
    assign safe_to_move = !door_sensor && emergency_stop;
    
    // Check for requests at different positions
    assign request_at_current_floor = all_requests[current_floor_idx];
    
    // Check for requests above current floor
    assign request_above = (current_floor_idx == 2'd0) ? (|all_requests[3:1]) :
                          (current_floor_idx == 2'd1) ? (|all_requests[3:2]) :
                          (current_floor_idx == 2'd2) ? (all_requests[3])    :
                          1'b0;
    
    // Check for requests below current floor
    assign request_below = (current_floor_idx == 2'd3) ? (|all_requests[2:0]) :
                          (current_floor_idx == 2'd2) ? (|all_requests[1:0]) :
                          (current_floor_idx == 2'd1) ? (all_requests[0])    :
                          1'b0;
    
    // ========================================================================
    // Sequential Logic - State Register
    // ========================================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE;
        end else begin
            state <= next_state;
        end
    end
    
    // ========================================================================
    // Sequential Logic - Current Floor Tracking
    // ========================================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            current_floor_idx <= 2'd0;  // Start at Floor 0
            current_floor <= 4'b0001;   // One-hot encoding
        end else begin
            // Update based on movement completion
            if (state == MOVING_UP && move_timer == 3'd0 && current_floor_idx < 2'd3) begin
                current_floor_idx <= current_floor_idx + 1'b1;
                current_floor <= current_floor << 1;  // Shift one-hot encoding
            end else if (state == MOVING_DOWN && move_timer == 3'd0 && current_floor_idx > 2'd0) begin
                current_floor_idx <= current_floor_idx - 1'b1;
                current_floor <= current_floor >> 1;  // Shift one-hot encoding
            end
        end
    end
    
    // ========================================================================
    // Sequential Logic - Timers
    // ========================================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            door_timer <= 4'd0;
            move_timer <= 3'd0;
        end else begin
            // Door timer - counts down when door is open
            if (state == DOOR_OPEN && door_timer > 0) begin
                door_timer <= door_timer - 1'b1;
            end else if (state == DOOR_OPENING) begin
                door_timer <= 4'd10;  // Door stays open for 10 cycles
            end
            
            // Move timer - counts down during movement
            if ((state == MOVING_UP || state == MOVING_DOWN) && move_timer > 0) begin
                move_timer <= move_timer - 1'b1;
            end else if (next_state == MOVING_UP || next_state == MOVING_DOWN) begin
                move_timer <= 3'd5;  // Takes 5 cycles to move one floor
            end
        end
    end
    
    // ========================================================================
    // Sequential Logic - Direction Tracking
    // ========================================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            direction <= 1'b1;  // Default upward
        end else if (state == IDLE || state == DOOR_OPEN) begin
            // Update direction based on priority
            if (direction == 1'b1) begin  // Currently going up
                if (request_above)
                    direction <= 1'b1;
                else if (request_below)
                    direction <= 1'b0;
            end else begin  // Currently going down
                if (request_below)
                    direction <= 1'b0;
                else if (request_above)
                    direction <= 1'b1;
            end
        end
    end
    
    // ========================================================================
    // Pending Requests Register
    // ========================================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pending_requests <= 4'b0000;
        end else begin
            // Latch new requests
            pending_requests <= pending_requests | all_requests;
            
            // Clear served request
            if (state == DOOR_OPEN) begin
                pending_requests[current_floor_idx] <= 1'b0;
            end
        end
    end
    
    // ========================================================================
    // FSM - Next State Logic
    // ========================================================================
    always @(*) begin
        // Default: stay in current state
        next_state = state;
        
        case (state)
            IDLE: begin
                if (!emergency_stop) begin
                    next_state = EMERGENCY;
                end else if (request_at_current_floor) begin
                    next_state = DOOR_OPENING;
                end else if (safe_to_move) begin
                    if (direction && request_above && limit_switch_up) begin
                        next_state = MOVING_UP;
                    end else if (!direction && request_below && limit_switch_down) begin
                        next_state = MOVING_DOWN;
                    end
                end
            end
            
            DOOR_OPENING: begin
                if (!emergency_stop) begin
                    next_state = EMERGENCY;
                end else begin
                    next_state = DOOR_OPEN;
                end
            end
            
            DOOR_OPEN: begin
                if (!emergency_stop) begin
                    next_state = EMERGENCY;
                end else if (door_timer == 0 && !request_at_current_floor) begin
                    next_state = DOOR_CLOSING;
                end
            end
            
            DOOR_CLOSING: begin
                if (!emergency_stop) begin
                    next_state = EMERGENCY;
                end else if (!door_sensor) begin  // Door fully closed
                    next_state = IDLE;
                end
            end
            
            MOVING_UP: begin
                if (!emergency_stop) begin
                    next_state = EMERGENCY;
                end else if (move_timer == 0) begin
                    // Reached next floor
                    if (pending_requests[current_floor_idx + 1'b1]) begin
                        next_state = DOOR_OPENING;
                    end else if (request_above && limit_switch_up) begin
                        next_state = MOVING_UP;
                    end else begin
                        next_state = IDLE;
                    end
                end
            end
            
            MOVING_DOWN: begin
                if (!emergency_stop) begin
                    next_state = EMERGENCY;
                end else if (move_timer == 0) begin
                    // Reached next floor
                    if (pending_requests[current_floor_idx - 1'b1]) begin
                        next_state = DOOR_OPENING;
                    end else if (request_below && limit_switch_down) begin
                        next_state = MOVING_DOWN;
                    end else begin
                        next_state = IDLE;
                    end
                end
            end
            
            EMERGENCY: begin
                if (emergency_stop && !door_sensor) begin  // Resume when safe
                    next_state = IDLE;
                end
            end
            
            default: next_state = IDLE;
        endcase
    end
    
    // ========================================================================
    // Output Logic
    // ========================================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            motor_dir <= MOTOR_STOP;
            door_open_cmd <= 1'b0;
            floor_indicator <= 4'b0001;
            moving <= 1'b0;
            request_served <= 4'b0000;
        end else begin
            // Motor direction control
            case (state)
                MOVING_UP:   motor_dir <= MOTOR_UP;
                MOVING_DOWN: motor_dir <= MOTOR_DOWN;
                default:     motor_dir <= MOTOR_STOP;
            endcase
            
            // Door control
            door_open_cmd <= (state == DOOR_OPENING || state == DOOR_OPEN);
            
            // Floor indicator (one-hot encoding)
            floor_indicator <= current_floor;
            
            // Moving indicator
            moving <= (state == MOVING_UP || state == MOVING_DOWN);
            
            // Request served indication
            if (state == DOOR_OPEN) begin
                request_served <= current_floor;
            end else begin
                request_served <= 4'b0000;
            end
        end
    end

endmodule
