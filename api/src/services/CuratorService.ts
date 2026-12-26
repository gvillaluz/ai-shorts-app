import { IncompleteSeriesError, NotFoundError, ValidationError } from '../domain/errors.js';
import type {
  EpisodeRecord,
  MovieRecord,
  SeriesRecord,
  UpsertEpisodeInput,
  UpsertMovieInput,
  UpsertSeriesInput,
} from '../domain/models.js';
import type { SqlCatalogRepository } from '../repositories/SqlCatalogRepository.js';
import { assertSafeObjectKey } from './BackblazeB2MediaSigner.js';

export class CuratorService {
  constructor(private readonly repository: SqlCatalogRepository) {}

  public async upsertSeriesDraft(input: UpsertSeriesInput): Promise<SeriesRecord> {
    assertSafeObjectKey(input.posterKey);
    return this.repository.upsertSeries(input);
  }

  public async upsertSeriesEpisode(
    seriesSlug: string,
    input: UpsertEpisodeInput,
  ): Promise<EpisodeRecord> {
    const series = await this.repository.getSeriesBySlugAnyStatus(seriesSlug);
    if (!series) {
      throw new NotFoundError(`Series '${seriesSlug}' does not exist. Create the series draft first.`);
    }
    if (input.episodeNumber < 1 || input.episodeNumber > series.totalEpisodes) {
      throw new ValidationError(
        `Episode number ${input.episodeNumber} is outside the series range 1..${series.totalEpisodes}.`,
      );
    }

    assertSafeObjectKey(input.videoKey);
    assertSafeObjectKey(input.thumbnailKey);
    if (input.subtitleKey) {
      assertSafeObjectKey(input.subtitleKey);
    }

    return this.repository.upsertEpisode(series.id, input);
  }

  public async publishCompleteSeries(seriesSlug: string): Promise<SeriesRecord> {
    const series = await this.repository.getSeriesBySlugAnyStatus(seriesSlug);
    if (!series) {
      throw new NotFoundError(`Series '${seriesSlug}' does not exist.`);
    }

    const episodes = await this.repository.listEpisodesForSeries(series.id);
    const byNumber = new Map<number, EpisodeRecord>();
    for (const ep of episodes) {
      byNumber.set(ep.episodeNumber, ep);
    }

    const missingNumbers: number[] = [];
    for (let num = 1; num <= series.totalEpisodes; num++) {
      const ep = byNumber.get(num);
      if (!ep || !ep.videoKey || !ep.thumbnailKey || ep.durationSeconds < 1 || ep.sizeBytes < 1) {
        missingNumbers.push(num);
      }
    }

    if (missingNumbers.length > 0 || episodes.length !== series.totalEpisodes) {
      throw new IncompleteSeriesError(
        `Cannot publish series '${series.slug}': Complete Series rule requires all ${series.totalEpisodes} episodes, missing or invalid episode numbers: [${missingNumbers.join(', ')}].`,
      );
    }

    await this.repository.setSeriesStatus(series.id, 'published');
    const published = await this.repository.getSeriesBySlugAnyStatus(seriesSlug);
    if (!published) {
      throw new NotFoundError(`Series '${seriesSlug}' disappeared after publishing.`);
    }
    return published;
  }

  public async upsertMovie(input: UpsertMovieInput): Promise<MovieRecord> {
    assertSafeObjectKey(input.posterKey);
    assertSafeObjectKey(input.backdropKey);
    assertSafeObjectKey(input.videoKey);
    if (input.subtitleKey) {
      assertSafeObjectKey(input.subtitleKey);
    }
    return this.repository.upsertMovie(input);
  }

  public async purgeAllCatalog(): Promise<void> {
    await this.repository.purgeAllCatalog();
  }
}
