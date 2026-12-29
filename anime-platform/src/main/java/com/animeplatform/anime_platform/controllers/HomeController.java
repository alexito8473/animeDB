package com.animeplatform.anime_platform.controllers;

import com.animeplatform.anime_platform.dtos.HomeResponse;
import com.animeplatform.anime_platform.services.home.HomeService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/home")
@RequiredArgsConstructor
public class HomeController {

    private final HomeService homeService;

    @GetMapping
    public HomeResponse home(
            @RequestParam(defaultValue = "12") int limit
    ) {
        return homeService.home(limit);
    }
}
