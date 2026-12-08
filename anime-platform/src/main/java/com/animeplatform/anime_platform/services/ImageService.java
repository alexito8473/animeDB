package com.animeplatform.anime_platform.services;

import com.animeplatform.anime_platform.config.PublicUrlBuilder;
import com.animeplatform.anime_platform.config.exceptions.BadRequestException;
import com.animeplatform.anime_platform.config.exceptions.ResourceNotFoundException;
import com.animeplatform.anime_platform.dtos.EpisodeImageSet;
import com.animeplatform.anime_platform.dtos.ImageBase64Request;
import com.animeplatform.anime_platform.dtos.ImageResponse;
import com.animeplatform.anime_platform.dtos.MediaImageSet;
import com.animeplatform.anime_platform.dtos.ProfileImageSet;
import com.animeplatform.anime_platform.dtos.SeasonImageSet;
import com.animeplatform.anime_platform.models.Episode;
import com.animeplatform.anime_platform.models.ImageAsset;
import com.animeplatform.anime_platform.models.Media;
import com.animeplatform.anime_platform.models.Profile;
import com.animeplatform.anime_platform.models.Season;
import com.animeplatform.anime_platform.models.enums.ImageOwnerType;
import com.animeplatform.anime_platform.models.enums.ImageType;
import com.animeplatform.anime_platform.repositories.EpisodeRepository;
import com.animeplatform.anime_platform.repositories.ImageAssetRepository;
import com.animeplatform.anime_platform.repositories.MediaRepository;
import com.animeplatform.anime_platform.repositories.ProfileRepository;
import com.animeplatform.anime_platform.repositories.SeasonRepository;
import com.animeplatform.anime_platform.services.admin.CatalogVersionService;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

import javax.imageio.ImageIO;
import java.awt.Dimension;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.util.ArrayList;
import java.util.Base64;
import java.util.Collection;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

@Service
@RequiredArgsConstructor
public class ImageService {

    private final ImageAssetRepository imageAssetRepository;
    private final MediaRepository mediaRepository;
    private final SeasonRepository seasonRepository;
    private final EpisodeRepository episodeRepository;
    private final ProfileRepository profileRepository;
    private final PublicUrlBuilder urlBuilder;
    private final CatalogVersionService catalogVersionService;

    @Value("${app.images.max-bytes:15728640}")
    private long maxImageBytes;

    // ============================================================
    // LECTURA DE METADATOS
    // ============================================================

    @Transactional(readOnly = true)
    public MediaImageSet imagesForMedia(Long mediaId) {
        return imagesForMedia(List.of(mediaId)).getOrDefault(mediaId, MediaImageSet.empty());
    }

    @Transactional(readOnly = true)
    public Map<Long, MediaImageSet> imagesForMedia(Collection<Long> mediaIds) {
        if (mediaIds == null || mediaIds.isEmpty()) {
            return Map.of();
        }

        List<ImageAssetRepository.ImageMetadata> rows =
                imageAssetRepository.findMetadataByMediaIds(mediaIds);

        Map<Long, ImageResponse> posters = new HashMap<>();
        Map<Long, ImageResponse> backdrops = new HashMap<>();
        Map<Long, List<ImageResponse>> galleries = new HashMap<>();

        for (ImageAssetRepository.ImageMetadata row : rows) {
            ImageResponse image = toResponse(row);
            Long ownerId = row.getOwnerId();

            switch (row.getImageType()) {
                case POSTER -> posters.putIfAbsent(ownerId, image);
                case BACKDROP -> backdrops.putIfAbsent(ownerId, image);
                case GALLERY -> galleries.computeIfAbsent(ownerId, key -> new ArrayList<>()).add(image);
                default -> {
                }
            }
        }

        Map<Long, MediaImageSet> result = new LinkedHashMap<>();
        for (Long mediaId : mediaIds) {
            result.put(mediaId, new MediaImageSet(
                    posters.get(mediaId),
                    backdrops.get(mediaId),
                    List.copyOf(galleries.getOrDefault(mediaId, List.of()))
            ));
        }
        return result;
    }

    @Transactional(readOnly = true)
    public SeasonImageSet imagesForSeason(Long seasonId) {
        return imagesForSeasons(List.of(seasonId)).getOrDefault(seasonId, SeasonImageSet.empty());
    }

