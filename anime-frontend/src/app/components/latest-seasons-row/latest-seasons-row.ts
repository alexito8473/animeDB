import { ChangeDetectionStrategy, Component, inject, input } from '@angular/core';
import { RouterLink } from '@angular/router';

import { LatestSeason } from '../../models/home.model';
import { ApiService } from '../../services/api.service';
import { HomeCarousel } from '../home-carousel/home-carousel';

@Component({
  selector: 'app-latest-seasons-row',
  imports: [HomeCarousel, RouterLink],
  styleUrl: './latest-seasons-row.scss',
  templateUrl: './latest-seasons-row.html',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class LatestSeasonsRow {
  private readonly api = inject(ApiService);

  readonly items = input.required<LatestSeason[]>();

  posterUrl(season: LatestSeason): string | undefined {
    return this.api.resolve(season.posterUrl ?? season.backdropUrl);
  }

  seasonTitle(season: LatestSeason): string {
    return season.seasonTitle?.trim() || `Temporada ${season.seasonNumber}`;
  }

  episodeCountLabel(season: LatestSeason): string {
    return `${season.episodeCount} ${season.episodeCount === 1 ? 'episodio' : 'episodios'}`;
  }
}
