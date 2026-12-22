import { afterNextRender, Component, inject, signal } from '@angular/core';
import { Router, RouterLink } from '@angular/router';

import { MediaCard } from '../../../components/media-card/media-card';
import {
  AccountSummary,
  RatedMedia,
  Recommendation,
  WatchProgress,
} from '../../../models/account.model';
import { MediaSummary } from '../../../models/media.model';
import { AccountService } from '../../../services/account.service';
import { ApiService } from '../../../services/api.service';

@Component({
  imports: [MediaCard, RouterLink],
  selector: 'app-account-dashboard',
  styleUrl: './account-dashboard.page.scss',
  templateUrl: './account-dashboard.page.html',
})
export class AccountDashboardPage {
  private readonly account = inject(AccountService);
  private readonly api = inject(ApiService);
  private readonly router = inject(Router);

  readonly session = this.account.session;
  readonly summary = signal<AccountSummary | null>(null);
  readonly continueWatching = signal<WatchProgress[]>([]);
  readonly favorites = signal<MediaSummary[]>([]);
  readonly ratings = signal<RatedMedia[]>([]);
  readonly recommendations = signal<Recommendation[]>([]);
  readonly history = signal<WatchProgress[]>([]);

  readonly loading = signal(true);
  readonly error = signal(false);
  readonly stars = [1, 2, 3, 4, 5];

  constructor() {
    afterNextRender(() => this.load());
  }

  load(): void {
    this.loading.set(true);
    this.error.set(false);

    this.account.ensureSession(true).subscribe((session) => {
      if (!session) {
        this.router.navigate(['/cuenta/entrar'], { queryParams: { redirect: '/cuenta' } });
        return;
      }
      if (session.mustChangePassword) {
        this.router.navigate(['/cuenta/cambiar-password']);
        return;
      }

      let pending = 6;
      const done = () => {
        pending -= 1;
        if (pending === 0) {
          this.loading.set(false);
        }
      };
      const failed = () => {
        this.error.set(true);
        done();
      };

      this.account.summary().subscribe({
        next: (value) => {
          this.summary.set(value);
          done();
        },
        error: failed,
      });
      this.account.continueWatching().subscribe({
        next: (value) => {
          this.continueWatching.set(value);
          done();
        },
        error: failed,
      });
      this.account.favorites().subscribe({
        next: (value) => {
          this.favorites.set(value);
          done();
        },
        error: failed,
      });
      this.account.ratings().subscribe({
        next: (value) => {
          this.ratings.set(value);
          done();
        },
        error: failed,
      });
      this.account.recommendations().subscribe({
        next: (value) => {
          this.recommendations.set(value);
          done();
        },
        error: failed,
      });
      this.account.history(30).subscribe({
        next: (value) => {
          this.history.set(value);
          done();
        },
        error: failed,
      });
    });
  }

  logout(): void {
    this.account.logout().subscribe(() => this.router.navigate(['/']));
  }

  posterUrl(path?: string | null): string | undefined {
    return this.api.resolve(path);
  }

  resumeLink(item: WatchProgress): unknown[] {
    if (item.episodeId && item.seasonNumber != null) {
      return ['/media', item.mediaSlug, 'seasons', item.seasonNumber];
    }
    return ['/media', item.mediaSlug];
  }

  resumeQuery(item: WatchProgress): Record<string, number> | undefined {
    const query: Record<string, number> = {};
    if (item.episodeNumber != null) {
      query['episode'] = item.episodeNumber;
    }
    if (item.positionSeconds > 0) {
      query['t'] = item.positionSeconds;
    }
    return Object.keys(query).length ? query : undefined;
  }

  progressLabel(item: WatchProgress): string {
    if (item.episodeNumber != null) {
      return `T${item.seasonNumber}E${item.episodeNumber}${item.episodeTitle ? ' · ' + item.episodeTitle : ''}`;
    }
    return 'Película';
  }

  formatDate(value: string): string {
    try {
      return new Intl.DateTimeFormat('es-ES', {
        day: '2-digit',
        month: 'short',
        year: 'numeric',
      }).format(new Date(value));
    } catch {
      return value;
    }
  }

  initial(): string {
    const name = this.session()?.name?.trim();
    return name ? name.charAt(0).toUpperCase() : 'U';
  }
}