    @Transactional(readOnly = true)
    public Map<Long, SeasonImageSet> imagesForSeasons(Collection<Long> seasonIds) {
        if (seasonIds == null || seasonIds.isEmpty()) {
            return Map.of();
        }

        List<ImageAssetRepository.ImageMetadata> rows =
                imageAssetRepository.findMetadataBySeasonIds(seasonIds);

        Map<Long, ImageResponse> posters = new HashMap<>();
        Map<Long, ImageResponse> backdrops = new HashMap<>();

        for (ImageAssetRepository.ImageMetadata row : rows) {
            ImageResponse image = toResponse(row);
            if (row.getImageType() == ImageType.POSTER) {
                posters.putIfAbsent(row.getOwnerId(), image);
            } else if (row.getImageType() == ImageType.BACKDROP) {
                backdrops.putIfAbsent(row.getOwnerId(), image);
            }
        }

        Map<Long, SeasonImageSet> result = new LinkedHashMap<>();
        for (Long seasonId : seasonIds) {
            result.put(seasonId, new SeasonImageSet(posters.get(seasonId), backdrops.get(seasonId)));
        }
        return result;
    }

    @Transactional(readOnly = true)
    public EpisodeImageSet imagesForEpisode(Long episodeId) {
        return imagesForEpisodes(List.of(episodeId)).getOrDefault(episodeId, EpisodeImageSet.empty());
    }

    @Transactional(readOnly = true)
    public Map<Long, EpisodeImageSet> imagesForEpisodes(Collection<Long> episodeIds) {
        if (episodeIds == null || episodeIds.isEmpty()) {
            return Map.of();
        }

        List<ImageAssetRepository.ImageMetadata> rows =
                imageAssetRepository.findMetadataByEpisodeIds(episodeIds);

        Map<Long, ImageResponse> thumbnails = new HashMap<>();
        for (ImageAssetRepository.ImageMetadata row : rows) {
            if (row.getImageType() == ImageType.THUMBNAIL) {
                thumbnails.putIfAbsent(row.getOwnerId(), toResponse(row));
            }
        }

        Map<Long, EpisodeImageSet> result = new LinkedHashMap<>();
        for (Long episodeId : episodeIds) {
            result.put(episodeId, new EpisodeImageSet(thumbnails.get(episodeId)));
        }
        return result;
    }

    @Transactional(readOnly = true)
    public ProfileImageSet imagesForProfile(Long profileId) {
        List<ImageAssetRepository.ImageMetadata> rows =
                imageAssetRepository.findMetadataByProfileIds(List.of(profileId));

        for (ImageAssetRepository.ImageMetadata row : rows) {
            if (row.getImageType() == ImageType.AVATAR) {
                return new ProfileImageSet(toResponse(row));
            }
        }
        return ProfileImageSet.empty();
    }

    @Transactional(readOnly = true)
    public List<ImageResponse> list(ImageOwnerType ownerType, Long ownerId) {
        if (ownerType == null || ownerId == null) {
            throw new BadRequestException("El propietario de las imágenes es obligatorio");
        }

        List<ImageAssetRepository.ImageMetadata> rows = switch (ownerType) {
            case MEDIA -> imageAssetRepository.findMetadataByMediaIds(List.of(ownerId));
            case SEASON -> imageAssetRepository.findMetadataBySeasonIds(List.of(ownerId));
            case EPISODE -> imageAssetRepository.findMetadataByEpisodeIds(List.of(ownerId));
            case PROFILE -> imageAssetRepository.findMetadataByProfileIds(List.of(ownerId));
        };

        return rows.stream().map(this::toResponse).toList();
    }

    // ============================================================
    // SERVIR IMAGEN
    // ============================================================

    @Transactional(readOnly = true)
    public ResponseEntity<byte[]> serve(Long imageId) {
        return serve(imageId, null);
    }

    @Transactional(readOnly = true)
    public ResponseEntity<byte[]> serve(Long imageId, String ifNoneMatch) {
        ImageAsset image = imageAssetRepository.findById(imageId)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró la imagen " + imageId));

        MediaType contentType;
        try {
            contentType = MediaType.parseMediaType(image.getMimeType());
        } catch (IllegalArgumentException ex) {
            contentType = MediaType.APPLICATION_OCTET_STREAM;
        }

        String etag = buildEtag(image);
        if (etagMatches(ifNoneMatch, etag)) {
            return ResponseEntity.status(304)
                    .header(HttpHeaders.ETAG, etag)
                    .header(HttpHeaders.CACHE_CONTROL, "public, max-age=31536000, immutable")
                    .build();
        }

        return ResponseEntity.ok()
                .contentType(contentType)
                .contentLength(image.getImageData().length)
                .header(HttpHeaders.ETAG, etag)
                .header(HttpHeaders.CACHE_CONTROL, "public, max-age=31536000, immutable")
                .header("X-Content-Type-Options", "nosniff")
                .header("Content-Security-Policy", "default-src 'none'; style-src 'unsafe-inline'; sandbox")
                .body(image.getImageData());
    }

