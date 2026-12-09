package com.animeplatform.anime_platform.controllers.admin;

import com.animeplatform.anime_platform.dtos.MediaDetailResponse;
import com.animeplatform.anime_platform.dtos.MediaRequest;
import com.animeplatform.anime_platform.dtos.SeasonRequest;
import com.animeplatform.anime_platform.dtos.SeasonResponse;
import com.animeplatform.anime_platform.services.media.MediaService;
import com.animeplatform.anime_platform.services.season.SeasonService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/admin/media")
@RequiredArgsConstructor
public class AdminMediaController {

    private final MediaService mediaService;
    private final SeasonService seasonService;

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasAuthority('CONTENT_CREATE')")
    public MediaDetailResponse create(@Valid @RequestBody MediaRequest request) {
        return mediaService.create(request);
    }

    @GetMapping("/{id}")
    @PreAuthorize("hasAuthority('CONTENT_READ')")
    public MediaDetailResponse get(@PathVariable Long id) {
        return mediaService.getById(id);
    }

    @PutMapping("/{id}")
    @PreAuthorize("hasAuthority('CONTENT_UPDATE')")
    public MediaDetailResponse update(
            @PathVariable Long id,
            @Valid @RequestBody MediaRequest request
    ) {
        return mediaService.update(id, request);
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @PreAuthorize("hasAuthority('CONTENT_DELETE')")
    public void delete(@PathVariable Long id) {
        mediaService.delete(id);
    }

    @PostMapping("/{mediaId}/seasons")
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasAuthority('CONTENT_CREATE')")
    public SeasonResponse createSeason(
            @PathVariable Long mediaId,
            @Valid @RequestBody SeasonRequest request
    ) {
        return seasonService.createSeason(mediaId, request);
    }
}
