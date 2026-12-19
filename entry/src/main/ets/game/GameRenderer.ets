import { GameConfig } from './GameConfig';
import { GameEngine } from './GameEngine';
import { FeedbackKind, GamePhase, Platform } from './GameTypes';

interface PlatformPalette {
  top: string;
  left: string;
  right: string;
  edge: string;
  mark: string;
}

const PALETTES: PlatformPalette[] = [
  {
    top: '#F8E8D1',
    left: '#DDBA92',
    right: '#CBA079',
    edge: '#B78960',
    mark: '#8A5C35'
  },
  {
    top: '#DFEAD8',
    left: '#B4C8A8',
    right: '#98B189',
    edge: '#7E9872',
    mark: '#58764F'
  },
  {
    top: '#DDE9EF',
    left: '#B0C8D5',
    right: '#95AEBC',
    edge: '#7996A5',
    mark: '#526E7D'
  },
  {
    top: '#F4DFDA',
    left: '#DAB0A7',
    right: '#C8998F',
    edge: '#B08278',
    mark: '#8B5A51'
  },
  {
    top: '#F6EAC2',
    left: '#DDCA8D',
    right: '#CAB677',
    edge: '#B29D60',
    mark: '#7D692F'
  }
];

/**
 * Canvas painter. All geometry is expressed in the 390vp virtual stage, then
 * scaled once to the real Canvas width. Nothing here mutates game state.
 */
export class GameRenderer {
  private context: CanvasRenderingContext2D;
  private engine: GameEngine;
  private viewHeight: number = 844;

  constructor(context: CanvasRenderingContext2D, engine: GameEngine) {
    this.context = context;
    this.engine = engine;
  }

  render(): void {
    const physicalWidth = this.context.width;
    const physicalHeight = this.context.height;
    if (physicalWidth <= 0 || physicalHeight <= 0) {
      return;
    }

    const scale = physicalWidth / GameConfig.DESIGN_WIDTH;
    this.viewHeight = physicalHeight / scale;
    this.engine.setViewHeight(this.viewHeight);

    this.context.clearRect(0, 0, physicalWidth, physicalHeight);
    this.context.save();
    this.context.scale(scale, scale);

    this.drawBackground();
    this.drawPlatforms();
    this.drawTargetHalo();
    this.drawChargeAura();
    this.drawPlayerShadow();
    this.drawPlayer();
    this.drawFeedback();
    this.drawFrameShade();

    this.context.restore();
  }

  private drawBackground(): void {
    const ctx = this.context;
    const width = GameConfig.DESIGN_WIDTH;
    const height = this.viewHeight;

    const sky = ctx.createLinearGradient(0, 0, 0, height * 0.8);
    sky.addColorStop(0, '#F9F1E4');
    sky.addColorStop(0.55, '#F1E5D3');
    sky.addColorStop(1, '#E8DAC7');
    ctx.fillStyle = sky;
    ctx.fillRect(0, 0, width, height);

    const sunX = width * 0.78;
    const sunY = height * 0.155;
    const halo = ctx.createRadialGradient(sunX, sunY, 8, sunX, sunY, 104);
    halo.addColorStop(0, 'rgba(255, 218, 168, 0.62)');
    halo.addColorStop(0.55, 'rgba(255, 218, 168, 0.18)');
    halo.addColorStop(1, 'rgba(255, 218, 168, 0)');
    ctx.fillStyle = halo;
    ctx.beginPath();
    ctx.arc(sunX, sunY, 104, 0, Math.PI * 2);
    ctx.fill();

    ctx.fillStyle = 'rgba(250, 204, 145, 0.72)';
    ctx.beginPath();
    ctx.arc(sunX, sunY, 35, 0, Math.PI * 2);
    ctx.fill();

    this.drawCloud(this.wrap(width * 0.18 - this.engine.cameraX * 0.035, width + 180) - 90,
      height * 0.16, 1);
    this.drawCloud(this.wrap(width * 0.64 - this.engine.cameraX * 0.055, width + 220) - 70,
      height * 0.26, 0.72);
    this.drawCloud(this.wrap(width * 0.93 - this.engine.cameraX * 0.025, width + 200) - 80,
      height * 0.09, 0.55);

    this.drawSkyline();
    this.drawHills();
    this.drawGround();
    this.drawDust();
  }

