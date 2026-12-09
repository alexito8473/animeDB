package com.animeplatform.anime_platform.services.account.dashboard;

import com.animeplatform.anime_platform.dtos.MediaImageSet;
import com.animeplatform.anime_platform.dtos.MediaSummaryResponse;
import com.animeplatform.anime_platform.dtos.account.AccountSummaryResponse;
import com.animeplatform.anime_platform.dtos.account.RatedMediaResponse;
import com.animeplatform.anime_platform.dtos.account.WatchProgressResponse;
import com.animeplatform.anime_platform.models.Account;
import com.animeplatform.anime_platform.models.Episode;
import com.animeplatform.anime_platform.models.Media;
import com.animeplatform.anime_platform.models.Profile;
import com.animeplatform.anime_platform.models.ProfileListEntry;
import com.animeplatform.anime_platform.models.ProfileMediaRating;
import com.animeplatform.anime_platform.models.ProfileWatchProgress;
import com.animeplatform.anime_platform.models.enums.ProfileListType;
import com.animeplatform.anime_platform.repositories.ProfileListRepository;
import com.animeplatform.anime_platform.repositories.ProfileMediaRatingRepository;
import com.animeplatform.anime_platform.repositories.ProfileWatchProgressRepository;
import com.animeplatform.anime_platform.services.account.profile.AccountProfileService;
import com.animeplatform.anime_platform.services.image.ImageService;
import com.animeplatform.anime_platform.utils.mapper.CatalogMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Map;

@Service
@RequiredArgsConstructor
public class AccountDashboardServiceImpl implements AccountDashboardService {

    private final AccountProfileService profileService;
    private final ProfileListRepository listRepository;
    private final ProfileMediaRatingRepository mediaRatingRepository;
    private final ProfileWatchProgressRepository progressRepository;
    private final ImageService imageService;
    private final CatalogMapper catalogMapper;

    @Override
    @Transactional(readOnly = true)
    public AccountSummaryResponse summary(Account account) {
        Profile profile = profileService.findDefault(account).orElse(null);
        if (profile == null) {
            return new AccountSummaryResponse(
                    account.getId(),
                    account.getAccountName(),
                    account.getEmail(),
                    0,
                    0,
                    0,
                    0
            );
        }

        return new AccountSummaryResponse(
                account.getId(),
                account.getAccountName(),
                account.getEmail(),
                listRepository.countByProfileAndType(profile.getId(), ProfileListType.FAVORITE),
                mediaRatingRepository.countByProfileId(profile.getId()),
                progressRepository.countCompletedEpisodes(profile.getId()),
                progressRepository.countByProfileIdAndCompletedFalseAndPositionSecondsGreaterThan(
                        profile.getId(),
                        0
                )
        );
    }

    @Override
    @Transactional(readOnly = true)
    public List<MediaSummaryResponse> favorites(Account account) {
        Profile profile = profileService.findDefault(account).orElse(null);
        if (profile == null) {
            return List.of();
        }

        List<ProfileListEntry> entries = listRepository.findByProfileAndType(
                profile.getId(),
                ProfileListType.FAVORITE
        );

        List<Long> mediaIds = entries.stream()
                .map(entry -> entry.getId().getMediaId())
                .toList();
        Map<Long, MediaImageSet> images = imageService.imagesForMedia(mediaIds);

        return entries.stream()
                .map(entry -> {
                    Media media = entry.getMedia();
                    return catalogMapper.toSummary(media, images.get(media.getId()));
                })
                .toList();
    }

    @Override
    @Transactional(readOnly = true)
    public List<RatedMediaResponse> ratings(Account account) {
        Profile profile = profileService.findDefault(account).orElse(null);
        if (profile == null) {
            return List.of();
        }

        List<ProfileMediaRating> ratings = mediaRatingRepository
                .findByProfileIdOrderByUpdatedAtDesc(profile.getId());

        List<Long> mediaIds = ratings.stream()
                .map(rating -> rating.getMedia().getId())
                .toList();
        Map<Long, MediaImageSet> images = imageService.imagesForMedia(mediaIds);

        return ratings.stream()
                .map(rating -> new RatedMediaResponse(
                        catalogMapper.toSummary(rating.getMedia(), images.get(rating.getMedia().getId())),
                        rating.getRating(),
                        rating.getUpdatedAt()
                ))
                .toList();
    }

    @Override
    @Transactional(readOnly = true)
    public List<WatchProgressResponse> continueWatching(Account account, int limit) {
        Profile profile = profileService.findDefault(account).orElse(null);
        if (profile == null) {
            return List.of();
        }

        List<ProfileWatchProgress> progress = progressRepository
                .findByProfileIdAndCompletedFalseAndPositionSecondsGreaterThanOrderByUpdatedAtDesc(
                        profile.getId(),
                        0,
                        PageRequest.of(0, safeLimit(limit))
                );

        return toProgressResponses(progress);
    }

    @Override
    @Transactional(readOnly = true)
    public List<WatchProgressResponse> history(Account account, int limit) {
        Profile profile = profileService.findDefault(account).orElse(null);
        if (profile == null) {
            return List.of();
        }

        List<ProfileWatchProgress> progress = progressRepository
                .findByProfileIdOrderByUpdatedAtDesc(
                        profile.getId(),
                        PageRequest.of(0, safeLimit(limit))
                );

        return toProgressResponses(progress);
    }

    private List<WatchProgressResponse> toProgressResponses(List<ProfileWatchProgress> progress) {
        List<Long> mediaIds = progress.stream()
                .map(this::mediaOf)
                .filter(media -> media != null && media.getId() != null)
                .map(Media::getId)
                .distinct()
                .toList();

        Map<Long, MediaImageSet> images = imageService.imagesForMedia(mediaIds);

        return progress.stream()
                .map(item -> {
                    Media media = mediaOf(item);
                    if (media == null) {
                        return null;
                    }

                    Episode episode = item.getEpisode();
                    Integer duration = item.getDurationSeconds();
                    if (duration == null && episode != null) {
                        duration = episode.getDurationSeconds();
                    }
                    int percent = percent(item.getPositionSeconds(), duration);
                    MediaImageSet imageSet = images.get(media.getId());

                    return new WatchProgressResponse(
                            media.getId(),
                            media.getTitle(),
                            media.getSlug(),
                            imageSet == null || imageSet.poster() == null
                                    ? null
                                    : imageSet.poster().url(),
                            episode == null ? null : episode.getId(),
                            episode == null ? null : episode.getSeason().getSeasonNumber(),
                            episode == null ? null : episode.getEpisodeNumber(),
                            episode == null ? null : episode.getTitle(),
                            item.getPositionSeconds(),
                            duration,
                            item.isCompleted(),
                            percent,
                            item.getUpdatedAt()
                    );
                })
                .filter(response -> response != null)
                .toList();
    }

    private Media mediaOf(ProfileWatchProgress progress) {
        if (progress.getEpisode() != null) {
            return progress.getEpisode().getSeason().getMedia();
        }
        return progress.getMedia();
    }

    private int percent(int position, Integer duration) {
        if (duration == null || duration <= 0) {
            return 0;
        }
        return Math.min(100, Math.max(0, (int) Math.round(position * 100.0 / duration)));
    }

    private int safeLimit(int limit) {
        return Math.min(50, Math.max(1, limit));
    }
}
