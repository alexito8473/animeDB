package com.animeplatform.anime_platform.config;

import io.swagger.v3.oas.models.OpenAPI;
import io.swagger.v3.oas.models.info.Contact;
import io.swagger.v3.oas.models.info.Info;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class OpenApiConfig {

    @Bean
    public OpenAPI animePlatformOpenAPI() {
        return new OpenAPI()
                .info(new Info()
                        .title("AnimeDB API")
                        .version("2.0.0")
                        .description("Catálogo de anime, dibujos, live action, temporadas, episodios, imágenes y vídeo.")
                        .contact(new Contact().name("AnimeDB")));
    }
}
