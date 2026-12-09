package com.animeplatform.anime_platform.controllers.admin;

import com.animeplatform.anime_platform.dtos.SubtitleRequest;
import com.animeplatform.anime_platform.dtos.SubtitleResponse;
import com.animeplatform.anime_platform.dtos.VideoSourceRequest;
import com.animeplatform.anime_platform.dtos.VideoSourceResponse;
import com.animeplatform.anime_platform.services.video.VideoService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

@RestController
@RequestMapping("/api/admin")
@RequiredArgsConstructor
public class AdminVideoController {

    private final VideoService videoService;

    @PostMapping("/media/{mediaId}/videos")
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasAuthority('CONTENT_CREATE')")
    public VideoSourceResponse createForMedia(
            @PathVariable Long mediaId,
            @Valid @RequestBody VideoSourceRequest request
    ) {
        return videoService.createForMedia(mediaId, request);
    }

    @PostMapping("/episodes/{episodeId}/videos")
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasAuthority('CONTENT_CREATE')")
    public VideoSourceResponse createForEpisode(
            @PathVariable Long episodeId,
            @Valid @RequestBody VideoSourceRequest request
    ) {
        return videoService.createForEpisode(episodeId, request);
    }

    @PostMapping(value = "/media/{mediaId}/videos/upload",
            consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasAuthority('CONTENT_CREATE') and hasAuthority('STORAGE_WRITE')")
    public VideoSourceResponse uploadForMedia(
            @PathVariable Long mediaId,
            @RequestParam(required = false) String label,
            @RequestParam(required = false) String quality,
            @RequestParam(required = false) String audioLanguage,
            @RequestParam(required = false) Boolean primary,
            @RequestParam(defaultValue = "false") boolean overwrite,
            @RequestPart("file") MultipartFile file
    ) {
        return videoService.uploadForMedia(
                mediaId, file, label, quality, audioLanguage, primary, overwrite);
    }

    @PostMapping(value = "/episodes/{episodeId}/videos/upload",
            consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasAuthority('CONTENT_CREATE') and hasAuthority('STORAGE_WRITE')")
    public VideoSourceResponse uploadForEpisode(
            @PathVariable Long episodeId,
            @RequestParam(required = false) String label,
            @RequestParam(required = false) String quality,
            @RequestParam(required = false) String audioLanguage,
            @RequestParam(required = false) Boolean primary,
            @RequestParam(defaultValue = "false") boolean overwrite,
            @RequestPart("file") MultipartFile file
    ) {
        return videoService.uploadForEpisode(
                episodeId, file, label, quality, audioLanguage, primary, overwrite);
    }

    @PutMapping("/videos/{id}")
    @PreAuthorize("hasAuthority('CONTENT_UPDATE')")
    public VideoSourceResponse update(
            @PathVariable Long id,
            @Valid @RequestBody VideoSourceRequest request
    ) {
        return videoService.update(id, request);
    }

    @DeleteMapping("/videos/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @PreAuthorize("hasAuthority('CONTENT_DELETE')")
    public void delete(@PathVariable Long id) {
        videoService.delete(id);
    }

    @PostMapping("/videos/{videoSourceId}/subtitles")
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasAuthority('CONTENT_CREATE')")
    public SubtitleResponse addSubtitle(
            @PathVariable Long videoSourceId,
            @Valid @RequestBody SubtitleRequest request
    ) {
        return videoService.addSubtitle(videoSourceId, request);
    }

    @PostMapping(value = "/videos/{videoSourceId}/subtitles/upload",
            consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasAuthority('CONTENT_CREATE') and hasAuthority('STORAGE_WRITE')")
    public SubtitleResponse uploadSubtitle(
            @PathVariable Long videoSourceId,
            @RequestParam String languageCode,
            @RequestParam(required = false) String label,
            @RequestParam(required = false) Boolean defaultSubtitle,
            @RequestPart("file") MultipartFile file
    ) {
        return videoService.uploadSubtitle(
                videoSourceId, file, languageCode, label, defaultSubtitle);
    }

    @PutMapping("/subtitles/{id}")
    @PreAuthorize("hasAuthority('CONTENT_UPDATE')")
    public SubtitleResponse updateSubtitle(
            @PathVariable Long id,
            @Valid @RequestBody SubtitleRequest request
    ) {
        return videoService.updateSubtitle(id, request);
    }

    @DeleteMapping("/subtitles/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @PreAuthorize("hasAuthority('CONTENT_DELETE')")
    public void deleteSubtitle(@PathVariable Long id) {
        videoService.deleteSubtitle(id);
    }
}
