package com.animeplatform.anime_platform.services.storage;

import com.animeplatform.anime_platform.dtos.StorageEntryResponse;
import com.animeplatform.anime_platform.dtos.StorageUploadResponse;
import com.animeplatform.anime_platform.models.Episode;
import com.animeplatform.anime_platform.models.Media;
import com.animeplatform.anime_platform.models.VideoSource;
import org.springframework.web.multipart.MultipartFile;
import java.nio.file.Path;
import java.util.List;
import java.util.Set;
import java.util.regex.Pattern;
public interface StorageService {

    Set<String> VIDEO_EXTENSIONS = Set.of("mp4", "webm", "mkv", "m4v", "mov", "ogv");
    Set<String> SUBTITLE_EXTENSIONS = Set.of("vtt", "srt", "ass", "ssa");
    Pattern UNSAFE_FILENAME = Pattern.compile("[^a-zA-Z0-9._ -]");
    Pattern LANGUAGE_CODE = Pattern.compile("[^a-z0-9-]");
    Pattern SRT_TIMESTAMP = Pattern.compile("(?m)^(\\d{2}:\\d{2}:\\d{2}),(\\d{3}) --> (\\d{2}:\\d{2}:\\d{2}),(\\d{3})(.*)$");

    List<StorageEntryResponse> list(String relativePath);

    StorageEntryResponse createFolder(String relativePath);

    void delete(String relativePath);

    StorageUploadResponse upload(
            String directory,
            MultipartFile file,
            boolean overwrite
    );

    StorageUploadResponse storeVideoForMedia(
            Media media,
            MultipartFile file,
            boolean overwrite
    );

    StorageUploadResponse storeVideoForEpisode(
            Episode episode,
            MultipartFile file,
            boolean overwrite
    );

    StorageUploadResponse storeSubtitleForVideo(
            VideoSource videoSource,
            MultipartFile file,
            String languageCode
    );

    Path resolve(String relativePath);
}
