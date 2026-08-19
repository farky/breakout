package com.arcade.breakout.resource;

import com.arcade.breakout.dto.PlayerDto;
import com.arcade.breakout.entity.Player;
import jakarta.transaction.Transactional;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import jakarta.ws.rs.*;
import jakarta.ws.rs.core.MediaType;
import jakarta.ws.rs.core.Response;
import org.eclipse.microprofile.openapi.annotations.Operation;
import org.eclipse.microprofile.openapi.annotations.tags.Tag;

import java.util.List;

@Path("/api/players")
@Produces(MediaType.APPLICATION_JSON)
@Consumes(MediaType.APPLICATION_JSON)
@Tag(name = "Players")
public class PlayerResource {

    // ── GET /api/players?nickname=xxx ──────────────────────────────────────

    @GET
    @Operation(summary = "Check if a nickname exists / fetch player")
    public Response getByNickname(@QueryParam("nickname") String nickname) {
        if (nickname == null || nickname.isBlank()) {
            // Return all player nicknames (for leaderboard nickname picker)
            List<String> nicknames = Player.<Player>listAll()
                    .stream()
                    .map(p -> p.nickname)
                    .toList();
            return Response.ok(nicknames).build();
        }

        return Player.findByNickname(nickname.trim())
                .map(p -> Response.ok(toDto(p)).build())
                .orElse(Response.status(Response.Status.NOT_FOUND).build());
    }

    // ── POST /api/players ──────────────────────────────────────────────────

    @POST
    @Transactional
    @Operation(summary = "Create a new player (nickname must be unique)")
    public Response create(NicknameBody body) {
        if (body == null || body.nickname() == null || body.nickname().isBlank()) {
            return Response.status(Response.Status.BAD_REQUEST)
                    .entity("{\"error\":\"nickname is required\"}")
                    .build();
        }
        String nick = body.nickname().trim();
        if (Player.nicknameExists(nick)) {
            return Response.status(Response.Status.CONFLICT)
                    .entity("{\"error\":\"nickname already taken\"}")
                    .build();
        }
        Player p = new Player();
        p.nickname = nick;
        p.persist();
        return Response.status(Response.Status.CREATED).entity(toDto(p)).build();
    }

    // ── helpers ────────────────────────────────────────────────────────────

    private PlayerDto toDto(Player p) {
        return new PlayerDto(p.id, p.nickname, p.createdAt);
    }

    public record NicknameBody(
            @NotBlank @Size(min = 2, max = 20) String nickname
    ) {}
}
