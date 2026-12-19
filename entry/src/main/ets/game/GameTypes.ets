export enum GamePhase {
  Ready = 0,
  Charging = 1,
  Jumping = 2,
  Landing = 3,
  Falling = 4,
  GameOver = 5
}

export enum FeedbackKind {
  None = 0,
  Normal = 1,
  Perfect = 2,
  Miss = 3
}

export class Platform {
  id: number;
  x: number;
  width: number;
  depth: number;
  colorIndex: number;

  constructor(id: number, x: number, width: number, depth: number, colorIndex: number) {
    this.id = id;
    this.x = x;
    this.width = width;
    this.depth = depth;
    this.colorIndex = colorIndex;
  }
}

export function clamp(value: number, min: number, max: number): number {
  if (value < min) {
    return min;
  }
  if (value > max) {
    return max;
  }
  return value;
}