  private drawCloud(x: number, y: number, scale: number): void {
    const ctx = this.context;
    ctx.save();
    ctx.fillStyle = 'rgba(255, 253, 247, 0.52)';
    ctx.beginPath();
    ctx.arc(x, y, 22 * scale, Math.PI, Math.PI * 1.72);
    ctx.arc(x + 24 * scale, y - 13 * scale, 27 * scale, Math.PI * 1.08, Math.PI * 1.9);
    ctx.arc(x + 54 * scale, y - 1 * scale, 19 * scale, Math.PI * 1.3, Math.PI * 2.08);
    ctx.arc(x + 62 * scale, y + 8 * scale, 12 * scale, Math.PI * 1.2, Math.PI * 0.5);
    ctx.closePath();
    ctx.fill();
    ctx.restore();
  }

  private drawSkyline(): void {
    const ctx = this.context;
    const width = GameConfig.DESIGN_WIDTH;
    const baseY = this.engine.surfaceY - 112;
    const heights: number[] = [34, 58, 42, 76, 48, 64, 38, 86, 52, 44, 68, 36];
    const widths: number[] = [28, 42, 22, 54, 30, 46, 26, 60, 32, 38, 44, 24];
    const offset = this.wrap(-this.engine.cameraX * 0.06, 520) - 110;

    ctx.save();
    ctx.fillStyle = 'rgba(168, 146, 125, 0.18)';
    for (let i = 0; i < heights.length; i++) {
      const x = offset + i * 52;
      const buildingHeight = heights[i];
      const buildingWidth = widths[i];
      ctx.fillRect(x, baseY - buildingHeight, buildingWidth, buildingHeight + 18);
      ctx.fillRect(x + buildingWidth * 0.3, baseY - buildingHeight - 7, buildingWidth * 0.4, 7);
    }
    ctx.restore();
  }

  private drawHills(): void {
    const ctx = this.context;
    const width = GameConfig.DESIGN_WIDTH;
    const surface = this.engine.surfaceY;

    ctx.save();
    ctx.fillStyle = 'rgba(207, 192, 171, 0.45)';
    ctx.beginPath();
    ctx.moveTo(0, surface - 54);
    ctx.bezierCurveTo(width * 0.16, surface - 128, width * 0.3, surface - 112,
      width * 0.46, surface - 62);
    ctx.bezierCurveTo(width * 0.61, surface - 16, width * 0.76, surface - 94,
      width, surface - 42);
    ctx.lineTo(width, surface + 80);
    ctx.lineTo(0, surface + 80);
    ctx.closePath();
    ctx.fill();

    ctx.fillStyle = 'rgba(216, 202, 182, 0.62)';
    ctx.beginPath();
    ctx.moveTo(0, surface - 12);
    ctx.bezierCurveTo(width * 0.22, surface - 74, width * 0.38, surface - 16,
      width * 0.56, surface - 24);
    ctx.bezierCurveTo(width * 0.74, surface - 32, width * 0.9, surface - 68,
      width, surface - 18);
    ctx.lineTo(width, surface + 46);
    ctx.lineTo(0, surface + 46);
    ctx.closePath();
    ctx.fill();
    ctx.restore();
  }

