package com.arcade.breakout.dto;

import java.time.Instant;

public record LeaderboardEntryDto(
        Long sessionId,
        String nickname,
        long score,
        long durationSeconds,
        Instant playedAt,
        int rank
) {}
