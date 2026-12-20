import {
  afterNextRender,
  ChangeDetectionStrategy,
  Component,
  DestroyRef,
  ElementRef,
  inject,
  input,
  signal,
  viewChild,
} from '@angular/core';
import { Params, RouterLink } from '@angular/router';

import { MediaSummary } from '../../models/media.model';
import { MediaCard } from '../media-card/media-card';

@Component({
  selector: 'app-media-row',
  imports: [MediaCard, RouterLink],
  styleUrl: './media-row.scss',
  templateUrl: './media-row.html',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class MediaRow {
  private readonly destroyRef = inject(DestroyRef);

  readonly title = input.required<string>();
  readonly subtitle = input('');
  readonly items = input.required<MediaSummary[]>();
  readonly link = input('/media');
  readonly queryParams = input<Params | null>(null);
  readonly ariaLabel = input('');

  private readonly trackRef = viewChild<ElementRef<HTMLDivElement>>('track');

  readonly canScrollPrev = signal(false);
  readonly canScrollNext = signal(false);

  constructor() {
    afterNextRender(() => {
      const track = this.trackRef()?.nativeElement;
      if (!track) {
        return;
      }

      const observer = new ResizeObserver(() => this.updateScrollState());
      observer.observe(track);
      this.destroyRef.onDestroy(() => observer.disconnect());
      this.updateScrollState();
    });
  }

  scroll(direction: -1 | 1): void {
    const track = this.trackRef()?.nativeElement;
    if (!track) {
      return;
    }

    const firstCard = track.querySelector<HTMLElement>('.row-item');
    const gap = Number.parseFloat(getComputedStyle(track).columnGap) || 0;
    const step = firstCard ? firstCard.offsetWidth + gap : track.clientWidth * 0.8;
    const visibleCards = Math.max(1, Math.floor((track.clientWidth + gap) / step));

    const reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;

    track.scrollBy({
      left: direction * step * visibleCards,
      behavior: reduceMotion ? 'auto' : 'smooth',
    });
  }

  updateScrollState(): void {
    const track = this.trackRef()?.nativeElement;
    if (!track) {
      return;
    }

    this.canScrollPrev.set(track.scrollLeft > 4);
    this.canScrollNext.set(track.scrollLeft + track.clientWidth < track.scrollWidth - 4);
  }
}
