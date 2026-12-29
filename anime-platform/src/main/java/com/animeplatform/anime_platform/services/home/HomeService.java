package com.animeplatform.anime_platform.services.home;

import com.animeplatform.anime_platform.dtos.HomeResponse;

public interface HomeService {

    HomeResponse home(int limit);
}
