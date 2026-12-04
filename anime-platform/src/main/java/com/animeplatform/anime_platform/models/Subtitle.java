package com.animeplatform.anime_platform.models;

import com.animeplatform.anime_platform.models.enums.SubtitleFormat;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;
import org.hibernate.annotations.CreationTimestamp;

import java.time.OffsetDateTime;

@Getter
@Setter
@NoArgsConstructor
@Entity
@Table(name = "subtitle", uniqueConstraints = {
        @UniqueConstraint(columnNames = {"video_source_id", "language_code", "subtitle_format"})
})
public class Subtitle {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "video_source_id", nullable = false)
    private VideoSource videoSource;

    @Column(name = "language_code", nullable = false, length = 10)
    private String languageCode;

    @Column(length = 100)
    private String label;

    @Enumerated(EnumType.STRING)
    @Column(name = "subtitle_format", nullable = false, length = 10)
    private SubtitleFormat format;

    @Column(nullable = false, columnDefinition = "TEXT")
    private String url;

    @Column(name = "is_default", nullable = false)
    private boolean defaultSubtitle = false;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false)
    private OffsetDateTime createdAt;
}
