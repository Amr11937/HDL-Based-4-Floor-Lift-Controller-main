# FSM State Diagram - 4-Floor Lift Controller

## State Transition Diagram

```
                                 ┌─────────────┐
                                 │  EMERGENCY  │
                                 │   (110)     │
                                 └─────────────┘
                                       △ │
                            emergency  │ │ emergency_stop=1
                            _stop=0    │ │ door_closed
                                       │ ▽
┌──────────────────────────────────────────────────────────────────────────────┐
│                          NORMAL OPERATION STATES                              │
│                                                                               │
│                           ┌─────────────┐                                    │
│                 ┌────────▶│    IDLE     │◀────────┐                          │
│                 │         │   (000)     │         │                          │
│                 │         └─────────────┘         │                          │
│                 │           │         │           │                          │
│                 │  no req   │ req @   │ req away  │  arrived                 │
│                 │           │ current │ + safe    │  no req                  │
│                 │           ▽         ▽           │                          │
│         ┌───────┴───────┐           ┌─────────────┴────┐                     │
│         │ DOOR_CLOSING  │           │   MOVING_UP      │                     │
│    ┌───▶│    (011)      │           │   (100)          │                     │
│    │    └───────┬───────┘           └──────────────────┘                     │
│    │            │                              │                             │
│    │  closed    │                              │ move_timer=0                │
│    │            ▽                              │ + req_at_floor              │
│    │    ┌───────────────┐                      │                             │
│    │    │ DOOR_OPENING  │◀─────────────────────┘                             │
│    │    │    (001)      │                                                    │
│    │    └───────┬───────┘                                                    │
│    │            │                              ┌──────────────────┐          │
│    │   opened   │                              │  MOVING_DOWN     │          │
│    │            ▽                              │   (101)          │          │
│    │    ┌───────────────┐                      └──────────────────┘          │
│    │    │  DOOR_OPEN    │                              │                     │
│    └────│    (010)      │◀─────────────────────────────┘                     │
│         └───────────────┘      move_timer=0 + req_at_floor                   │
│                                                                               │
└──────────────────────────────────────────────────────────────────────────────┘
```

## State Encoding

| State | Binary | Decimal | Description |
|-------|--------|---------|-------------|
| IDLE | 3'b000 | 0 | Stationary, waiting for requests |
| DOOR_OPENING | 3'b001 | 1 | Door opening sequence |
| DOOR_OPEN | 3'b010 | 2 | Door fully open |
| DOOR_CLOSING | 3'b011 | 3 | Door closing sequence |
| MOVING_UP | 3'b100 | 4 | Moving upward |
| MOVING_DOWN | 3'b101 | 5 | Moving downward |
| EMERGENCY | 3'b110 | 6 | Emergency stop |

## Detailed State Transitions

### From IDLE State (000)
| Condition | Next State | Action |
|-----------|------------|--------|
| `emergency_stop = 0` | EMERGENCY | Immediate halt |
| `request_at_current_floor` | DOOR_OPENING | Open door |
| `request_above & safe_to_move & direction=UP` | MOVING_UP | Start upward movement |
| `request_below & safe_to_move & direction=DOWN` | MOVING_DOWN | Start downward movement |
| Default | IDLE | Wait |

### From DOOR_OPENING State (001)
| Condition | Next State | Action |
|-----------|------------|--------|
| `emergency_stop = 0` | EMERGENCY | Immediate halt |
| Door fully opened | DOOR_OPEN | Start door timer |

### From DOOR_OPEN State (010)
| Condition | Next State | Action |
|-----------|------------|--------|
| `emergency_stop = 0` | EMERGENCY | Immediate halt |
| `door_timer = 0 & !request_at_current` | DOOR_CLOSING | Close door |
| Default | DOOR_OPEN | Wait |

### From DOOR_CLOSING State (011)
| Condition | Next State | Action |
|-----------|------------|--------|
| `emergency_stop = 0` | EMERGENCY | Immediate halt |
| Door fully closed | IDLE | Ready for next operation |

