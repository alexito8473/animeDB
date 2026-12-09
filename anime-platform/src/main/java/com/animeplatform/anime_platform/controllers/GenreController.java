package com.animeplatform.anime_platform.controllers;

import com.animeplatform.anime_platform.dtos.GenreResponse;
import com.animeplatform.anime_platform.dtos.MediaSummaryResponse;
import com.animeplatform.anime_platform.services.genre.GenreService;
import com.animeplatform.anime_platform.services.media.MediaService;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.web.PageableDefault;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/api/genres")
@RequiredArgsConstructor
public class GenreController {

    private final GenreService genreService;
    private final MediaService mediaService;

    @GetMapping
    public List<GenreResponse> list() {
        return genreService.list();
    }

    @GetMapping("/{slug}")
    public GenreResponse get(@PathVariable String slug) {
        return genreService.getBySlug(slug);
    }

    @GetMapping("/{slug}/media")
    public Page<MediaSummaryResponse> media(
            @PathVariable String slug,
            @PageableDefault(size = 20, sort = "title", direction = Sort.Direction.ASC)
            Pageable pageable
    ) {
        return mediaService.list(null, null, null, null, slug, null, null, pageable);
    }
}
