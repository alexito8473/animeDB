import { ChangeDetectionStrategy, Component, inject, input } from '@angular/core';
import { RouterLink } from '@angular/router';

import { MediaSummary } from '../../models/media.model';
import { ApiService } from '../../services/api.service';
import { ageLabel, categoryLabel, formatLabel, statusLabel } from '../../utils/media-labels';

@Component({
  imports: [RouterLink],
  selector: 'app-media-card',
  styleUrl: './media-card.scss',
  templateUrl: './media-card.html',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class MediaCard {
  private readonly api = inject(ApiService);

  readonly media = input.required<MediaSummary>();

  readonly ageLabel = ageLabel;
  readonly categoryLabel = categoryLabel;
  readonly formatLabel = formatLabel;
  readonly statusLabel = statusLabel;

  posterUrl(): string | undefined {
    return this.api.resolve(this.media().posterUrl);
  }
}
