package com.animeplatform.anime_platform.services.videoStreaming;
import org.springframework.http.ResponseEntity;
import java.util.regex.Pattern;

public interface VideoStreamingService {
    Pattern RANGE_PATTERN = Pattern.compile("^bytes=(\\d*)-(\\d*)$");

    ResponseEntity<?> stream(Long videoSourceId, String rangeHeader);
    ResponseEntity<?> streamSubtitle(Long subtitleId);
}
