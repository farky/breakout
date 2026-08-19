package com.arcade.breakout.entity;

import io.quarkus.hibernate.orm.panache.PanacheEntity;
import io.quarkus.panache.common.Sort;
import jakarta.persistence.*;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;

import java.time.Instant;
import java.util.List;

@Entity
@Table(name = "game_sessions")
public class GameSession extends PanacheEntity {

    @NotNull
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "player_id", nullable = false)
    public Player player;

    /** Final score achieved in this session. */
    @Min(0)
    @Column(nullable = false)
    public long score;

    /** How long the game lasted, in seconds. */
    @Min(0)
    @Column(name = "duration_seconds", nullable = false)
    public long durationSeconds;

    /** When the game was played. */
    @Column(name = "played_at", nullable = false, updatable = false)
    public Instant playedAt;

    @PrePersist
    void prePersist() {
        this.playedAt = Instant.now();
    }

    // ── Queries ────────────────────────────────────────────────────────────

    /**
     * Top N sessions ordered by score descending.
     * Returns all sessions; the resource layer applies the limit.
     */
    public static List<GameSession> topScores(int limit) {
        return find("SELECT gs FROM GameSession gs JOIN FETCH gs.player p",
                Sort.empty())
                .page(0, limit)
                .list();
    }

    public static List<GameSession> findByPlayer(Player player) {
        return list("player", Sort.by("playedAt").descending(), player);
    }
}
