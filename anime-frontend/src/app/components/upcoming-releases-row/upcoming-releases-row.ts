import { ChangeDetectionStrategy, Component, inject, input } from '@angular/core';
import { Params, RouterLink } from '@angular/router';

import { UpcomingRelease } from '../../models/home.model';
import { ApiService } from '../../services/api.service';
import {
  airDateLabel,
  pendingReleaseDateLabel,
} from '../../utils/media-labels';
import { HomeCarousel } from '../home-carousel/home-carousel';

@Component({
  selector: 'app-upcoming-releases-row',
  imports: [HomeCarousel, RouterLink],
  styleUrl: './upcoming-releases-row.scss',
  templateUrl: './upcoming-releases-row.html',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class UpcomingReleasesRow {
  private readonly api = inject(ApiService);

  readonly items = input.required<UpcomingRelease[]>();

  readonly pendingReleaseDateLabel = pendingReleaseDateLabel;

  imageUrl(item: UpcomingRelease): string | undefined {
    const path =
      item.type === 'EPISODE'
        ? item.backdropUrl ?? item.imageUrl
        : item.imageUrl ?? item.backdropUrl;
    return this.api.resolve(path);
  }

  releaseLink(item: UpcomingRelease): (string | number)[] {
    if (item.type === 'EPISODE' && item.seasonNumber && item.episodeNumber) {
      return ['/media', item.mediaSlug, 'seasons', item.seasonNumber];
    }
    return ['/media', item.mediaSlug];
  }

  releaseQuery(item: UpcomingRelease): Params {
    if (item.type === 'EPISODE' && item.episodeNumber) {
      return { episode: item.episodeNumber };
    }
    return {};
  }

  typeLabel(item: UpcomingRelease): string {
    return item.type === 'EPISODE' ? 'Episodio' : 'Estreno';
  }

  metaLine(item: UpcomingRelease): string {
    if (item.type === 'EPISODE' && item.seasonNumber && item.episodeNumber) {
      return `${item.mediaTitle} · T${item.seasonNumber} E${item.episodeNumber}`;
    }
    return item.releaseYear ? `${item.mediaTitle} · ${item.releaseYear}` : item.mediaTitle;
  }

  dateTitle(item: UpcomingRelease): string {
    return airDateLabel(item.airDate) ?? 'Fecha por confirmar';
  }
}
