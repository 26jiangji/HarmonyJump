import { GameConfig } from './GameConfig';
import { clamp, FeedbackKind, GamePhase, Platform } from './GameTypes';
import { PlatformFactory } from './PlatformFactory';

/**
 * Framework-free game simulation. The engine owns the run state, collision
 * decision, scoring and camera target; the page owns input and persistence,
 * and GameRenderer owns all drawing.
 */
export class GameEngine {
  phase: GamePhase = GamePhase.Ready;
  score: number = 0;
  perfectCount: number = 0;
  centerStreak: number = 0;
  maxCenterStreak: number = 0;

  platforms: Platform[] = [];
  currentIndex: number = 0;

  playerX: number = 0;
  playerY: number = 0;
  playerScaleX: number = 1;
  playerScaleY: number = 1;
  playerTilt: number = 0;

  cameraX: number = 0;
  surfaceY: number = 540;
  animationTime: number = 0;
  chargeProgress: number = 0;
  landingPulse: number = 0;

  feedbackKind: FeedbackKind = FeedbackKind.None;
  feedbackText: string = '';
  feedbackSub: string = '';
  feedbackX: number = 0;
  feedbackY: number = 0;
  feedbackRemaining: number = 0;

  private viewHeight: number = 844;
  private factory: PlatformFactory = new PlatformFactory();

  private chargeStartedAt: number = 0;
  private cameraTargetX: number = 0;
  private fromX: number = 0;
  private jumpDistance: number = 0;
  private flightDuration: number = 0;
  private jumpHeight: number = 0;
  private flightElapsed: number = 0;
  private landingRemaining: number = 0;
  private fallElapsed: number = 0;
  private fallVelocity: number = 0;

  constructor() {
    this.reset();
  }

  reset(): void {
    this.phase = GamePhase.Ready;
    this.score = 0;
    this.perfectCount = 0;
    this.centerStreak = 0;
    this.maxCenterStreak = 0;
    this.chargeProgress = 0;
    this.landingPulse = 0;
    this.playerScaleX = 1;
    this.playerScaleY = 1;
    this.playerTilt = 0;
    this.flightElapsed = 0;
    this.fallElapsed = 0;
    this.fallVelocity = 0;
    this.feedbackKind = FeedbackKind.None;
    this.feedbackText = '';
    this.feedbackSub = '';
    this.feedbackRemaining = 0;

    this.factory = new PlatformFactory();
    const first: Platform = this.factory.createFirst();
    const second: Platform = this.factory.createNext(first);
    this.platforms = [first, second];
    this.currentIndex = 0;

    this.surfaceY = this.calculateSurfaceY();
    this.playerX = first.x;
    this.playerY = this.surfaceY;
    this.updateCameraTarget(true);
  }

  setViewHeight(height: number): void {
    if (height <= 0) {
      return;
    }
    this.viewHeight = height;
    const nextSurface = this.calculateSurfaceY();
    if (Math.abs(nextSurface - this.surfaceY) > 0.5) {
      this.surfaceY = nextSurface;
      if (this.phase === GamePhase.Ready || this.phase === GamePhase.Charging) {
        this.playerY = this.surfaceY;
      }
      this.updateCameraTarget(false);
    }
  }

  beginCharge(nowMs: number): boolean {
    if (this.phase !== GamePhase.Ready) {
      return false;
    }
    this.phase = GamePhase.Charging;
    this.chargeStartedAt = nowMs;
    this.chargeProgress = 0;
    this.playerScaleX = 1;
    this.playerScaleY = 1;
    return true;
  }

  releaseCharge(nowMs: number): void {
    if (this.phase !== GamePhase.Charging) {
      return;
    }
    const elapsed = Math.max(0, nowMs - this.chargeStartedAt);
    const progress = clamp(elapsed / GameConfig.MAX_CHARGE_MS, 0, 1);
    this.chargeProgress = progress;
    this.startJump(progress);
  }

  cancelCharge(): void {
    if (this.phase !== GamePhase.Charging) {
      return;
    }
    this.phase = GamePhase.Ready;
    this.chargeProgress = 0;
    this.playerScaleX = 1;
    this.playerScaleY = 1;
  }

