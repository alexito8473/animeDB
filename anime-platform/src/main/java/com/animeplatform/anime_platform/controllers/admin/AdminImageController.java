package com.animeplatform.anime_platform.controllers.admin;

import com.animeplatform.anime_platform.dtos.ImageBase64Request;
import com.animeplatform.anime_platform.dtos.ImageResponse;
import com.animeplatform.anime_platform.models.enums.ImageOwnerType;
import com.animeplatform.anime_platform.models.enums.ImageType;
import com.animeplatform.anime_platform.services.image.ImageService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

import java.util.List;

@RestController
@RequestMapping("/api/admin/images")
@RequiredArgsConstructor
public class AdminImageController {

    private final ImageService imageService;

    @GetMapping
    @PreAuthorize("hasAuthority('CONTENT_READ')")
    public List<ImageResponse> list(
            @RequestParam ImageOwnerType ownerType,
            @RequestParam Long ownerId
    ) {
        return imageService.list(ownerType, ownerId);
    }

    @PostMapping(consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasAuthority('CONTENT_CREATE') and hasAuthority('STORAGE_WRITE')")
    public ImageResponse upload(
            @RequestParam ImageOwnerType ownerType,
            @RequestParam Long ownerId,
            @RequestParam ImageType imageType,
            @RequestParam(required = false) Integer sortOrder,
            @RequestParam(required = false) String altText,
            @RequestPart("file") MultipartFile file
    ) {
        return imageService.upload(ownerType, ownerId, imageType, sortOrder, altText, file);
    }

    @PostMapping(value = "/base64", consumes = MediaType.APPLICATION_JSON_VALUE)
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasAuthority('CONTENT_CREATE')")
    public ImageResponse uploadBase64(@Valid @RequestBody ImageBase64Request request) {
        return imageService.uploadBase64(request);
    }

    @PutMapping(value = "/{id}", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @PreAuthorize("hasAuthority('CONTENT_UPDATE') and hasAuthority('STORAGE_WRITE')")
    public ImageResponse replace(
            @PathVariable Long id,
            @RequestPart("file") MultipartFile file
    ) {
        return imageService.replace(id, file);
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @PreAuthorize("hasAuthority('CONTENT_DELETE')")
    public void delete(@PathVariable Long id) {
        imageService.delete(id);
    }
}
