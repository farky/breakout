package com.arcade.breakout.resource;

import com.arcade.breakout.dto.LeaderboardEntryDto;
import com.arcade.breakout.entity.GameSession;
import jakarta.ws.rs.*;
import jakarta.ws.rs.core.MediaType;
import jakarta.ws.rs.core.Response;
import org.eclipse.microprofile.openapi.annotations.Operation;
import org.eclipse.microprofile.openapi.annotations.tags.Tag;

import java.util.ArrayList;
import java.util.List;

@Path("/api/leaderboard")
@Produces(MediaType.APPLICATION_JSON)
@Tag(name = "Leaderboard")
public class LeaderboardResource {

    private static final int DEFAULT_LIMIT = 20;
    private static final int MAX_LIMIT     = 100;

    /**
     * GET /api/leaderboard?limit=20
     *
     * Returns the top N game sessions ordered by score descending.
     */
    @GET
    @Operation(summary = "Get top scores leaderboard")
    public Response getLeaderboard(@QueryParam("limit") @DefaultValue("20") int limit) {
        if (limit < 1 || limit > MAX_LIMIT) {
            return Response.status(Response.Status.BAD_REQUEST)
                    .entity("{\"error\":\"limit must be between 1 and " + MAX_LIMIT + "\"}")
                    .build();
        }

        // Fetch top sessions sorted by score desc
        List<GameSession> sessions = GameSession.find(
                "SELECT gs FROM GameSession gs JOIN FETCH gs.player p ORDER BY gs.score DESC"
        ).page(0, limit).list();

        List<LeaderboardEntryDto> entries = new ArrayList<>();
        for (int i = 0; i < sessions.size(); i++) {
            GameSession gs = sessions.get(i);
            entries.add(new LeaderboardEntryDto(
                    gs.id,
                    gs.player.nickname,
                    gs.score,
                    gs.durationSeconds,
                    gs.playedAt,
                    i + 1   // rank (1-based)
            ));
        }

        return Response.ok(entries).build();
    }
}
