/**
 * All gameplay tuning lives here. World coordinates use a virtual 390vp-wide
 * stage; GameRenderer scales that stage to the real device width.
 */
export class GameConfig {
  static readonly DESIGN_WIDTH: number = 390;
  static readonly SURFACE_RATIO: number = 0.64;
  static readonly SAFE_TOP: number = 120;
  static readonly SAFE_BOTTOM: number = 220;

  static readonly MAX_CHARGE_MS: number = 1150;
  static readonly MIN_JUMP_DISTANCE: number = 72;
  static readonly MAX_JUMP_DISTANCE: number = 315;

  static readonly PLATFORM_MIN_WIDTH: number = 86;
  static readonly PLATFORM_MAX_WIDTH: number = 116;
  static readonly FIRST_PLATFORM_WIDTH: number = 122;
  static readonly PLATFORM_MIN_DEPTH: number = 21;
  static readonly PLATFORM_MAX_DEPTH: number = 34;
  static readonly PLATFORM_ISO_HALF_HEIGHT: number = 14;
  static readonly PLATFORM_PALETTE_COUNT: number = 5;

  // The farthest centre-to-centre gap is always below MAX_JUMP_DISTANCE,
  // even when the player starts from the previous platform's far edge.
  static readonly MIN_CENTER_GAP: number = 152;
  static readonly MAX_CENTER_GAP: number = 224;

  static readonly PERFECT_RADIUS: number = 16;
  static readonly MAX_STREAK_BONUS: number = 3;

  static readonly FLIGHT_MIN_SECONDS: number = 0.44;
  static readonly FLIGHT_MAX_SECONDS: number = 0.62;
  static readonly JUMP_MIN_HEIGHT: number = 96;
  static readonly JUMP_MAX_HEIGHT: number = 132;
  static readonly LANDING_SECONDS: number = 0.22;
  static readonly FALL_SECONDS: number = 0.88;
  static readonly FALL_GRAVITY: number = 1750;
  static readonly CAMERA_SMOOTHING: number = 8.0;

  static readonly FEEDBACK_SECONDS: number = 0.95;
}
