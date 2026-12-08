package com.animeplatform.anime_platform;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.scheduling.annotation.EnableScheduling;

@SpringBootApplication
@EnableScheduling
public class AnimePlatformApplication {

	public static void main(String[] args) {
		SpringApplication.run(AnimePlatformApplication.class, args);
	}

}
