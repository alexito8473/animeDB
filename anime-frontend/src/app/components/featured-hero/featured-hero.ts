import { ChangeDetectionStrategy, Component, computed, inject, input } from '@angular/core';
import { RouterLink } from '@angular/router';

import { MediaDetail } from '../../models/media.model';
import { ApiService } from '../../services/api.service';
import { ageLabel, categoryLabel, formatLabel, statusLabel } from '../../utils/media-labels';

@Component({
  selector: 'app-featured-hero',
  imports: [RouterLink],
  styleUrl: './featured-hero.scss',
  templateUrl: './featured-hero.html',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class FeaturedHero {
  private readonly api = inject(ApiService);

  readonly media = input.required<MediaDetail>();

  readonly backdropUrl = computed(() =>
    this.api.resolve(this.media().backdropUrl ?? this.media().posterUrl),
  );

  readonly ageLabel = ageLabel;
  readonly categoryLabel = categoryLabel;
  readonly formatLabel = formatLabel;
  readonly statusLabel = statusLabel;
}
