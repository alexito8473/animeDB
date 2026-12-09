package com.animeplatform.anime_platform.services.season;


import com.animeplatform.anime_platform.dtos.EpisodeRequest;
import com.animeplatform.anime_platform.dtos.EpisodeResponse;
import com.animeplatform.anime_platform.dtos.EpisodeSummaryResponse;
import com.animeplatform.anime_platform.dtos.SeasonRequest;
import com.animeplatform.anime_platform.dtos.SeasonResponse;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import java.util.List;

public interface SeasonService {

    List<SeasonResponse> listByMediaSlug(String mediaSlug);

    SeasonResponse getSeason(String mediaSlug, int seasonNumber);
    List<EpisodeResponse> listEpisodes(String mediaSlug, int seasonNumber);
    EpisodeResponse getEpisode(String mediaSlug, int seasonNumber, int episodeNumber);
    Page<EpisodeSummaryResponse> pageEpisodes(
            String mediaSlug,
            int seasonNumber,
            String search,
            Pageable pageable
    );
    Page<EpisodeSummaryResponse> pageEpisodesForSeason(
            Long seasonId,
            String search,
            Pageable pageable
    );
    EpisodeResponse getEpisodeById(Long episodeId);
    SeasonResponse getSeasonById(Long seasonId);
    SeasonResponse createSeason(Long mediaId, SeasonRequest request);
    SeasonResponse updateSeason(Long seasonId, SeasonRequest request);
    void deleteSeason(Long seasonId);
    EpisodeResponse createEpisode(Long seasonId, EpisodeRequest request);
    EpisodeResponse updateEpisode(Long episodeId, EpisodeRequest request);
    void deleteEpisode(Long episodeId);
}
