package com.animeplatform.anime_platform.services.account.recommendation;

import com.animeplatform.anime_platform.dtos.MediaImageSet;
import com.animeplatform.anime_platform.dtos.account.RecommendationResponse;
import com.animeplatform.anime_platform.models.Account;
import com.animeplatform.anime_platform.models.Genre;
import com.animeplatform.anime_platform.models.Media;
import com.animeplatform.anime_platform.models.Profile;
import com.animeplatform.anime_platform.models.ProfileEpisodeRating;
import com.animeplatform.anime_platform.models.ProfileListEntry;
import com.animeplatform.anime_platform.models.ProfileMediaRating;
import com.animeplatform.anime_platform.models.ProfileWatchProgress;
import com.animeplatform.anime_platform.models.enums.ProfileListType;
import com.animeplatform.anime_platform.repositories.MediaRepository;
import com.animeplatform.anime_platform.repositories.ProfileEpisodeRatingRepository;
import com.animeplatform.anime_platform.repositories.ProfileListRepository;
import com.animeplatform.anime_platform.repositories.ProfileMediaRatingRepository;
import com.animeplatform.anime_platform.repositories.ProfileWatchProgressRepository;
import com.animeplatform.anime_platform.services.account.profile.AccountProfileService;
import com.animeplatform.anime_platform.services.admin.catalog.CatalogVersionService;
import com.animeplatform.anime_platform.services.image.ImageService;
import com.animeplatform.anime_platform.utils.mapper.CatalogMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Year;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class AccountRecommendationServiceImpl implements AccountRecommendationService {

    private final AccountProfileService profileService;
    private final ProfileListRepository listRepository;
    private final ProfileMediaRatingRepository mediaRatingRepository;
    private final ProfileEpisodeRatingRepository episodeRatingRepository;
    private final ProfileWatchProgressRepository progressRepository;
    private final MediaRepository mediaRepository;
    private final ImageService imageService;
    private final CatalogMapper catalogMapper;
    private final CatalogVersionService catalogVersionService;

    /**
     * Instantánea local del catálogo usada para puntuar recomendaciones. Se
     * reconstruye solo cuando cambia la versión global del catálogo, de modo
     * que el coste de cargar todos los títulos con sus géneros no se repite en
     * cada petición de cada usuario.
     */
    private volatile CandidatePool candidatePool;

    @Override
    @Transactional(readOnly = true)
    public List<RecommendationResponse> recommendations(Account account, int limit) {
        int safeLimit = Math.min(50, Math.max(1, limit));
        Profile profile = profileService.findDefault(account).orElse(null);

        Map<Long, Double> genreWeights = new HashMap<>();
        Set<Long> excludedMediaIds = new HashSet<>();
        Set<Long> watchedMediaIds = new HashSet<>();
        Set<Long> signalMediaIds = new HashSet<>();

        if (profile != null) {
            collectFavorites(profile, genreWeights, excludedMediaIds);
            collectMediaRatings(profile, genreWeights);
            collectEpisodeRatings(profile, genreWeights);
            collectWatchSignals(profile, genreWeights, watchedMediaIds, signalMediaIds);
            excludedMediaIds.addAll(watchedMediaIds);
        }

        List<Media> candidates = candidatePool();

        List<Candidate> scored = candidates.stream()
                .filter(media -> !excludedMediaIds.contains(media.getId()))
                .map(media -> score(media, genreWeights))
                .filter(candidate -> candidate != null)
                .sorted(Comparator
                        .comparingDouble(Candidate::score)
                        .reversed()
                        .thenComparing(
                                candidate -> candidate.media().getReleaseYear(),
                                Comparator.nullsLast(Comparator.reverseOrder())
                        )
                        .thenComparing(candidate -> candidate.media().getTitle(), String.CASE_INSENSITIVE_ORDER))
                .limit(safeLimit)
                .toList();

        List<Long> mediaIds = scored.stream().map(candidate -> candidate.media().getId()).toList();
        Map<Long, MediaImageSet> images = imageService.imagesForMedia(mediaIds);

        return scored.stream()
                .map(candidate -> new RecommendationResponse(
                        catalogMapper.toSummary(
                                candidate.media(),
                                images.get(candidate.media().getId())
                        ),
                        candidate.score(),
                        candidate.matchedGenres(),
                        reason(candidate.matchedGenres())
                ))
                .toList();
    }

    private List<Media> candidatePool() {
        long version = catalogVersionService.current();
        CandidatePool current = this.candidatePool;
        if (current != null && current.version() == version) {
            return current.media();
        }

        List<Media> media = new ArrayList<>(
                mediaRepository.findAllWithGenres().stream()
                        .collect(Collectors.toMap(
                                Media::getId,
                                item -> item,
                                (first, ignored) -> first,
                                LinkedHashMap::new
                        ))
                        .values()
        );
        List<Media> snapshot = List.copyOf(media);
        this.candidatePool = new CandidatePool(version, snapshot);
        return snapshot;
    }

    private void collectFavorites(
            Profile profile,
            Map<Long, Double> genreWeights,
            Set<Long> excludedMediaIds
    ) {
        for (ProfileListEntry entry : listRepository.findByProfileAndType(
                profile.getId(),
                ProfileListType.FAVORITE
        )) {
            Media media = entry.getMedia();
            excludedMediaIds.add(media.getId());
            addGenres(media, 3.0, genreWeights);
        }
    }

    private void collectMediaRatings(Profile profile, Map<Long, Double> genreWeights) {
        for (ProfileMediaRating rating : mediaRatingRepository.findByProfileIdOrderByUpdatedAtDesc(profile.getId())) {
            if (rating.getRating() >= 3) {
                addGenres(rating.getMedia(), rating.getRating().doubleValue(), genreWeights);
            }
        }
    }

    private void collectEpisodeRatings(Profile profile, Map<Long, Double> genreWeights) {
        for (ProfileEpisodeRating rating : episodeRatingRepository.findByProfileIdOrderByUpdatedAtDesc(profile.getId())) {
            if (rating.getRating() >= 3) {
                addGenres(
                        rating.getEpisode().getSeason().getMedia(),
                        rating.getRating() * 0.5,
                        genreWeights
                );
            }
        }
    }

    private void collectWatchSignals(
            Profile profile,
            Map<Long, Double> genreWeights,
            Set<Long> watchedMediaIds,
            Set<Long> signalMediaIds
    ) {
        List<ProfileWatchProgress> progress = progressRepository
                .findByProfileIdOrderByUpdatedAtDesc(profile.getId(), PageRequest.of(0, 200));

        for (ProfileWatchProgress item : progress) {
            Media media = item.getEpisode() != null
                    ? item.getEpisode().getSeason().getMedia()
                    : item.getMedia();
            if (media == null) {
                continue;
            }

            if (item.isCompleted()) {
                if (item.getEpisode() == null) {
                    watchedMediaIds.add(media.getId());
                }
                if (signalMediaIds.add(media.getId())) {
                    addGenres(media, item.getEpisode() == null ? 2.0 : 0.75, genreWeights);
                }
            } else if (item.getPositionSeconds() > 0) {
                addGenres(media, 0.25, genreWeights);
            }
        }
    }

    private void addGenres(Media media, double weight, Map<Long, Double> genreWeights) {
        if (media == null || media.getGenres() == null) {
            return;
        }
        for (Genre genre : media.getGenres()) {
            genreWeights.merge(genre.getId(), weight, Double::sum);
        }
    }

    private Candidate score(Media media, Map<Long, Double> genreWeights) {
        if (genreWeights.isEmpty()) {
            double fallback = (media.isFeatured() ? 1.0 : 0.0)
                    + recencyBonus(media.getReleaseYear());
            return new Candidate(media, fallback, List.of());
        }

        double score = 0;
        List<GenreWeight> matches = new ArrayList<>();

        for (Genre genre : media.getGenres()) {
            Double weight = genreWeights.get(genre.getId());
            if (weight != null && weight > 0) {
                score += weight;
                matches.add(new GenreWeight(genre.getName(), weight));
            }
        }

        if (score <= 0) {
            return null;
        }

        score += media.isFeatured() ? 0.35 : 0;
        score += recencyBonus(media.getReleaseYear());

        List<String> matchedGenres = matches.stream()
                .sorted(Comparator.comparingDouble(GenreWeight::weight).reversed()
                        .thenComparing(GenreWeight::name, String.CASE_INSENSITIVE_ORDER))
                .limit(3)
                .map(GenreWeight::name)
                .toList();

        return new Candidate(media, score, matchedGenres);
    }

    private double recencyBonus(Integer releaseYear) {
        if (releaseYear == null) {
            return 0;
        }
        return releaseYear >= Year.now().getValue() - 3 ? 0.2 : 0;
    }

    private String reason(List<String> matchedGenres) {
        if (matchedGenres.isEmpty()) {
            return "Destacado en AnimeDB";
        }
        return "Porque te gusta " + String.join(" y ", matchedGenres);
    }

    private record Candidate(Media media, double score, List<String> matchedGenres) {
    }

    private record CandidatePool(long version, List<Media> media) {
    }

    private record GenreWeight(String name, double weight) {
    }
}
