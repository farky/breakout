package com.arcade.breakout.dto;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;

public record CreateSessionRequest(
        @NotBlank String nickname,
        @Min(0)  long score,
        @Min(0)  long durationSeconds
) {}
