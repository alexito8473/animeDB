import { ChangeDetectionStrategy, Component, input } from '@angular/core';
import { Params } from '@angular/router';

import { MediaSummary } from '../../models/media.model';
import { HomeCarousel } from '../home-carousel/home-carousel';
import { MediaCard } from '../media-card/media-card';

@Component({
  selector: 'app-media-row',
  imports: [HomeCarousel, MediaCard],
  styleUrl: './media-row.scss',
  templateUrl: './media-row.html',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class MediaRow {
  readonly title = input.required<string>();
  readonly subtitle = input('');
  readonly items = input.required<MediaSummary[]>();
  readonly link = input<string | null>('/media');
  readonly queryParams = input<Params | null>(null);
  readonly ariaLabel = input('');
  readonly linkLabel = input('Ver todo');
}