  private drawGround(): void {
    const ctx = this.context;
    const width = GameConfig.DESIGN_WIDTH;
    const surface = this.engine.surfaceY;
    const height = this.viewHeight;

    const ground = ctx.createLinearGradient(0, surface - 10, 0, height);
    ground.addColorStop(0, '#EADDCB');
    ground.addColorStop(0.5, '#E3D2BC');
    ground.addColorStop(1, '#D7C3AA');
    ctx.fillStyle = ground;
    ctx.fillRect(0, surface - 8, width, height - surface + 8);

    ctx.save();
    ctx.strokeStyle = 'rgba(137, 111, 85, 0.09)';
    ctx.lineWidth = 1;
    for (let i = 0; i < 5; i++) {
      const y = surface + 44 + i * 46;
      ctx.beginPath();
      ctx.moveTo(0, y);
      ctx.bezierCurveTo(width * 0.28, y - 12, width * 0.68, y + 14, width, y - 4);
      ctx.stroke();
    }
    for (let i = 0; i < 10; i++) {
      const x = i * 49 - this.wrap(this.engine.cameraX * 0.22, 490);
      ctx.beginPath();
      ctx.moveTo(x, surface + 20);
      ctx.lineTo(x - 44, height);
      ctx.stroke();
    }
    ctx.restore();
  }

