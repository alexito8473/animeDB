import { Component, computed, inject, OnInit, signal } from '@angular/core';
import { RouterLink } from '@angular/router';

import { AuthService } from '../../../services/auth.service';
import { GenreService } from '../../../services/genre.service';
import { MediaService } from '../../../services/media.service';
import { StorageService } from '../../../services/storage.service';

@Component({
  imports: [RouterLink],
  selector: 'app-admin-dashboard',
  styleUrl: './admin-dashboard.page.scss',
  templateUrl: './admin-dashboard.page.html',
})
export class AdminDashboardPage implements OnInit {
  private readonly auth = inject(AuthService);
  private readonly mediaService = inject(MediaService);
  private readonly genreService = inject(GenreService);
  private readonly storageService = inject(StorageService);

  readonly canManageAccounts = computed(() => this.auth.hasPermission('ACCOUNT_MANAGE'));

  readonly mediaCount = signal<number | null>(null);
  readonly genreCount = signal<number | null>(null);
  readonly rootFileCount = signal<number | null>(null);

  ngOnInit(): void {
    this.mediaService.getAll({ page: 0, size: 1 }).subscribe({
      next: (page) => this.mediaCount.set(page.totalElements),
      error: () => this.mediaCount.set(null),
    });

    this.genreService.getAll().subscribe({
      next: (genres) => this.genreCount.set(genres.length),
      error: () => this.genreCount.set(null),
    });

    this.storageService.list('').subscribe({
      next: (entries) => this.rootFileCount.set(entries.length),
      error: () => this.rootFileCount.set(null),
    });
  }
}
