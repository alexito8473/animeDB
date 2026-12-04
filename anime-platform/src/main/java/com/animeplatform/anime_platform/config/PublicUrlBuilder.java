package com.animeplatform.anime_platform.config;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

@Component
public class PublicUrlBuilder {

    private final String baseUrl;

    public PublicUrlBuilder(@Value("${app.public-base-url:}") String baseUrl) {
        this.baseUrl = baseUrl == null || baseUrl.isBlank()
                ? ""
                : baseUrl.replaceAll("/+$", "");
    }

    public String image(Long imageId) {
        return imageId == null ? null : baseUrl + "/api/images/" + imageId;
    }

    public String stream(Long videoSourceId) {
        return videoSourceId == null ? null : baseUrl + "/api/streaming/sources/" + videoSourceId;
    }

    public String subtitle(Long subtitleId) {
        return subtitleId == null ? null : baseUrl + "/api/streaming/subtitles/" + subtitleId;
    }
}
