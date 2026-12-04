package com.animeplatform.anime_platform.controllers.admin;

import com.animeplatform.anime_platform.dtos.SubtitleRequest;
import com.animeplatform.anime_platform.dtos.SubtitleResponse;
import com.animeplatform.anime_platform.dtos.VideoSourceRequest;
import com.animeplatform.anime_platform.dtos.VideoSourceResponse;
import com.animeplatform.anime_platform.services.VideoService;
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
public class AdminVideoController {

    private final VideoService videoService;

    @PostMapping("/media/{mediaId}/videos")
    @ResponseStatus(HttpStatus.CREATED)
    public VideoSourceResponse createForMedia(
            @PathVariable Long mediaId,
            @Valid @RequestBody VideoSourceRequest request
    ) {
        return videoService.createForMedia(mediaId, request);
    }

    @PostMapping("/episodes/{episodeId}/videos")
    @ResponseStatus(HttpStatus.CREATED)
    public VideoSourceResponse createForEpisode(
            @PathVariable Long episodeId,
            @Valid @RequestBody VideoSourceRequest request
    ) {
        return videoService.createForEpisode(episodeId, request);
    }

    @PutMapping("/videos/{id}")
    public VideoSourceResponse update(
            @PathVariable Long id,
            @Valid @RequestBody VideoSourceRequest request
    ) {
        return videoService.update(id, request);
    }

    @DeleteMapping("/videos/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(@PathVariable Long id) {
        videoService.delete(id);
    }

    @PostMapping("/videos/{videoSourceId}/subtitles")
    @ResponseStatus(HttpStatus.CREATED)
    public SubtitleResponse addSubtitle(
            @PathVariable Long videoSourceId,
            @Valid @RequestBody SubtitleRequest request
    ) {
        return videoService.addSubtitle(videoSourceId, request);
    }

    @PutMapping("/subtitles/{id}")
    public SubtitleResponse updateSubtitle(
            @PathVariable Long id,
            @Valid @RequestBody SubtitleRequest request
    ) {
        return videoService.updateSubtitle(id, request);
    }

    @DeleteMapping("/subtitles/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void deleteSubtitle(@PathVariable Long id) {
        videoService.deleteSubtitle(id);
    }
}
