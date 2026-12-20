import { ChangeDetectionStrategy, Component, input } from '@angular/core';
import { RouterLink } from '@angular/router';

@Component({
  selector: 'app-catalog-shortcuts',
  imports: [RouterLink],
  styleUrl: './catalog-shortcuts.scss',
  templateUrl: './catalog-shortcuts.html',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class CatalogShortcuts {
  readonly total = input(0);
  readonly anime = input(0);
  readonly movies = input(0);
  readonly series = input(0);
  readonly others = input(0);
}
