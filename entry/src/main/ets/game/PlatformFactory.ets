import { GameConfig } from './GameConfig';
import { clamp, Platform } from './GameTypes';

/**
 * Creates the next slab. The generated centre-to-centre gap is clamped so a
 * platform is always inside the jump envelope, independent of the random width.
 */
export class PlatformFactory {
  private nextId: number = 1;

  createFirst(): Platform {
    this.nextId = 1;
    return new Platform(0, 0, GameConfig.FIRST_PLATFORM_WIDTH, 30, 0);
  }

  createNext(previous: Platform): Platform {
    const width = Math.round(this.randomBetween(
      GameConfig.PLATFORM_MIN_WIDTH, GameConfig.PLATFORM_MAX_WIDTH));
    const depth = Math.round(this.randomBetween(
      GameConfig.PLATFORM_MIN_DEPTH, GameConfig.PLATFORM_MAX_DEPTH));
    const rawGap = Math.round(this.randomBetween(
      GameConfig.MIN_CENTER_GAP, GameConfig.MAX_CENTER_GAP));
    const centerGap = clamp(rawGap,
      GameConfig.MIN_CENTER_GAP, GameConfig.MAX_CENTER_GAP);

    let colorIndex = Math.floor(Math.random() * GameConfig.PLATFORM_PALETTE_COUNT);
    if (colorIndex === previous.colorIndex) {
      colorIndex = (colorIndex + 1) % GameConfig.PLATFORM_PALETTE_COUNT;
    }

    const platform = new Platform(
      this.nextId,
      previous.x + centerGap,
      width,
      depth,
      colorIndex
    );
    this.nextId += 1;
    return platform;
  }

  private randomBetween(min: number, max: number): number {
    return min + Math.random() * (max - min);
  }
}
