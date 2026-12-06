#include <stdint.h>

/*
 * Bare-metal RV32I embedded control-loop & telemetry digest benchmark.
 * Uses only 32-bit word accesses (no byte/halfword ops) and keeps all buffers
 * dynamically initialized in DMEM/stack for Harvard IMEM/DMEM compatibility.
 */
int main(void) {
    volatile uint32_t *const out_buf = (volatile uint32_t *)0x00000300u;
    volatile uint32_t *const state_buf = (volatile uint32_t *)0x00000340u;

    int32_t  setpoint = 1024;
    int32_t  integral = 0;
    int32_t  prev_err = 0;
    uint32_t digest   = 0x811C9DC5u;
    int32_t  plant    = 600;
    uint32_t sat_hits = 0u;

    /* Pre-populate persistent sensor setpoint table in DMEM (no .rodata needed) */
    for (uint32_t i = 0u; i < 8u; i++) {
        state_buf[i] = 900u + (i * 32u);
    }

    /* Closed-loop integer PI controller + threshold clamping + 32-bit digest */
    for (uint32_t step = 0u; step < 24u; step++) {
        uint32_t slot = step & 7u;
        int32_t  target = setpoint + (int32_t)(state_buf[slot] >> 2);
        int32_t  err    = target - plant;
        int32_t  deriv  = err - prev_err;

        integral += err;
        if (integral > 4096) {
            integral = 4096;
            sat_hits++;
        } else if (integral < -4096) {
            integral = -4096;
            sat_hits++;
        }

        int32_t drive = (err >> 1) + (integral >> 4) + (deriv >> 2);
        if (drive > 300) {
            drive = 300;
            sat_hits++;
        } else if (drive < -300) {
            drive = -300;
            sat_hits++;
        }

        plant += drive;
        prev_err = err;

        /* Update sparse history buffer (mostly steady near convergence) */
        if ((step >= 16u) && (err >= -4) && (err <= 4)) {
            state_buf[slot] = state_buf[slot];
        } else {
            state_buf[slot] = (uint32_t)plant;
        }

        /* Wide 32-bit mixing checksum */
        digest ^= (uint32_t)plant;
        digest = (digest << 5) ^ (digest >> 3) ^ 0x9E3779B9u;
    }

    out_buf[0] = (uint32_t)plant;
    out_buf[1] = (uint32_t)integral;
    out_buf[2] = (uint32_t)prev_err;
    out_buf[3] = sat_hits;
    out_buf[4] = digest;
    out_buf[5] = state_buf[0] ^ state_buf[7];

    return (int)digest;
}