  update(deltaSeconds: number, nowMs: number): void {
    const dt = clamp(deltaSeconds, 0, 0.05);
    this.animationTime += dt;
    this.landingPulse = Math.max(0, this.landingPulse - dt / 0.48);
    if (this.feedbackRemaining > 0) {
      this.feedbackRemaining = Math.max(0, this.feedbackRemaining - dt);
    }

    if (this.phase === GamePhase.Charging) {
      this.updateCharging(nowMs);
    } else if (this.phase === GamePhase.Jumping) {
      this.updateJump(dt);
    } else if (this.phase === GamePhase.Landing) {
      this.updateLanding(dt);
    } else if (this.phase === GamePhase.Falling) {
      this.updateFalling(dt);
    }

    const smooth = 1 - Math.exp(-GameConfig.CAMERA_SMOOTHING * dt);
    this.cameraX += (this.cameraTargetX - this.cameraX) * smooth;
  }

  private updateCharging(nowMs: number): void {
    const elapsed = Math.max(0, nowMs - this.chargeStartedAt);
    const progress = clamp(elapsed / GameConfig.MAX_CHARGE_MS, 0, 1);
    this.chargeProgress = progress;
    this.playerScaleX = 1 + 0.24 * progress;
    this.playerScaleY = 1 - 0.38 * progress;

    // A tiny pulse at full charge makes the "ready to release" moment readable.
    if (progress >= 0.995) {
      const pulse = Math.sin(this.animationTime * 32) * 0.012;
      this.playerScaleX += pulse;
      this.playerScaleY -= pulse;
    }
  }

  private startJump(progress: number): void {
    this.phase = GamePhase.Jumping;
    this.fromX = this.playerX;
    this.jumpDistance = GameConfig.MIN_JUMP_DISTANCE +
      (GameConfig.MAX_JUMP_DISTANCE - GameConfig.MIN_JUMP_DISTANCE) * progress;
    this.flightDuration = GameConfig.FLIGHT_MIN_SECONDS +
      (GameConfig.FLIGHT_MAX_SECONDS - GameConfig.FLIGHT_MIN_SECONDS) * progress;
    this.jumpHeight = GameConfig.JUMP_MIN_HEIGHT +
      (GameConfig.JUMP_MAX_HEIGHT - GameConfig.JUMP_MIN_HEIGHT) * progress;
    this.flightElapsed = 0;
    this.chargeProgress = 0;
    this.playerScaleX = 0.92;
    this.playerScaleY = 1.1;
    this.playerTilt = 0;
    this.hideFeedback();
  }

  private updateJump(dt: number): void {
    this.flightElapsed += dt;
    const t = clamp(this.flightElapsed / this.flightDuration, 0, 1);
    this.playerX = this.fromX + this.jumpDistance * t;
    this.playerY = this.surfaceY - Math.sin(Math.PI * t) * this.jumpHeight;

    const takeoffStretch = 1 - t;
    this.playerScaleX = 1 - 0.08 * takeoffStretch;
    this.playerScaleY = 1 + 0.10 * takeoffStretch;
    this.playerTilt = Math.sin(Math.PI * t) * 0.055;

    // Let the camera ease forward when a very long jump travels beyond the
    // normal composition, so the player never flies out of the viewport.
    const followTarget = this.playerX - GameConfig.DESIGN_WIDTH * 0.66;
    if (followTarget > this.cameraTargetX) {
      this.cameraTargetX = followTarget;
    }

    if (t >= 1) {
      this.resolveLanding();
    }
  }

  private resolveLanding(): void {
    const landingX = this.playerX;
    const next = this.getNextPlatform();
    if (next === undefined) {
      this.fallShort(landingX);
      return;
    }

    const leftEdge = next.x - next.width / 2;
    const rightEdge = next.x + next.width / 2;
    if (landingX < leftEdge || landingX > rightEdge) {
      this.fallShort(landingX);
      return;
    }

    this.currentIndex += 1;
    this.playerX = landingX;
    this.playerY = this.surfaceY;
    this.playerTilt = 0;
    this.phase = GamePhase.Landing;
    this.landingRemaining = GameConfig.LANDING_SECONDS;
    this.playerScaleX = 1.23;
    this.playerScaleY = 0.76;
    this.landingPulse = 1;

    const perfect = Math.abs(landingX - next.x) <= GameConfig.PERFECT_RADIUS;
    if (perfect) {
      this.applyPerfectScore();
    } else {
      this.score += 1;
      this.centerStreak = 0;
      this.showFeedback(landingX, '稳稳落地', '+1', FeedbackKind.Normal);
    }

    this.ensureNextPlatform();
    this.updateCameraTarget(false);
  }

