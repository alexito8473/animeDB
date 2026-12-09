package com.animeplatform.anime_platform.controllers;

import com.animeplatform.anime_platform.dtos.EpisodeResponse;
import com.animeplatform.anime_platform.dtos.EpisodeSummaryResponse;
import com.animeplatform.anime_platform.dtos.MediaDetailResponse;
import com.animeplatform.anime_platform.dtos.MediaSummaryResponse;
import com.animeplatform.anime_platform.dtos.SeasonResponse;
import com.animeplatform.anime_platform.models.enums.MediaCategory;
import com.animeplatform.anime_platform.models.enums.MediaFormat;
import com.animeplatform.anime_platform.models.enums.MediaStatus;
import com.animeplatform.anime_platform.services.media.MediaService;
import com.animeplatform.anime_platform.services.season.SeasonService;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.web.PageableDefault;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/api/media")
@RequiredArgsConstructor
public class MediaController {

    private final MediaService mediaService;
    private final SeasonService seasonService;

    @GetMapping
    public Page<MediaSummaryResponse> list(
            @RequestParam(required = false) String q,
            @RequestParam(required = false) MediaCategory category,
            @RequestParam(required = false) MediaFormat format,
            @RequestParam(required = false) MediaStatus status,
            @RequestParam(required = false) String genre,
            @RequestParam(required = false) Integer year,
            @RequestParam(required = false) Boolean featured,
            @PageableDefault(size = 20, sort = "title", direction = Sort.Direction.ASC)
            Pageable pageable
    ) {
        return mediaService.list(q, category, format, status, genre, year, featured, pageable);
    }

    @GetMapping("/featured")
    public List<MediaSummaryResponse> featured(
            @RequestParam(defaultValue = "8") int limit
    ) {
        return mediaService.featured(limit);
    }

    @GetMapping("/{slug}")
    public MediaDetailResponse get(@PathVariable String slug) {
        return mediaService.getBySlug(slug);
    }

    @GetMapping("/{slug}/seasons")
    public List<SeasonResponse> seasons(@PathVariable String slug) {
        return seasonService.listByMediaSlug(slug);
    }

    @GetMapping("/{slug}/seasons/{seasonNumber}")
    public SeasonResponse season(
            @PathVariable String slug,
            @PathVariable int seasonNumber
    ) {
        return seasonService.getSeason(slug, seasonNumber);
    }

    @GetMapping("/{slug}/seasons/{seasonNumber}/episodes")
    public List<EpisodeResponse> episodes(
            @PathVariable String slug,
            @PathVariable int seasonNumber
    ) {
        return seasonService.listEpisodes(slug, seasonNumber);
    }

    @GetMapping("/{slug}/seasons/{seasonNumber}/episodes/page")
    public Page<EpisodeSummaryResponse> episodePage(
            @PathVariable String slug,
            @PathVariable int seasonNumber,
            @RequestParam(required = false) String q,
            @PageableDefault(size = 24, sort = "episodeNumber", direction = Sort.Direction.ASC)
            Pageable pageable
    ) {
        return seasonService.pageEpisodes(slug, seasonNumber, q, pageable);
    }

    @GetMapping("/{slug}/seasons/{seasonNumber}/episodes/{episodeNumber}")
    public EpisodeResponse episode(
            @PathVariable String slug,
            @PathVariable int seasonNumber,
            @PathVariable int episodeNumber
    ) {
        return seasonService.getEpisode(slug, seasonNumber, episodeNumber);
    }
}
