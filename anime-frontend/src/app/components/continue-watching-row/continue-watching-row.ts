import { ChangeDetectionStrategy, Component, inject, input } from '@angular/core';
import { Params, RouterLink } from '@angular/router';

import { WatchProgress } from '../../models/account.model';
import { ApiService } from '../../services/api.service';
import { HomeCarousel } from '../home-carousel/home-carousel';

@Component({
  selector: 'app-continue-watching-row',
  imports: [HomeCarousel, RouterLink],
  styleUrl: './continue-watching-row.scss',
  templateUrl: './continue-watching-row.html',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class ContinueWatchingRow {
  private readonly api = inject(ApiService);

  readonly items = input.required<WatchProgress[]>();

  posterUrl(item: WatchProgress): string | undefined {
    return this.api.resolve(item.posterUrl);
  }

  resumeCommands(item: WatchProgress): (string | number)[] {
    if (item.seasonNumber && item.episodeNumber) {
      return ['/media', item.mediaSlug, 'seasons', item.seasonNumber];
    }
    return ['/media', item.mediaSlug];
  }

  resumeQueryParams(item: WatchProgress): Params {
    const params: Params = {};
    if (item.seasonNumber && item.episodeNumber) {
      params['episode'] = item.episodeNumber;
    }
    if (item.positionSeconds > 5) {
      params['t'] = Math.floor(item.positionSeconds);
    }
    return params;
  }

  progressPercent(item: WatchProgress): number {
    const computed =
      item.durationSeconds && item.durationSeconds > 0
        ? (item.positionSeconds / item.durationSeconds) * 100
        : item.percent;
    const value = Number.isFinite(computed) ? computed : 0;
    return Math.max(2, Math.min(100, Math.round(value)));
  }

  episodeTag(item: WatchProgress): string {
    if (item.seasonNumber && item.episodeNumber) {
      return `T${item.seasonNumber} · E${item.episodeNumber}`;
    }
    return 'Película';
  }

  detailLine(item: WatchProgress): string {
    const parts: string[] = [];
    if (item.episodeTitle) {
      parts.push(item.episodeTitle);
    }
    parts.push(`${this.progressPercent(item)}% visto`);
    return parts.join(' · ');
  }

  ariaLabel(item: WatchProgress): string {
    const episode = item.episodeTitle ? `, ${item.episodeTitle}` : '';
    return `Continuar ${item.mediaTitle}${episode} al ${this.progressPercent(item)}%`;
  }
}