    private String buildEtag(ImageAsset image) {
        long version = image.getUpdatedAt() == null ? 0L : image.getUpdatedAt().toInstant().toEpochMilli();
        return "\"img-%d-%d-%d\"".formatted(image.getId(), version, image.getImageData().length);
    }

    private boolean etagMatches(String ifNoneMatch, String etag) {
        if (ifNoneMatch == null || ifNoneMatch.isBlank()) {
            return false;
        }
        for (String candidate : ifNoneMatch.split(",")) {
            String value = candidate.trim();
            if (value.equals("*") || value.equals(etag) || value.equals("W/" + etag)) {
                return true;
            }
        }
        return false;
    }

    // ============================================================
    // SUBIDA MULTIPART
    // ============================================================

    @Transactional
    public ImageResponse upload(
            ImageOwnerType ownerType,
            Long ownerId,
            ImageType imageType,
            Integer sortOrder,
            String altText,
            MultipartFile file
    ) {
        if (file == null || file.isEmpty()) {
            throw new BadRequestException("El archivo de imagen está vacío");
        }
        if (file.getSize() > maxImageBytes) {
            throw new BadRequestException("La imagen supera el tamaño máximo permitido");
        }

        String mimeType = resolveMimeType(file.getContentType(), file.getOriginalFilename());
        byte[] bytes;
        try {
            bytes = file.getBytes();
        } catch (IOException ex) {
            throw new BadRequestException("No se pudo leer el archivo de imagen");
        }

        return save(ownerType, ownerId, imageType, sortOrder, altText, mimeType, bytes);
    }

    @Transactional
    public ImageResponse uploadBase64(ImageBase64Request request) {
        String data = request.data() == null ? "" : request.data().trim();
        String mimeType = request.mimeType();

        int comma = data.indexOf(',');
        if (data.startsWith("data:") && comma > 0) {
            String header = data.substring(5, comma);
            int semicolon = header.indexOf(';');
            if (semicolon > 0) {
                mimeType = header.substring(0, semicolon);
            }
            data = data.substring(comma + 1);
        }

        mimeType = resolveMimeType(mimeType, null);

        byte[] bytes;
        try {
            bytes = Base64.getDecoder().decode(data);
        } catch (IllegalArgumentException ex) {
            throw new BadRequestException("El contenido base64 de la imagen no es válido");
        }

        if (bytes.length == 0) {
            throw new BadRequestException("El archivo de imagen está vacío");
        }
        if (bytes.length > maxImageBytes) {
            throw new BadRequestException("La imagen supera el tamaño máximo permitido");
        }

        return save(
                request.ownerType(),
                request.ownerId(),
                request.imageType(),
                request.sortOrder(),
                request.altText(),
                mimeType,
                bytes
        );
    }

    @Transactional
    public ImageResponse replace(Long imageId, MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw new BadRequestException("El archivo de imagen está vacío");
        }
        if (file.getSize() > maxImageBytes) {
            throw new BadRequestException("La imagen supera el tamaño máximo permitido");
        }

        ImageAsset image = imageAssetRepository.findById(imageId)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró la imagen " + imageId));

        String mimeType = resolveMimeType(file.getContentType(), file.getOriginalFilename());
        byte[] bytes;
        try {
            bytes = file.getBytes();
        } catch (IOException ex) {
            throw new BadRequestException("No se pudo leer el archivo de imagen");
        }

        Dimension size = detectSize(bytes, mimeType);
        image.setImageData(bytes);
        image.setMimeType(mimeType);
        image.setWidth(size == null ? null : size.width);
        image.setHeight(size == null ? null : size.height);

