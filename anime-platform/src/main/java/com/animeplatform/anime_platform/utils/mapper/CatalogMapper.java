package com.animeplatform.anime_platform.utils.mapper;

import com.animeplatform.anime_platform.dtos.EpisodeImageSet;
import com.animeplatform.anime_platform.dtos.EpisodeResponse;
import com.animeplatform.anime_platform.dtos.EpisodeSummaryResponse;
import com.animeplatform.anime_platform.dtos.GenreResponse;
import com.animeplatform.anime_platform.dtos.MediaDetailResponse;
import com.animeplatform.anime_platform.dtos.MediaImageSet;
import com.animeplatform.anime_platform.dtos.MediaSummaryResponse;
import com.animeplatform.anime_platform.dtos.SeasonImageSet;
import com.animeplatform.anime_platform.dtos.SeasonResponse;
import com.animeplatform.anime_platform.dtos.VideoSourceResponse;
import com.animeplatform.anime_platform.models.Episode;
import com.animeplatform.anime_platform.models.Genre;
import com.animeplatform.anime_platform.models.Media;
import com.animeplatform.anime_platform.models.Season;
import org.springframework.stereotype.Component;

import java.util.Comparator;
import java.util.List;

@Component
public class CatalogMapper {

    public MediaSummaryResponse toSummary(Media media, MediaImageSet images) {
        MediaImageSet safeImages = images == null ? MediaImageSet.empty() : images;

        return new MediaSummaryResponse(
                media.getId(),
                media.getTitle(),
                media.getSlug(),
                media.getCategory(),
                media.getFormat(),
                media.getStatus(),
                media.getReleaseYear(),
                media.getMinAge(),
                media.getDurationMinutes(),
                media.getEpisodeDurationMinutes(),
                media.isFeatured(),
                imageUrl(safeImages.poster()),
                imageUrl(safeImages.backdrop())
        );
    }

    public MediaDetailResponse toDetail(
            Media media,
            MediaImageSet images,
            List<SeasonResponse> seasons,
            List<VideoSourceResponse> videos,
            long episodeCount
    ) {
        MediaImageSet safeImages = images == null ? MediaImageSet.empty() : images;

        List<GenreResponse> genres = media.getGenres().stream()
                .sorted(Comparator.comparing(Genre::getName, String.CASE_INSENSITIVE_ORDER))
                .map(this::toGenre)
                .toList();

        return new MediaDetailResponse(
                media.getId(),
                media.getTitle(),
                media.getOriginalTitle(),
                media.getSlug(),
                media.getCategory(),
                media.getFormat(),
                media.getDemographic(),
                media.getSynopsis(),
                media.getReleaseYear(),
                media.getEndYear(),
                media.getStatus(),
                media.getMinAge(),
                media.getDurationMinutes(),
                media.getEpisodeDurationMinutes(),
                media.getCountry(),
                media.getStudio(),
                media.getTrailerUrl(),
                media.isFeatured(),
                imageUrl(safeImages.poster()),
                imageUrl(safeImages.backdrop()),
                safeImages.gallery(),
                genres,
                seasons,
                videos,
                seasons.size(),
                episodeCount
        );
    }

    public SeasonResponse toSeason(
            Season season,
            SeasonImageSet images,
            long episodeCount,
            List<EpisodeResponse> episodes
    ) {
        SeasonImageSet safeImages = images == null ? SeasonImageSet.empty() : images;

        return new SeasonResponse(
                season.getId(),
                season.getSeasonNumber(),
                season.getTitle(),
                season.getSynopsis(),
                season.getReleaseYear(),
                imageUrl(safeImages.poster()),
                imageUrl(safeImages.backdrop()),
                episodeCount,
                episodes
        );
    }

    public EpisodeResponse toEpisode(
            Episode episode,
            EpisodeImageSet images,
            List<VideoSourceResponse> videos
    ) {
        EpisodeImageSet safeImages = images == null ? EpisodeImageSet.empty() : images;

        return new EpisodeResponse(
                episode.getId(),
                episode.getEpisodeNumber(),
                episode.getTitle(),
                episode.getSynopsis(),
                episode.getDurationSeconds(),
                episode.getAirDate(),
                episode.getStatus(),
                imageUrl(safeImages.thumbnail()),
                videos
        );
    }

    public EpisodeSummaryResponse toEpisodeSummary(
            Episode episode,
            EpisodeImageSet images,
            long videoCount
    ) {
        EpisodeImageSet safeImages = images == null ? EpisodeImageSet.empty() : images;

        return new EpisodeSummaryResponse(
                episode.getId(),
                episode.getEpisodeNumber(),
                episode.getTitle(),
                episode.getSynopsis(),
                episode.getDurationSeconds(),
                episode.getAirDate(),
                episode.getStatus(),
                imageUrl(safeImages.thumbnail()),
                videoCount
        );
    }

    public GenreResponse toGenre(Genre genre) {
        return new GenreResponse(
                genre.getId(),
                genre.getName(),
                genre.getSlug(),
                genre.getDescription()
        );
    }

    private String imageUrl(com.animeplatform.anime_platform.dtos.ImageResponse image) {
        return image == null ? null : image.url();
    }
}
