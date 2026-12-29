import { ChangeDetectionStrategy, Component } from '@angular/core';

@Component({
  selector: 'app-home-skeleton',
  styleUrl: './home-skeleton.scss',
  templateUrl: './home-skeleton.html',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class HomeSkeleton {
  readonly cards = [1, 2, 3, 4, 5, 6, 7];
  readonly rows = [1, 2, 3];
}