        ImageResponse response = toResponse(imageAssetRepository.save(image));
        catalogVersionService.bump();
        return response;
    }

    @Transactional
    public void delete(Long imageId) {
        ImageAsset image = imageAssetRepository.findById(imageId)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró la imagen " + imageId));
        imageAssetRepository.delete(image);
        catalogVersionService.bump();
    }

    // ============================================================
    // INTERNOS
    // ============================================================

    private ImageResponse save(
            ImageOwnerType ownerType,
            Long ownerId,
            ImageType imageType,
            Integer sortOrder,
            String altText,
            String mimeType,
            byte[] bytes
    ) {
        validateImageType(ownerType, imageType);

        ImageAsset image = new ImageAsset();
        image.setImageType(imageType);
        image.setImageData(bytes);
        image.setMimeType(mimeType);
        image.setAltText(trimToNull(altText));
        image.setSortOrder(sortOrder == null ? 0 : sortOrder);

        Dimension size = detectSize(bytes, mimeType);
        image.setWidth(size == null ? null : size.width);
        image.setHeight(size == null ? null : size.height);

        switch (ownerType) {
            case MEDIA -> image.setMedia(findMedia(ownerId));
            case SEASON -> image.setSeason(findSeason(ownerId));
            case EPISODE -> image.setEpisode(findEpisode(ownerId));
            case PROFILE -> image.setProfile(findProfile(ownerId));
        }

        ImageResponse response = toResponse(imageAssetRepository.save(image));
        catalogVersionService.bump();
        return response;
    }

    private void validateImageType(ImageOwnerType ownerType, ImageType imageType) {
        if (imageType == null) {
            throw new BadRequestException("El tipo de imagen es obligatorio");
        }

        if (ownerType == ImageOwnerType.PROFILE && imageType != ImageType.AVATAR) {
            throw new BadRequestException("Un perfil solo admite imágenes de tipo AVATAR");
        }
        if (ownerType != ImageOwnerType.PROFILE && imageType == ImageType.AVATAR) {
            throw new BadRequestException("El tipo AVATAR solo se puede usar en perfiles");
        }
    }

    private Media findMedia(Long id) {
        return mediaRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró el título " + id));
    }

    private Season findSeason(Long id) {
        return seasonRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró la temporada " + id));
    }

    private Episode findEpisode(Long id) {
        return episodeRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró el episodio " + id));
    }

    private Profile findProfile(Long id) {
        return profileRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró el perfil " + id));
    }

    private String resolveMimeType(String contentType, String filename) {
        String mimeType = contentType == null ? "" : contentType.trim().toLowerCase(Locale.ROOT);

        if (mimeType.isBlank() || mimeType.equals("application/octet-stream")) {
            mimeType = mimeTypeFromFilename(filename);
        }

        if (mimeType.isBlank() || !mimeType.startsWith("image/")) {
            throw new BadRequestException("El archivo debe ser una imagen válida");
        }

        return mimeType;
    }

    private String mimeTypeFromFilename(String filename) {
        if (filename == null) {
            return "";
        }

        String lower = filename.toLowerCase(Locale.ROOT);
        if (lower.endsWith(".png")) return "image/png";
        if (lower.endsWith(".jpg") || lower.endsWith(".jpeg")) return "image/jpeg";
        if (lower.endsWith(".webp")) return "image/webp";
        if (lower.endsWith(".gif")) return "image/gif";
        if (lower.endsWith(".svg")) return "image/svg+xml";
        if (lower.endsWith(".avif")) return "image/avif";
        return "";
    }

    private Dimension detectSize(byte[] bytes, String mimeType) {
        if (mimeType != null && mimeType.equals("image/svg+xml")) {
            return null;
        }

        try (ByteArrayInputStream input = new ByteArrayInputStream(bytes)) {
            BufferedImage image = ImageIO.read(input);
            if (image != null) {
                return new Dimension(image.getWidth(), image.getHeight());
            }
        } catch (IOException ignored) {
            // La imagen se guarda igualmente; las dimensiones son opcionales.
        }

        return null;
    }

    private ImageResponse toResponse(ImageAssetRepository.ImageMetadata row) {
        return new ImageResponse(
                row.getId(),
                row.getImageType(),
                urlBuilder.image(row.getId(), row.getUpdatedAt()),
                row.getWidth(),
                row.getHeight(),
                row.getAltText(),
                row.getSortOrder()
        );
    }

    private ImageResponse toResponse(ImageAsset image) {
        return new ImageResponse(
                image.getId(),
                image.getImageType(),
                urlBuilder.image(image.getId(), image.getUpdatedAt()),
                image.getWidth(),
                image.getHeight(),
                image.getAltText(),
                image.getSortOrder()
        );
    }

    private String trimToNull(String value) {
        if (value == null) {
            return null;
        }
        String trimmed = value.trim();
        return trimmed.isEmpty() ? null : trimmed;
    }
}
