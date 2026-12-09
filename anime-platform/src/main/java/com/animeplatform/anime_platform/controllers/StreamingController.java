package com.animeplatform.anime_platform.controllers;

import com.animeplatform.anime_platform.services.videoStreaming.VideoStreamingService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/streaming")
@RequiredArgsConstructor
public class StreamingController {

    private final VideoStreamingService streamingService;

    @GetMapping("/sources/{id}")
    public ResponseEntity<?> stream(
            @PathVariable Long id,
            @RequestHeader(value = "Range", required = false) String range
    ) {
        return streamingService.stream(id, range);
    }

    @GetMapping("/subtitles/{id}")
    public ResponseEntity<?> subtitle(@PathVariable Long id) {
        return streamingService.streamSubtitle(id);
    }
}
