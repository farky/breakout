package com.arcade.breakout.resource;

import com.arcade.breakout.dto.CreateSessionRequest;
import com.arcade.breakout.entity.GameSession;
import com.arcade.breakout.entity.Player;
import jakarta.transaction.Transactional;
import jakarta.validation.Valid;
import jakarta.ws.rs.*;
import jakarta.ws.rs.core.MediaType;
import jakarta.ws.rs.core.Response;
import org.eclipse.microprofile.openapi.annotations.Operation;
import org.eclipse.microprofile.openapi.annotations.tags.Tag;

@Path("/api/sessions")
@Produces(MediaType.APPLICATION_JSON)
@Consumes(MediaType.APPLICATION_JSON)
@Tag(name = "Sessions")
public class SessionResource {

    /**
     * POST /api/sessions
     *
     * Called by the frontend when a game ends.
     * Body: { nickname, score, durationSeconds }
     *
     * If the player doesn't exist yet it is created on the fly,
     * so the frontend only needs one call after game-over.
     */
    @POST
    @Transactional
    @Operation(summary = "Save a completed game session")
    public Response save(@Valid CreateSessionRequest req) {
        // Find or create the player
        Player player = Player.findByNickname(req.nickname().trim())
                .orElseGet(() -> {
                    Player p = new Player();
                    p.nickname = req.nickname().trim();
                    p.persist();
                    return p;
                });

        GameSession session = new GameSession();
        session.player = player;
        session.score = req.score();
        session.durationSeconds = req.durationSeconds();
        session.persist();

        return Response.status(Response.Status.CREATED)
                .entity(new SavedSession(session.id, player.nickname, session.score,
                        session.durationSeconds, session.playedAt.toString()))
                .build();
    }

    public record SavedSession(
            Long sessionId,
            String nickname,
            long score,
            long durationSeconds,
            String playedAt
    ) {}
}
