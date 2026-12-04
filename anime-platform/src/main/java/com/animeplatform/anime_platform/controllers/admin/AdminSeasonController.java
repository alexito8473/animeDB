package com.animeplatform.anime_platform.controllers.admin;

import com.animeplatform.anime_platform.dtos.EpisodeRequest;
import com.animeplatform.anime_platform.dtos.EpisodeResponse;
import com.animeplatform.anime_platform.dtos.SeasonRequest;
import com.animeplatform.anime_platform.dtos.SeasonResponse;
import com.animeplatform.anime_platform.services.SeasonService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/admin")
@RequiredArgsConstructor
public class AdminSeasonController {

    private final SeasonService seasonService;

    @PutMapping("/seasons/{id}")
    public SeasonResponse updateSeason(
            @PathVariable Long id,
            @Valid @RequestBody SeasonRequest request
    ) {
        return seasonService.updateSeason(id, request);
    }

    @DeleteMapping("/seasons/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void deleteSeason(@PathVariable Long id) {
        seasonService.deleteSeason(id);
    }

    @PostMapping("/seasons/{seasonId}/episodes")
    @ResponseStatus(HttpStatus.CREATED)
    public EpisodeResponse createEpisode(
            @PathVariable Long seasonId,
            @Valid @RequestBody EpisodeRequest request
    ) {
        return seasonService.createEpisode(seasonId, request);
    }

    @PutMapping("/episodes/{id}")
    public EpisodeResponse updateEpisode(
            @PathVariable Long id,
            @Valid @RequestBody EpisodeRequest request
    ) {
        return seasonService.updateEpisode(id, request);
    }

    @DeleteMapping("/episodes/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void deleteEpisode(@PathVariable Long id) {
        seasonService.deleteEpisode(id);
    }
}
