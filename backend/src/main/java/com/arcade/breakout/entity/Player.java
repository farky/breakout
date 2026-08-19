package com.arcade.breakout.entity;

import io.quarkus.hibernate.orm.panache.PanacheEntity;
import jakarta.persistence.*;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;

@Entity
@Table(name = "players", uniqueConstraints = {
        @UniqueConstraint(columnNames = "nickname")
})
public class Player extends PanacheEntity {

    @NotBlank
    @Size(min = 2, max = 20)
    @Column(nullable = false, unique = true, length = 20)
    public String nickname;

    @Column(name = "created_at", nullable = false, updatable = false)
    public Instant createdAt;

    @OneToMany(mappedBy = "player", cascade = CascadeType.ALL, orphanRemoval = true)
    public List<GameSession> sessions = new ArrayList<>();

    @PrePersist
    void prePersist() {
        this.createdAt = Instant.now();
    }

    // ── Queries ────────────────────────────────────────────────────────────

    public static Optional<Player> findByNickname(String nickname) {
        return find("nickname", nickname).firstResultOptional();
    }

    public static boolean nicknameExists(String nickname) {
        return count("nickname", nickname) > 0;
    }
}
