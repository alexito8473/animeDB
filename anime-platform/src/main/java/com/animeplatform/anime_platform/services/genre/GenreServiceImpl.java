package com.animeplatform.anime_platform.services.genre;

import com.animeplatform.anime_platform.config.exceptions.ConflictException;
import com.animeplatform.anime_platform.config.exceptions.ResourceNotFoundException;
import com.animeplatform.anime_platform.dtos.GenreRequest;
import com.animeplatform.anime_platform.dtos.GenreResponse;
import com.animeplatform.anime_platform.models.Genre;
import com.animeplatform.anime_platform.repositories.GenreRepository;
import com.animeplatform.anime_platform.services.slug.SlugService;
import com.animeplatform.anime_platform.services.admin.catalog.CatalogVersionService;
import com.animeplatform.anime_platform.utils.mapper.CatalogMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.cache.annotation.Cacheable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

@Service
@RequiredArgsConstructor
public class GenreServiceImpl implements GenreService {

    private final GenreRepository genreRepository;
    private final SlugService slugService;
    private final CatalogMapper mapper;
    private final CatalogVersionService catalogVersionService;

    @Transactional(readOnly = true)
    @Cacheable(cacheNames = "catalog:genres", key = "@catalogVersionService.current()")
    public List<GenreResponse> list() {
        return genreRepository.findAllByOrderByNameAsc().stream()
                .map(mapper::toGenre)
                .toList();
    }

    @Transactional(readOnly = true)
    public GenreResponse getBySlug(String slug) {
        return mapper.toGenre(findBySlug(slug));
    }

    @Transactional
    public GenreResponse create(GenreRequest request) {
        String name = request.name().trim();

        if (genreRepository.existsByNameIgnoreCase(name)) {
            throw new ConflictException("Ya existe un género con ese nombre");
        }

        Genre genre = new Genre();
        apply(genre, request, name);

        GenreResponse response = mapper.toGenre(genreRepository.save(genre));
        catalogVersionService.bump();
        return response;
    }

    @Transactional
    public GenreResponse update(Long id, GenreRequest request) {
        Genre genre = findById(id);
        String name = request.name().trim();

        if (genreRepository.existsByNameIgnoreCaseAndIdNot(name, id)) {
            throw new ConflictException("Ya existe un género con ese nombre");
        }

        apply(genre, request, name);
        GenreResponse response = mapper.toGenre(genreRepository.save(genre));
        catalogVersionService.bump();
        return response;
    }

    @Transactional
    public void delete(Long id) {
        Genre genre = findById(id);
        genreRepository.delete(genre);
        catalogVersionService.bump();
    }

    private void apply(Genre genre, GenreRequest request, String name) {
        genre.setName(name);

        String slugSource = request.slug() != null && !request.slug().isBlank()
                ? request.slug()
                : name;
        genre.setSlug(slugService.uniqueGenreSlug(slugSource, genre.getId()));

        String description = request.description() == null ? null : request.description().trim();
        genre.setDescription(description == null || description.isEmpty() ? null : description);
    }

    private Genre findBySlug(String slug) {
        return genreRepository.findBySlug(slug)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró el género: " + slug));
    }

    private Genre findById(Long id) {
        return genreRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró el género " + id));
    }
}
