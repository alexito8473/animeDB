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

@Component({
  selector: 'app-home-carousel',
  imports: [RouterLink],
  styleUrl: './home-carousel.scss',
  templateUrl: './home-carousel.html',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class HomeCarousel {
  private readonly destroyRef = inject(DestroyRef);

  readonly title = input.required<string>();
  readonly subtitle = input('');
  readonly ariaLabel = input('');
  readonly link = input<string | null>(null);
  readonly queryParams = input<Params | null>(null);
  readonly linkLabel = input('Ver todo');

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

    const firstCard = track.firstElementChild as HTMLElement | null;
    const gap = Number.parseFloat(getComputedStyle(track).columnGap) || 0;
    const step = firstCard
      ? firstCard.getBoundingClientRect().width + gap
      : track.clientWidth * 0.8;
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
