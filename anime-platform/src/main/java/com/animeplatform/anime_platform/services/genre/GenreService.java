package com.animeplatform.anime_platform.services.genre;

import com.animeplatform.anime_platform.dtos.GenreRequest;
import com.animeplatform.anime_platform.dtos.GenreResponse;
import java.util.List;

public interface GenreService {

    List<GenreResponse> list();
    GenreResponse getBySlug(String slug);
    GenreResponse create(GenreRequest request);
    GenreResponse update(Long id, GenreRequest request);
    void delete(Long id);
}