  private applyPerfectScore(): void {
    this.perfectCount += 1;
    this.centerStreak += 1;
    this.maxCenterStreak = Math.max(this.maxCenterStreak, this.centerStreak);

    const bonus = Math.min(this.centerStreak - 1, GameConfig.MAX_STREAK_BONUS);
    const gain = 2 + bonus;
    this.score += gain;
    const sub = this.centerStreak > 1 ? `中心连击 ×${this.centerStreak}` : '正中靶心';
    this.showFeedback(this.playerX, `完美 +${gain}`, sub, FeedbackKind.Perfect);
  }

  private fallShort(landingX: number): void {
    this.phase = GamePhase.Falling;
    this.playerX = landingX;
    this.playerY = this.surfaceY;
    this.playerScaleX = 1;
    this.playerScaleY = 1;
    this.playerTilt = 0.12;
    this.fallElapsed = 0;
    this.fallVelocity = 40;
    this.landingPulse = 0;
    this.centerStreak = 0;
    this.showFeedback(landingX, '落空了', '长按蓄力再试一次', FeedbackKind.Miss);
  }

  private updateLanding(dt: number): void {
    this.landingRemaining -= dt;
    const t = clamp(1 - this.landingRemaining / GameConfig.LANDING_SECONDS, 0, 1);
    const squash = 1 - t;
    this.playerScaleX = 1 + 0.23 * squash;
    this.playerScaleY = 1 - 0.23 * squash;
    if (this.landingRemaining <= 0) {
      this.phase = GamePhase.Ready;
      this.playerScaleX = 1;
      this.playerScaleY = 1;
      this.playerY = this.surfaceY;
    }
  }

  private updateFalling(dt: number): void {
    this.fallElapsed += dt;
    this.fallVelocity += GameConfig.FALL_GRAVITY * dt;
    this.playerY += this.fallVelocity * dt;
    this.playerX += 16 * dt;
    this.playerTilt += dt * 1.6;
    this.playerScaleX = 1;
    this.playerScaleY = 1;
    if (this.fallElapsed >= GameConfig.FALL_SECONDS) {
      this.phase = GamePhase.GameOver;
    }
  }

  private showFeedback(x: number, title: string, sub: string, kind: FeedbackKind): void {
    this.feedbackKind = kind;
    this.feedbackText = title;
    this.feedbackSub = sub;
    this.feedbackX = x;
    this.feedbackY = this.surfaceY - 96;
    this.feedbackRemaining = GameConfig.FEEDBACK_SECONDS;
  }

  private hideFeedback(): void {
    this.feedbackKind = FeedbackKind.None;
    this.feedbackText = '';
    this.feedbackSub = '';
    this.feedbackRemaining = 0;
  }

  private ensureNextPlatform(): void {
    while (this.platforms.length <= this.currentIndex + 1) {
      const last = this.platforms[this.platforms.length - 1];
      this.platforms.push(this.factory.createNext(last));
    }
  }

  private getNextPlatform(): Platform | undefined {
    const index = this.currentIndex + 1;
    if (index < this.platforms.length) {
      return this.platforms[index];
    }
    return undefined;
  }

  private updateCameraTarget(snap: boolean): void {
    if (this.platforms.length === 0) {
      return;
    }
    const current = this.platforms[this.currentIndex];
    const next = this.getNextPlatform();
    let anchor = 104;

    if (next !== undefined) {
      const gap = next.x - current.x;
      const fitAnchor = GameConfig.DESIGN_WIDTH - 28 - gap - next.width / 2;
      if (fitAnchor < anchor) {
        anchor = fitAnchor;
      }
    }
    anchor = clamp(anchor, 58, 132);
    this.cameraTargetX = current.x - anchor;
    if (snap) {
      this.cameraX = this.cameraTargetX;
    }
  }

  private calculateSurfaceY(): number {
    const ratioY = this.viewHeight * GameConfig.SURFACE_RATIO;
    const maxY = this.viewHeight - GameConfig.SAFE_BOTTOM;
    return Math.max(340, Math.min(maxY, ratioY));
  }
}