  private drawDust(): void {
    const ctx = this.context;
    const width = GameConfig.DESIGN_WIDTH;
    const height = this.viewHeight;
    const surface = this.engine.surfaceY;
    ctx.save();
    for (let i = 0; i < 16; i++) {
      const baseX = (i * 83 + 27) % width;
      const drift = Math.sin(this.engine.animationTime * 0.32 + i * 0.7) * 10;
      const x = this.wrap(baseX + drift - this.engine.cameraX * 0.04, width);
      const y = surface - 42 - ((i * 47) % Math.max(80, height * 0.34));
      const alpha = 0.1 + (i % 3) * 0.035;
      ctx.fillStyle = `rgba(255, 251, 241, ${alpha})`;
      ctx.beginPath();
      ctx.arc(x, y, 1.4 + (i % 2), 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.restore();
  }

  private drawPlatforms(): void {
    const ctx = this.context;
    const platforms = this.engine.platforms;
    const current = this.engine.currentIndex;
    const start = Math.max(0, current - 2);
    const end = Math.min(platforms.length, current + 4);

    for (let i = start; i < end; i++) {
      const platform = platforms[i];
      const screenX = platform.x - this.engine.cameraX;
      if (screenX < -150 || screenX > GameConfig.DESIGN_WIDTH + 150) {
        continue;
      }
      this.drawPlatform(platform, screenX, i === current);
    }

    // The landing pulse belongs to the platform the player just reached.
    if (this.engine.landingPulse > 0 && current < platforms.length) {
      const currentPlatform = platforms[current];
      this.drawLandingPulse(currentPlatform.x - this.engine.cameraX,
        currentPlatform.width);
    }
  }

  private drawPlatform(platform: Platform, screenX: number, isCurrent: boolean): void {
    const ctx = this.context;
    const topY = this.engine.surfaceY;
    const halfWidth = platform.width / 2;
    const iso = GameConfig.PLATFORM_ISO_HALF_HEIGHT;
    const palette = PALETTES[platform.colorIndex % PALETTES.length];

    ctx.save();

    ctx.fillStyle = 'rgba(87, 66, 45, 0.13)';
    ctx.beginPath();
    ctx.ellipse(screenX, topY + platform.depth + 10, halfWidth * 0.98, 9, 0, 0, Math.PI * 2);
    ctx.fill();

    ctx.fillStyle = palette.left;
    ctx.beginPath();
    ctx.moveTo(screenX - halfWidth, topY);
    ctx.lineTo(screenX, topY + iso);
    ctx.lineTo(screenX, topY + iso + platform.depth);
    ctx.lineTo(screenX - halfWidth, topY + platform.depth);
    ctx.closePath();
    ctx.fill();

    ctx.fillStyle = palette.right;
    ctx.beginPath();
    ctx.moveTo(screenX + halfWidth, topY);
    ctx.lineTo(screenX, topY + iso);
    ctx.lineTo(screenX, topY + iso + platform.depth);
    ctx.lineTo(screenX + halfWidth, topY + platform.depth);
    ctx.closePath();
    ctx.fill();

    ctx.fillStyle = palette.top;
    ctx.beginPath();
    ctx.moveTo(screenX - halfWidth, topY);
    ctx.lineTo(screenX, topY + iso);
    ctx.lineTo(screenX + halfWidth, topY);
    ctx.lineTo(screenX, topY - iso);
    ctx.closePath();
    ctx.fill();

    ctx.globalAlpha = 0.5;
    ctx.strokeStyle = palette.edge;
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.moveTo(screenX - halfWidth, topY);
    ctx.lineTo(screenX, topY + iso);
    ctx.lineTo(screenX + halfWidth, topY);
    ctx.lineTo(screenX, topY - iso);
    ctx.closePath();
    ctx.stroke();
    ctx.globalAlpha = 1;

    // A soft inner diamond reads as a polished top face without textures.
    ctx.globalAlpha = 0.2;
    ctx.fillStyle = '#FFFFFF';
    ctx.beginPath();
    ctx.moveTo(screenX - halfWidth * 0.62, topY);
    ctx.lineTo(screenX, topY + iso * 0.55);
    ctx.lineTo(screenX + halfWidth * 0.62, topY);
    ctx.lineTo(screenX, topY - iso * 0.55);
    ctx.closePath();
    ctx.fill();
    ctx.globalAlpha = 1;

    ctx.fillStyle = palette.mark;
    ctx.globalAlpha = 0.55;
    ctx.beginPath();
    ctx.arc(screenX, topY, 2.8, 0, Math.PI * 2);
    ctx.fill();
    ctx.globalAlpha = 0.3;
    ctx.strokeStyle = palette.mark;
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.ellipse(screenX, topY, 9.5, 3.8, 0, 0, Math.PI * 2);
    ctx.stroke();
    ctx.globalAlpha = 1;

    if (isCurrent) {
      ctx.globalAlpha = 0.24;
      ctx.strokeStyle = '#6D5641';
      ctx.lineWidth = 1;
      ctx.beginPath();
      ctx.ellipse(screenX, topY, halfWidth * 0.8, iso * 0.52, 0, 0, Math.PI * 2);
      ctx.stroke();
      ctx.globalAlpha = 1;
    }

    ctx.restore();
  }

  private drawTargetHalo(): void {
    const nextIndex = this.engine.currentIndex + 1;
    if (nextIndex >= this.engine.platforms.length) {
      return;
    }
    if (this.engine.phase === GamePhase.Falling || this.engine.phase === GamePhase.GameOver) {
      return;
    }

    const next = this.engine.platforms[nextIndex];
    const ctx = this.context;
    const screenX = next.x - this.engine.cameraX;
    const topY = this.engine.surfaceY;
    const pulse = 0.5 + 0.5 * Math.sin(this.engine.animationTime * 3.1);

    ctx.save();
    ctx.globalAlpha = 0.22 + 0.24 * pulse;
    ctx.strokeStyle = '#D77C55';
    ctx.lineWidth = 1.4;
    ctx.beginPath();
    ctx.ellipse(screenX, topY, 16 + pulse * 7, 6 + pulse * 2.8, 0, 0, Math.PI * 2);
    ctx.stroke();
    ctx.globalAlpha = 0.35;
    ctx.fillStyle = '#D77C55';
    ctx.beginPath();
    ctx.arc(screenX, topY, 2.2, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();
  }

  private drawLandingPulse(screenX: number, platformWidth: number): void {
    const ctx = this.context;
    const progress = 1 - this.engine.landingPulse;
    const alpha = Math.max(0, this.engine.landingPulse) * 0.55;
    ctx.save();
    ctx.globalAlpha = alpha;
    ctx.strokeStyle = '#DF7656';
    ctx.lineWidth = 2;
    ctx.beginPath();
    ctx.ellipse(screenX, this.engine.surfaceY,
      18 + progress * platformWidth * 0.44,
      6 + progress * platformWidth * 0.17, 0, 0, Math.PI * 2);
    ctx.stroke();
    ctx.restore();
  }

  private drawChargeAura(): void {
    if (this.engine.phase !== GamePhase.Charging) {
      return;
    }
    const ctx = this.context;
    const progress = this.engine.chargeProgress;
    const x = this.engine.playerX - this.engine.cameraX;
    const y = this.engine.surfaceY + 2;
    ctx.save();
    ctx.globalAlpha = 0.18 + progress * 0.32;
    ctx.strokeStyle = '#D96D4F';
    ctx.lineWidth = 1.6;
    ctx.beginPath();
    ctx.ellipse(x, y, 22 + progress * 24, 7 + progress * 7, 0, 0, Math.PI * 2);
    ctx.stroke();
    ctx.globalAlpha = 0.1 + progress * 0.12;
    ctx.fillStyle = '#E58966';
    ctx.beginPath();
    ctx.ellipse(x, y, 17 + progress * 18, 5 + progress * 5, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();
  }

  private drawPlayerShadow(): void {
    if (this.engine.phase === GamePhase.Falling || this.engine.phase === GamePhase.GameOver) {
      return;
    }
    const platform = this.platformUnderPlayer();
    if (platform === null) {
      return;
    }

    const heightAbove = Math.max(0, this.engine.surfaceY - this.engine.playerY);
    const fade = Math.max(0.06, 0.23 - heightAbove / 700);
    const size = Math.max(0.55, 1 - heightAbove / 420);
    const x = this.engine.playerX - this.engine.cameraX;
    const ctx = this.context;

    ctx.save();
    ctx.globalAlpha = fade;
    ctx.fillStyle = '#4C3A2B';
    ctx.beginPath();
    ctx.ellipse(x, this.engine.surfaceY + 2, 17 * size, 5 * size, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();
  }

  private platformUnderPlayer(): Platform | null {
    const x = this.engine.playerX;
    const current = this.engine.platforms[this.engine.currentIndex];
    if (current !== undefined &&
      Math.abs(x - current.x) <= current.width / 2) {
      return current;
    }
    const nextIndex = this.engine.currentIndex + 1;
    if (nextIndex < this.engine.platforms.length) {
      const next = this.engine.platforms[nextIndex];
      if (Math.abs(x - next.x) <= next.width / 2) {
        return next;
      }
    }
    return null;
  }

  private drawPlayer(): void {
    const ctx = this.context;
    const x = this.engine.playerX - this.engine.cameraX;
    const footY = this.engine.playerY;

    ctx.save();
    ctx.translate(x, footY);
    ctx.rotate(this.engine.playerTilt);
    ctx.scale(this.engine.playerScaleX, this.engine.playerScaleY);

    // Small, contact-like base.
    ctx.fillStyle = '#2A2536';
    ctx.beginPath();
    ctx.ellipse(0, -2.4, 15.5, 5.4, 0, 0, Math.PI * 2);
    ctx.fill();

    // Tapered pawn body.
    ctx.fillStyle = '#302B3E';
    ctx.beginPath();
    ctx.moveTo(-12, -3);
    ctx.bezierCurveTo(-13.5, -18, -10.5, -30, -6, -38);
    ctx.quadraticCurveTo(0, -43.5, 6, -38);
    ctx.bezierCurveTo(10.5, -30, 13.5, -18, 12, -3);
    ctx.closePath();
    ctx.fill();

    // Warm rim light from the top right.
    ctx.strokeStyle = 'rgba(255, 244, 225, 0.18)';
    ctx.lineWidth = 2.4;
    ctx.beginPath();
    ctx.moveTo(7.5, -8);
    ctx.bezierCurveTo(9.5, -21, 7.4, -30, 3.8, -36);
    ctx.stroke();

    // Coral scarf.
    ctx.fillStyle = '#E87657';
    ctx.beginPath();
    ctx.moveTo(-9.8, -37.5);
    ctx.quadraticCurveTo(0, -33.5, 9.8, -37.5);
    ctx.lineTo(7.8, -31.8);
    ctx.quadraticCurveTo(0, -28.5, -7.8, -31.8);
    ctx.closePath();
    ctx.fill();

    ctx.fillStyle = '#C85942';
    ctx.beginPath();
    ctx.moveTo(7.2, -33.5);
    ctx.quadraticCurveTo(16, -30, 18.5, -24.5);
    ctx.quadraticCurveTo(12.5, -25.5, 6.2, -30.4);
    ctx.closePath();
    ctx.fill();

    // Head.
    ctx.fillStyle = '#2F2A3D';
    ctx.beginPath();
    ctx.arc(0, -52, 12.6, 0, Math.PI * 2);
    ctx.fill();

    ctx.strokeStyle = 'rgba(255, 247, 231, 0.35)';
    ctx.lineWidth = 1.8;
    ctx.beginPath();
    ctx.arc(0, -52, 9.2, Math.PI * 1.06, Math.PI * 1.52);
    ctx.stroke();

    // Two tiny eyes keep the silhouette readable at phone scale.
    ctx.fillStyle = '#FFF3DA';
    ctx.beginPath();
    ctx.arc(-4.2, -53.4, 1.4, 0, Math.PI * 2);
    ctx.arc(4.2, -53.4, 1.4, 0, Math.PI * 2);
    ctx.fill();

    ctx.restore();
  }

  private drawFeedback(): void {
    if (this.engine.feedbackRemaining <= 0 || this.engine.feedbackText.length === 0) {
      return;
    }
    const ctx = this.context;
    const total = GameConfig.FEEDBACK_SECONDS;
    const progress = 1 - this.engine.feedbackRemaining / total;
    const fade = this.engine.feedbackRemaining < 0.3 ?
      this.engine.feedbackRemaining / 0.3 : 1;
    const x = this.engine.feedbackX - this.engine.cameraX;
    const y = this.engine.feedbackY - progress * 36;

    let color = '#4E6447';
    if (this.engine.feedbackKind === FeedbackKind.Perfect) {
      color = '#C9683D';
    } else if (this.engine.feedbackKind === FeedbackKind.Miss) {
      color = '#A64E45';
    }

    ctx.save();
    ctx.globalAlpha = fade;
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';

    ctx.font = this.engine.feedbackKind === FeedbackKind.Perfect ?
      'bold 22px sans-serif' : 'bold 19px sans-serif';
    ctx.lineWidth = 4.5;
    ctx.strokeStyle = 'rgba(255, 249, 239, 0.9)';
    ctx.strokeText(this.engine.feedbackText, x, y);
    ctx.fillStyle = color;
    ctx.fillText(this.engine.feedbackText, x, y);

    if (this.engine.feedbackSub.length > 0) {
      ctx.font = '500 12px sans-serif';
      ctx.lineWidth = 3.5;
      ctx.strokeStyle = 'rgba(255, 249, 239, 0.82)';
      ctx.strokeText(this.engine.feedbackSub, x, y + 24);
      ctx.fillStyle = 'rgba(91, 75, 61, 0.82)';
      ctx.fillText(this.engine.feedbackSub, x, y + 24);
    }
    ctx.restore();
  }

  private drawFrameShade(): void {
    const ctx = this.context;
    const width = GameConfig.DESIGN_WIDTH;
    const height = this.viewHeight;

    const top = ctx.createLinearGradient(0, 0, 0, 148);
    top.addColorStop(0, 'rgba(73, 57, 43, 0.10)');
    top.addColorStop(1, 'rgba(73, 57, 43, 0)');
    ctx.fillStyle = top;
    ctx.fillRect(0, 0, width, 148);

    const bottom = ctx.createLinearGradient(0, height - 220, 0, height);
    bottom.addColorStop(0, 'rgba(104, 80, 57, 0)');
    bottom.addColorStop(1, 'rgba(104, 80, 57, 0.12)');
    ctx.fillStyle = bottom;
    ctx.fillRect(0, height - 220, width, 220);
  }

  private wrap(value: number, range: number): number {
    let result = value % range;
    if (result < 0) {
      result += range;
    }
    return result;
  }
}
