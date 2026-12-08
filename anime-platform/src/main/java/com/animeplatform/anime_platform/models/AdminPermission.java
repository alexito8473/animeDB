package com.animeplatform.anime_platform.models;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

@Getter
@Setter
@NoArgsConstructor
@Entity
@Table(name = "admin_permission")
public class AdminPermission {

    @Id
    @Column(length = 60, nullable = false)
    private String code;

    @Column(length = 255)
    private String description;
}
