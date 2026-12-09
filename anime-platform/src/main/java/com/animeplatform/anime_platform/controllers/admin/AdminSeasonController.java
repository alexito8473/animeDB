package com.animeplatform.anime_platform.controllers.admin;

import com.animeplatform.anime_platform.dtos.EpisodeRequest;
import com.animeplatform.anime_platform.dtos.EpisodeResponse;
import com.animeplatform.anime_platform.dtos.EpisodeSummaryResponse;
import com.animeplatform.anime_platform.dtos.SeasonRequest;
import com.animeplatform.anime_platform.dtos.SeasonResponse;
import com.animeplatform.anime_platform.services.season.SeasonService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.web.PageableDefault;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/admin")
@RequiredArgsConstructor
public class AdminSeasonController {

    private final SeasonService seasonService;

    @GetMapping("/seasons/{id}")
    @PreAuthorize("hasAuthority('CONTENT_READ')")
    public SeasonResponse getSeason(@PathVariable Long id) {
        return seasonService.getSeasonById(id);
    }

    @GetMapping("/seasons/{id}/episodes")
    @PreAuthorize("hasAuthority('CONTENT_READ')")
    public Page<EpisodeSummaryResponse> listEpisodes(
            @PathVariable Long id,
            @RequestParam(required = false) String q,
            @PageableDefault(size = 24, sort = "episodeNumber", direction = Sort.Direction.ASC)
            Pageable pageable
    ) {
        return seasonService.pageEpisodesForSeason(id, q, pageable);
    }

    @GetMapping("/episodes/{id}")
    @PreAuthorize("hasAuthority('CONTENT_READ')")
    public EpisodeResponse getEpisode(@PathVariable Long id) {
        return seasonService.getEpisodeById(id);
    }

    @PutMapping("/seasons/{id}")
    @PreAuthorize("hasAuthority('CONTENT_UPDATE')")
    public SeasonResponse updateSeason(
            @PathVariable Long id,
            @Valid @RequestBody SeasonRequest request
    ) {
        return seasonService.updateSeason(id, request);
    }

    @DeleteMapping("/seasons/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @PreAuthorize("hasAuthority('CONTENT_DELETE')")
    public void deleteSeason(@PathVariable Long id) {
        seasonService.deleteSeason(id);
    }

    @PostMapping("/seasons/{seasonId}/episodes")
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasAuthority('CONTENT_CREATE')")
    public EpisodeResponse createEpisode(
            @PathVariable Long seasonId,
            @Valid @RequestBody EpisodeRequest request
    ) {
        return seasonService.createEpisode(seasonId, request);
    }

    @PutMapping("/episodes/{id}")
    @PreAuthorize("hasAuthority('CONTENT_UPDATE')")
    public EpisodeResponse updateEpisode(
            @PathVariable Long id,
            @Valid @RequestBody EpisodeRequest request
    ) {
        return seasonService.updateEpisode(id, request);
    }

    @DeleteMapping("/episodes/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @PreAuthorize("hasAuthority('CONTENT_DELETE')")
    public void deleteEpisode(@PathVariable Long id) {
        seasonService.deleteEpisode(id);
    }
}