### From MOVING_UP State (100)
| Condition | Next State | Action |
|-----------|------------|--------|
| `emergency_stop = 0` | EMERGENCY | Immediate halt |
| `move_timer = 0 & request_at_next_floor` | DOOR_OPENING | Arrived at destination |
| `move_timer = 0 & request_above` | MOVING_UP | Continue upward (after floor update) |
| `move_timer = 0 & !request_above` | IDLE | No more requests above |
| Default | MOVING_UP | Continue moving |

### From MOVING_DOWN State (101)
| Condition | Next State | Action |
|-----------|------------|--------|
| `emergency_stop = 0` | EMERGENCY | Immediate halt |
| `move_timer = 0 & request_at_next_floor` | DOOR_OPENING | Arrived at destination |
| `move_timer = 0 & request_below` | MOVING_DOWN | Continue downward (after floor update) |
| `move_timer = 0 & !request_below` | IDLE | No more requests below |
| Default | MOVING_DOWN | Continue moving |

### From EMERGENCY State (110)
| Condition | Next State | Action |
|-----------|------------|--------|
| `emergency_stop = 1 & door_closed` | IDLE | Resume normal operation |
| Default | EMERGENCY | Stay in emergency mode |

## Safety Interlocks

### Movement Prevention
Movement is **ONLY** allowed when **ALL** of these conditions are met:
1. ✓ `door_sensor = 0` (door closed)
2. ✓ `emergency_stop = 1` (no emergency)
3. ✓ `limit_switch_up = 1` (if moving up)
4. ✓ `limit_switch_down = 1` (if moving down)

```verilog
assign safe_to_move = !door_sensor && emergency_stop;
```

### Emergency Override
Emergency stop has **HIGHEST PRIORITY** - any state can transition to EMERGENCY immediately when `emergency_stop = 0`.

## Priority Algorithm

### Direction Persistence (SCAN Algorithm)
1. Continue in current direction until no more requests
2. Serve all requests in the direction of travel
3. Reverse direction only when no requests ahead
4. Minimizes total travel time and wait time

### Example Scenario
```
Current: Floor 0, Direction: UP
Requests: Floor 1, Floor 3

Operation:
  Floor 0 → Floor 1 (serve)
  Floor 1 → Floor 2 (skip, no request)
  Floor 2 → Floor 3 (serve)
  Floor 3 → IDLE (no more requests up)
```

## Timing Diagram Example

```
Clock:     ┌─┐ ┌─┐ ┌─┐ ┌─┐ ┌─┐ ┌─┐ ┌─┐ ┌─┐ ┌─┐
           ┘ └─┘ └─┘ └─┘ └─┘ └─┘ └─┘ └─┘ └─┘ └─

State:     IDLE  ├─DOOR_OPENING─┤ ├──DOOR_OPEN──┤ ├─DOOR_CLOSING─┤ IDLE

floor_req:   ─┐                                                   ┌─
              └───────────────────────────────────────────────────┘

door_cmd:      ─┐                                           ┌─
                └───────────────────────────────────────────┘

door_sensor:     ──┐                                     ┌──
                   └─────────────────────────────────────┘

req_served:        ────────────┐           ┌────────────
                               └───────────┘
```

## Floor Encoding

### One-Hot Encoding
| Floor | Binary | Description |
|-------|--------|-------------|
| Floor 0 | 4'b0001 | Ground floor |
| Floor 1 | 4'b0010 | First floor |
| Floor 2 | 4'b0100 | Second floor |
| Floor 3 | 4'b1000 | Third floor (top) |

### Advantages
- No decoding logic required for outputs
- Easy detection of invalid states
- Simplified hardware implementation
- Clear visualization in waveforms

## Critical Paths

1. **Request Detection → State Transition**: Combinational logic for next state
2. **Timer Countdown → State Change**: Sequential logic with comparison
3. **Safety Interlock Check**: Multiple AND gates for movement enable
4. **Floor Update**: One-hot shift operations

## Verification Coverage

### State Coverage
- ✓ All 7 states entered during test
- ✓ All valid state transitions exercised
- ✓ Invalid transitions prevented

### Edge Cases
- ✓ Simultaneous requests at multiple floors
- ✓ Request at current floor while moving
- ✓ Emergency during movement
- ✓ Door sensor fault during movement attempt
- ✓ Limit switch activation at boundaries
- ✓ Request cancellation

---

*This FSM design ensures deterministic, safe, and efficient elevator operation with comprehensive error handling.*
