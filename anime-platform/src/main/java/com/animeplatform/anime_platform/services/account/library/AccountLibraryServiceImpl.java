package com.animeplatform.anime_platform.services.account.library;

import com.animeplatform.anime_platform.config.exceptions.BadRequestException;
import com.animeplatform.anime_platform.config.exceptions.ResourceNotFoundException;
import com.animeplatform.anime_platform.dtos.account.AccountProgressRequest;
import com.animeplatform.anime_platform.dtos.account.EpisodeUserStateResponse;
import com.animeplatform.anime_platform.dtos.account.MediaUserStateResponse;
import com.animeplatform.anime_platform.dtos.account.SeasonUserStateResponse;
import com.animeplatform.anime_platform.models.Account;
import com.animeplatform.anime_platform.models.Episode;
import com.animeplatform.anime_platform.models.Media;
import com.animeplatform.anime_platform.models.Profile;
import com.animeplatform.anime_platform.models.ProfileEpisodeRating;
import com.animeplatform.anime_platform.models.ProfileListEntry;
import com.animeplatform.anime_platform.models.ProfileListId;
import com.animeplatform.anime_platform.models.ProfileMediaRating;
import com.animeplatform.anime_platform.models.ProfileSeasonWatch;
import com.animeplatform.anime_platform.models.ProfileWatchProgress;
import com.animeplatform.anime_platform.models.Season;
import com.animeplatform.anime_platform.models.enums.ProfileListType;
import com.animeplatform.anime_platform.repositories.EpisodeRepository;
import com.animeplatform.anime_platform.repositories.MediaRepository;
import com.animeplatform.anime_platform.repositories.ProfileEpisodeRatingRepository;
import com.animeplatform.anime_platform.repositories.ProfileListRepository;
import com.animeplatform.anime_platform.repositories.ProfileMediaRatingRepository;
import com.animeplatform.anime_platform.repositories.ProfileSeasonWatchRepository;
import com.animeplatform.anime_platform.repositories.ProfileWatchProgressRepository;
import com.animeplatform.anime_platform.repositories.SeasonRepository;
import com.animeplatform.anime_platform.services.account.profile.AccountProfileService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.function.Function;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class AccountLibraryServiceImpl implements AccountLibraryService {

    private final MediaRepository mediaRepository;
    private final SeasonRepository seasonRepository;
    private final EpisodeRepository episodeRepository;
    private final ProfileListRepository listRepository;
    private final ProfileWatchProgressRepository progressRepository;
    private final ProfileMediaRatingRepository mediaRatingRepository;
    private final ProfileEpisodeRatingRepository episodeRatingRepository;
    private final ProfileSeasonWatchRepository seasonWatchRepository;
    private final AccountProfileService profileService;

    @Override
    @Transactional
    public MediaUserStateResponse getState(Account account, String mediaSlug) {
        Profile profile = profileService.getOrCreateDefault(account);
        return buildState(profile, requireMedia(mediaSlug));
    }

    @Override
    @Transactional
    public MediaUserStateResponse setFavorite(Account account, String mediaSlug, boolean favorite) {
        Profile profile = profileService.getOrCreateDefault(account);
        Media media = requireMedia(mediaSlug);

        Optional<ProfileListEntry> existing = listRepository.findByProfileMediaAndType(
                profile.getId(),
                media.getId(),
                ProfileListType.FAVORITE
        );

        if (favorite && existing.isEmpty()) {
            ProfileListEntry entry = new ProfileListEntry();
            entry.setId(new ProfileListId(profile.getId(), media.getId(), ProfileListType.FAVORITE));
            entry.setProfile(profile);
            entry.setMedia(media);
            listRepository.save(entry);
        } else if (!favorite) {
            existing.ifPresent(listRepository::delete);
        }

        return buildState(profile, media);
    }

    @Override
    @Transactional
    public MediaUserStateResponse setMediaRating(Account account, String mediaSlug, Integer rating) {
        Profile profile = profileService.getOrCreateDefault(account);
        Media media = requireMedia(mediaSlug);
        validateRating(rating);

        Optional<ProfileMediaRating> existing = mediaRatingRepository
                .findByProfileIdAndMediaId(profile.getId(), media.getId());

        if (rating == null) {
            existing.ifPresent(mediaRatingRepository::delete);
        } else {
            ProfileMediaRating value = existing.orElseGet(ProfileMediaRating::new);
            value.setProfile(profile);
            value.setMedia(media);
            value.setRating(rating);
            mediaRatingRepository.save(value);
        }

        return buildState(profile, media);
    }

    @Override
    @Transactional
    public MediaUserStateResponse setEpisodeRating(Account account, Long episodeId, Integer rating) {
        Profile profile = profileService.getOrCreateDefault(account);
        Episode episode = requireEpisode(episodeId);
        validateRating(rating);

        Optional<ProfileEpisodeRating> existing = episodeRatingRepository
                .findByProfileIdAndEpisodeId(profile.getId(), episodeId);

        if (rating == null) {
            existing.ifPresent(episodeRatingRepository::delete);
        } else {
            ProfileEpisodeRating value = existing.orElseGet(ProfileEpisodeRating::new);
            value.setProfile(profile);
            value.setEpisode(episode);
            value.setRating(rating);
            episodeRatingRepository.save(value);
        }

        return buildState(profile, episode.getSeason().getMedia());
    }

    @Override
    @Transactional
    public MediaUserStateResponse setMediaWatched(Account account, String mediaSlug, boolean watched) {
        Profile profile = profileService.getOrCreateDefault(account);
        Media media = requireMedia(mediaSlug);

        if (watched) {
            markMediaCompleted(profile, media);
        } else {
            progressRepository.findByProfileIdAndMediaId(profile.getId(), media.getId())
                    .ifPresent(progressRepository::delete);
            seasonWatchRepository.deleteAll(
                    seasonWatchRepository.findByProfileAndMedia(profile.getId(), media.getId())
            );

            for (ProfileWatchProgress progress : progressRepository
                    .findByProfileAndEpisodesOfMedia(profile.getId(), media.getId())) {
                progress.setCompleted(false);
                progressRepository.save(progress);
            }
        }

        return buildState(profile, media);
    }

    @Override
    @Transactional
    public MediaUserStateResponse setSeasonWatched(
            Account account,
            String mediaSlug,
            int seasonNumber,
            boolean watched
    ) {
        Profile profile = profileService.getOrCreateDefault(account);
        Media media = requireMedia(mediaSlug);
        Season season = seasonRepository.findByMediaIdAndSeasonNumber(media.getId(), seasonNumber)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró esa temporada"));

        if (watched) {
            upsertSeasonWatch(profile, season, true);
            for (Episode episode : episodeRepository.findBySeasonIdOrderByEpisodeNumberAsc(season.getId())) {
                markEpisodeCompleted(profile, episode);
            }
        } else {
            seasonWatchRepository.deleteByProfileIdAndSeasonId(profile.getId(), season.getId());
            for (ProfileWatchProgress progress : progressRepository
                    .findByProfileAndSeason(profile.getId(), season.getId())) {
                progress.setCompleted(false);
                progressRepository.save(progress);
            }
        }

        return buildState(profile, media);
    }

    @Override
    @Transactional
    public MediaUserStateResponse setEpisodeWatched(Account account, Long episodeId, boolean watched) {
        Profile profile = profileService.getOrCreateDefault(account);
        Episode episode = requireEpisode(episodeId);

        if (watched) {
            markEpisodeCompleted(profile, episode);
        } else {
            progressRepository.findByProfileIdAndEpisodeId(profile.getId(), episodeId)
                    .ifPresent(progressRepository::delete);
        }

        return buildState(profile, episode.getSeason().getMedia());
    }

    @Override
    @Transactional
    public MediaUserStateResponse updateProgress(Account account, AccountProgressRequest request) {
        Profile profile = profileService.getOrCreateDefault(account);

        Media media;
        ProfileWatchProgress progress;
        Integer duration;

        if (request.episodeId() != null) {
            Episode episode = requireEpisode(request.episodeId());
            media = episode.getSeason().getMedia();
            progress = progressRepository
                    .findByProfileIdAndEpisodeId(profile.getId(), episode.getId())
                    .orElseGet(ProfileWatchProgress::new);
            progress.setProfile(profile);
            progress.setEpisode(episode);
            progress.setMedia(null);
            duration = request.durationSeconds() != null
                    ? request.durationSeconds()
                    : episode.getDurationSeconds();
        } else {
            media = mediaRepository.findById(request.mediaId())
                    .orElseThrow(() -> new ResourceNotFoundException("No se encontró ese título"));
            progress = progressRepository
                    .findByProfileIdAndMediaId(profile.getId(), media.getId())
                    .orElseGet(ProfileWatchProgress::new);
            progress.setProfile(profile);
            progress.setMedia(media);
            progress.setEpisode(null);
            duration = request.durationSeconds() != null
                    ? request.durationSeconds()
                    : minutesToSeconds(media.getDurationMinutes());
        }

        int position = Math.max(0, request.positionSeconds());
        boolean completed = Boolean.TRUE.equals(request.completed());

        if (duration != null && duration > 0 && position >= duration - 5) {
            completed = true;
        }
        if (completed && duration != null && duration > 0) {
            position = duration;
        }

        if (!completed && position == 0) {
            if (progress.getId() != null) {
                progressRepository.delete(progress);
            }
            return buildState(profile, media);
        }

        progress.setPositionSeconds(position);
        progress.setDurationSeconds(duration);
        progress.setCompleted(completed);
        progressRepository.save(progress);

        return buildState(profile, media);
    }

    private MediaUserStateResponse buildState(Profile profile, Media media) {
        List<Season> seasons = seasonRepository.findByMediaIdOrderBySeasonNumberAsc(media.getId());
        List<Episode> episodes = episodeRepository.findByMediaIdOrderBySeasonAndEpisode(media.getId());

        Map<Long, ProfileWatchProgress> progressByEpisode = progressRepository
                .findByProfileAndEpisodesOfMedia(profile.getId(), media.getId())
                .stream()
                .filter(progress -> progress.getEpisode() != null)
                .collect(Collectors.toMap(
                        progress -> progress.getEpisode().getId(),
                        Function.identity(),
                        (first, ignored) -> first
                ));

        Map<Long, ProfileEpisodeRating> ratingByEpisode = episodeRatingRepository
                .findByProfileAndEpisodesOfMedia(profile.getId(), media.getId())
                .stream()
                .collect(Collectors.toMap(
                        rating -> rating.getEpisode().getId(),
                        Function.identity(),
                        (first, ignored) -> first
                ));

        Map<Long, ProfileSeasonWatch> watchBySeason = seasonWatchRepository
                .findByProfileAndMedia(profile.getId(), media.getId())
                .stream()
                .collect(Collectors.toMap(
                        watch -> watch.getSeason().getId(),
                        Function.identity(),
                        (first, ignored) -> first
                ));

        List<EpisodeUserStateResponse> episodeStates = episodes.stream()
                .map(episode -> {
                    ProfileWatchProgress progress = progressByEpisode.get(episode.getId());
                    ProfileEpisodeRating rating = ratingByEpisode.get(episode.getId());
                    return new EpisodeUserStateResponse(
                            episode.getId(),
                            episode.getEpisodeNumber(),
                            progress == null ? 0 : progress.getPositionSeconds(),
                            progress == null ? episode.getDurationSeconds() : progress.getDurationSeconds(),
                            progress != null && progress.isCompleted(),
                            rating == null ? null : rating.getRating()
                    );
                })
                .toList();

        Map<Long, List<Episode>> episodesBySeason = episodes.stream()
                .collect(Collectors.groupingBy(episode -> episode.getSeason().getId()));

        List<SeasonUserStateResponse> seasonStates = seasons.stream()
                .map(season -> {
                    List<Episode> seasonEpisodes = episodesBySeason.getOrDefault(season.getId(), List.of());
                    boolean allCompleted = !seasonEpisodes.isEmpty() && seasonEpisodes.stream()
                            .allMatch(episode -> {
                                ProfileWatchProgress progress = progressByEpisode.get(episode.getId());
                                return progress != null && progress.isCompleted();
                            });
                    ProfileSeasonWatch watch = watchBySeason.get(season.getId());
                    boolean watched = allCompleted || (watch != null && watch.isCompleted());
                    return new SeasonUserStateResponse(season.getSeasonNumber(), watched);
                })
                .toList();

        boolean allEpisodesCompleted = !episodes.isEmpty() && episodes.stream()
                .allMatch(episode -> {
                    ProfileWatchProgress progress = progressByEpisode.get(episode.getId());
                    return progress != null && progress.isCompleted();
                });

        ProfileWatchProgress mediaProgress = progressRepository
                .findByProfileIdAndMediaId(profile.getId(), media.getId())
                .orElse(null);

        boolean watched = allEpisodesCompleted
                || (mediaProgress != null && mediaProgress.isCompleted());

        Integer rating = mediaRatingRepository
                .findByProfileIdAndMediaId(profile.getId(), media.getId())
                .map(ProfileMediaRating::getRating)
                .orElse(null);

        boolean favorite = listRepository.findByProfileMediaAndType(
                profile.getId(),
                media.getId(),
                ProfileListType.FAVORITE
        ).isPresent();

        return new MediaUserStateResponse(
                media.getId(),
                favorite,
                rating,
                watched,
                mediaProgress == null ? 0 : mediaProgress.getPositionSeconds(),
                episodeStates,
                seasonStates
        );
    }

    private void markMediaCompleted(Profile profile, Media media) {
        Integer duration = minutesToSeconds(media.getDurationMinutes());
        ProfileWatchProgress progress = progressRepository
                .findByProfileIdAndMediaId(profile.getId(), media.getId())
                .orElseGet(ProfileWatchProgress::new);
        progress.setProfile(profile);
        progress.setMedia(media);
        progress.setEpisode(null);
        progress.setPositionSeconds(duration == null ? 0 : duration);
        progress.setDurationSeconds(duration);
        progress.setCompleted(true);
        progressRepository.save(progress);

        for (Season season : seasonRepository.findByMediaIdOrderBySeasonNumberAsc(media.getId())) {
            upsertSeasonWatch(profile, season, true);
        }

        for (Episode episode : episodeRepository.findByMediaIdOrderBySeasonAndEpisode(media.getId())) {
            markEpisodeCompleted(profile, episode);
        }
    }

    private void markEpisodeCompleted(Profile profile, Episode episode) {
        ProfileWatchProgress progress = progressRepository
                .findByProfileIdAndEpisodeId(profile.getId(), episode.getId())
                .orElseGet(ProfileWatchProgress::new);
        progress.setProfile(profile);
        progress.setEpisode(episode);
        progress.setMedia(null);
        progress.setPositionSeconds(episode.getDurationSeconds() == null ? 0 : episode.getDurationSeconds());
        progress.setDurationSeconds(episode.getDurationSeconds());
        progress.setCompleted(true);
        progressRepository.save(progress);
    }

    private void upsertSeasonWatch(Profile profile, Season season, boolean completed) {
        ProfileSeasonWatch watch = seasonWatchRepository
                .findByProfileIdAndSeasonId(profile.getId(), season.getId())
                .orElseGet(ProfileSeasonWatch::new);
        watch.setProfile(profile);
        watch.setSeason(season);
        watch.setCompleted(completed);
        seasonWatchRepository.save(watch);
    }

    private Media requireMedia(String slug) {
        return mediaRepository.findBySlug(slug)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró ese título"));
    }

    private Episode requireEpisode(Long episodeId) {
        return episodeRepository.findById(episodeId)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró ese episodio"));
    }

    private void validateRating(Integer rating) {
        if (rating != null && (rating < 1 || rating > 5)) {
            throw new BadRequestException("La valoración debe estar entre 1 y 5");
        }
    }

    private Integer minutesToSeconds(Integer minutes) {
        return minutes == null || minutes <= 0 ? null : minutes * 60;
    }
}
