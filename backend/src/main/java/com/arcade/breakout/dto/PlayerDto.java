package com.arcade.breakout.dto;

import java.time.Instant;

public record PlayerDto(
        Long id,
        String nickname,
        Instant createdAt
) {}
