package com.animeplatform.anime_platform.services.admin.catalog;

public interface CatalogVersionService {

    String KEY = "animedb:catalog:version";

    long current();

    long bump();
}
