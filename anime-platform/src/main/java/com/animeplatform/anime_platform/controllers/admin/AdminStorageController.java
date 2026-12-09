package com.animeplatform.anime_platform.controllers.admin;

import com.animeplatform.anime_platform.dtos.StorageEntryResponse;
import com.animeplatform.anime_platform.dtos.StorageFolderRequest;
import com.animeplatform.anime_platform.dtos.StorageUploadResponse;
import com.animeplatform.anime_platform.services.storage.StorageService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

import java.util.List;

@RestController
@RequestMapping("/api/admin/storage")
@RequiredArgsConstructor
public class AdminStorageController {

    private final StorageService storageService;

    @GetMapping
    @PreAuthorize("hasAuthority('STORAGE_READ')")
    public List<StorageEntryResponse> list(
            @RequestParam(defaultValue = "") String path
    ) {
        return storageService.list(path);
    }

    @PostMapping("/folders")
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasAuthority('STORAGE_WRITE')")
    public StorageEntryResponse createFolder(
            @Valid @RequestBody StorageFolderRequest request
    ) {
        return storageService.createFolder(request.path());
    }

    @PostMapping(value = "/upload", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasAuthority('STORAGE_WRITE')")
    public StorageUploadResponse upload(
            @RequestParam(defaultValue = "") String path,
            @RequestParam(defaultValue = "false") boolean overwrite,
            @RequestPart("file") MultipartFile file
    ) {
        return storageService.upload(path, file, overwrite);
    }

    @DeleteMapping
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @PreAuthorize("hasAuthority('STORAGE_DELETE')")
    public void delete(@RequestParam String path) {
        storageService.delete(path);
    }
}
