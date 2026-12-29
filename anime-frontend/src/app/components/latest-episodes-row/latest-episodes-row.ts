import { ChangeDetectionStrategy, Component, inject, input } from '@angular/core';
import { Params, RouterLink } from '@angular/router';

import { LatestEpisode } from '../../models/home.model';
import { ApiService } from '../../services/api.service';
import { episodeDurationLabel } from '../../utils/media-labels';
import { HomeCarousel } from '../home-carousel/home-carousel';

@Component({
  selector: 'app-latest-episodes-row',
  imports: [HomeCarousel, RouterLink],
  styleUrl: './latest-episodes-row.scss',
  templateUrl: './latest-episodes-row.html',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class LatestEpisodesRow {
  private readonly api = inject(ApiService);

  readonly items = input.required<LatestEpisode[]>();

  readonly episodeDurationLabel = episodeDurationLabel;

  thumbnailUrl(episode: LatestEpisode): string | undefined {
    return this.api.resolve(episode.thumbnailUrl ?? episode.backdropUrl ?? episode.posterUrl);
  }

  episodeLink(episode: LatestEpisode): (string | number)[] {
    return ['/media', episode.mediaSlug, 'seasons', episode.seasonNumber];
  }

  episodeQuery(episode: LatestEpisode): Params {
    return { episode: episode.episodeNumber };
  }

  episodeCode(episode: LatestEpisode): string {
    return `T${episode.seasonNumber} · E${episode.episodeNumber}`;
  }
}
