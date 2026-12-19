import { common } from '@kit.AbilityKit';
import { displaySync } from '@kit.ArkGraphics2D';
import { BestScoreStore } from '../data/BestScoreStore';
import { GameConfig } from '../game/GameConfig';
import { GameEngine } from '../game/GameEngine';
import { GameRenderer } from '../game/GameRenderer';
import { GamePhase } from '../game/GameTypes';

@Entry
@Component
struct Index {
  @State score: number = 0;
  @State bestScore: number = 0;
  @State powerPercent: number = 0;
  @State centerStreak: number = 0;
  @State phase: GamePhase = GamePhase.Ready;
  @State gameOverVisible: boolean = false;
  @State finalScore: number = 0;
  @State finalPerfects: number = 0;
  @State finalBestStreak: number = 0;
  @State newRecord: boolean = false;

  private engine: GameEngine = new GameEngine();
  private canvasContext: CanvasRenderingContext2D =
    new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private renderer: GameRenderer | null = null;
  private scoreStore: BestScoreStore | null = null;
  private frameSync: displaySync.DisplaySync | null = null;
  private frameHandler: (info: displaySync.IntervalInfo) => void =
    (info: displaySync.IntervalInfo): void => {
      this.onFrame(info);
    };
  private lastFrameTimestamp: number = 0;
  private canvasReady: boolean = false;
  private loopRunning: boolean = false;
  private activeTouchId: number = -1;
  private bestAtRoundStart: number = 0;
  private bestLoaded: boolean = false;
  private lastPhase: GamePhase = GamePhase.Ready;
  private saveChain: Promise<void> = Promise.resolve();

  onPageShow(): void {
    this.ensureScoreStore();
    this.startLoop();
  }

  onPageHide(): void {
    this.stopLoop();
    this.engine.cancelCharge();
    this.activeTouchId = -1;
    this.saveBestScore();
  }

  aboutToDisappear(): void {
    this.stopLoop();
    this.saveBestScore();
    if (this.frameSync !== null) {
      this.frameSync.off('frame', this.frameHandler);
      this.frameSync = null;
    }
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Canvas(this.canvasContext)
        .width('100%')
        .height('100%')
        .backgroundColor('#F4E9DC')
        .onReady(() => {
          this.onCanvasReady();
        })
        .onTouch((event: TouchEvent) => {
          this.handleTouch(event);
        })

      this.buildHudLayer()

      if (this.gameOverVisible) {
        this.buildGameOverLayer()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F4E9DC')
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }

  @Builder
  buildHudLayer() {
    Column() {
      Row() {
        Column({ space: 1 }) {
          Text('SCORE')
            .fontSize(10)
            .fontWeight(FontWeight.Medium)
            .fontColor('#8F7F70')
            .letterSpacing(3)
          Text(this.score.toString())
            .fontSize(48)
            .fontWeight(FontWeight.Bold)
            .fontColor('#2D2839')
            .fontFamily('HarmonyOS Sans')
        }
        .alignItems(HorizontalAlign.Start)

        Blank()

        Column({ space: 7 }) {
          Row({ space: 6 }) {
            Text('●')
              .fontSize(9)
              .fontColor('#E76F51')
            Text('跳一跳')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor('#5E5044')
              .letterSpacing(1)
          }

          Row({ space: 6 }) {
            Text('BEST')
              .fontSize(9)
              .fontWeight(FontWeight.Medium)
              .fontColor('#978472')
              .letterSpacing(1)
            Text(this.bestScore.toString())
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor('#463B33')
          }
          .padding({ left: 11, right: 11, top: 6, bottom: 6 })
          .backgroundColor('#B8FFFDF7')
          .borderRadius(15)
          .border({ width: 1, color: '#B3FFFFFF' })
        }
        .alignItems(HorizontalAlign.End)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)

      Blank()

      this.buildBottomPanel()
    }
    .width('100%')
    .height('100%')
    .padding({ top: 52, left: 22, right: 22, bottom: 34 })
    .hitTestBehavior(HitTestMode.None)
  }

  @Builder
  buildBottomPanel() {
    Column({ space: 10 }) {
      if (this.centerStreak >= 2) {
        Row({ space: 6 }) {
          Text('完美连击')
            .fontSize(10)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FFF2E5')
            .letterSpacing(1)
          Text(`×${this.centerStreak}`)
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FFFFFF')
          Text('额外加分中')
            .fontSize(10)
            .fontColor('#FFD9C8')
        }
        .padding({ left: 13, right: 13, top: 7, bottom: 7 })
        .backgroundColor('#D9C35D3F')
        .borderRadius(18)
      }

      Column({ space: 8 }) {
        Row({ space: 10 }) {
          Text('蓄力')
            .fontSize(10)
            .fontWeight(FontWeight.Medium)
            .fontColor('#796A5C')
            .letterSpacing(1)

          Stack({ alignContent: Alignment.Start }) {
            Row()
              .width('100%')
              .height(6)
              .backgroundColor('#263D3428')
              .borderRadius(3)
            Row()
              .width(`${this.powerPercent}%`)
              .height(6)
              .linearGradient({
                angle: 90,
                colors: [['#F1B36B', 0.0], ['#E36F52', 1.0]]
              })
              .borderRadius(3)
          }
          .height(6)
          .layoutWeight(1)

          Text(this.phase === GamePhase.Ready ? 'HOLD' :
            (this.phase === GamePhase.Charging ? `${this.powerPercent}%` : '···'))
            .fontSize(10)
            .fontWeight(FontWeight.Medium)
            .fontColor('#9A8877')
            .width(38)
            .textAlign(TextAlign.End)
        }

        Text(this.footerHint())
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor('#625548')
          .letterSpacing(0.3)
      }
      .width('100%')
      .padding({ left: 17, right: 17, top: 13, bottom: 14 })
      .backgroundColor('#C7FFFCF5')
      .borderRadius(20)
      .border({ width: 1, color: '#B3FFFFFF' })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
    .hitTestBehavior(HitTestMode.None)
  }

  @Builder
  buildGameOverLayer() {
    Stack() {
      Column() {
        Row()
          .width(34)
          .height(4)
          .backgroundColor('#E8C6A4')
          .borderRadius(2)

        Text('ROUND OVER')
          .fontSize(10)
          .fontWeight(FontWeight.Medium)
          .fontColor('#9B8775')
          .letterSpacing(3)
          .margin({ top: 22 })

        Text(this.newRecord ? '新纪录' : '本局结束')
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .fontColor('#4B4037')
          .margin({ top: 7 })

        Row({ space: 6 }) {
          Text(this.finalScore.toString())
            .fontSize(74)
            .fontWeight(FontWeight.Bold)
            .fontColor('#2E2938')
            .fontFamily('HarmonyOS Sans')
          Text('分')
            .fontSize(18)
            .fontWeight(FontWeight.Medium)
            .fontColor('#8A7766')
            .margin({ top: 36 })
        }
        .alignItems(VerticalAlign.Center)
        .margin({ top: -4 })

        if (this.newRecord) {
          Row({ space: 6 }) {
            Text('NEW BEST')
              .fontSize(9)
              .fontWeight(FontWeight.Bold)
              .fontColor('#FFFFFF')
              .letterSpacing(1)
            Text('刷新最高分')
              .fontSize(11)
              .fontColor('#FFF5E9')
          }
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .backgroundColor('#E06F50')
          .borderRadius(14)
          .margin({ top: 2, bottom: 4 })
        }

        Row({ space: 10 }) {
          Column({ space: 5 }) {
            Text('最高分')
              .fontSize(11)
              .fontColor('#9A8877')
            Text(this.bestScore.toString())
              .fontSize(21)
              .fontWeight(FontWeight.Bold)
              .fontColor('#4B4037')
          }
          .layoutWeight(1)
          .padding({ top: 12, bottom: 12 })
          .backgroundColor('#F6EEE3')
          .borderRadius(16)

          Column({ space: 5 }) {
            Text('完美落地')
              .fontSize(11)
              .fontColor('#9A8877')
            Text(`${this.finalPerfects} 次`)
              .fontSize(21)
              .fontWeight(FontWeight.Bold)
              .fontColor('#4B4037')
          }
          .layoutWeight(1)
          .padding({ top: 12, bottom: 12 })
          .backgroundColor('#F6EEE3')
          .borderRadius(16)
        }
        .width('100%')
        .margin({ top: 14 })

        Row({ space: 6 }) {
          Text('本局最高中心连击')
            .fontSize(11)
            .fontColor('#958372')
          Text(`×${this.finalBestStreak}`)
            .fontSize(12)
            .fontWeight(FontWeight.Bold)
            .fontColor('#C76649')
        }
        .margin({ top: 14, bottom: 18 })

        Button('再来一局', { type: ButtonType.Capsule })
          .width('100%')
          .height(52)
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFF9F1')
          .backgroundColor('#302B3E')
          .stateEffect(true)
          .onClick(() => {
            this.restartGame();
          })

        Text('最高分已保存在本机')
          .fontSize(10)
          .fontColor('#B09E8C')
          .margin({ top: 12 })
      }
      .width('86%')
      .padding({ left: 26, right: 26, top: 24, bottom: 22 })
      .alignItems(HorizontalAlign.Center)
      .backgroundColor('#FFFDF8')
      .borderRadius(30)
      .shadow({ radius: 32, color: '#4D2B2430', offsetX: 0, offsetY: 16 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('rgba(43, 36, 48, 0.48)')
    .onClick(() => {
    })
  }

  private onCanvasReady(): void {
    const physicalWidth = this.canvasContext.width;
    const physicalHeight = this.canvasContext.height;
    if (physicalWidth <= 0 || physicalHeight <= 0) {
      return;
    }
    const scale = physicalWidth / GameConfig.DESIGN_WIDTH;
    this.engine.setViewHeight(physicalHeight / scale);
    this.renderer = new GameRenderer(this.canvasContext, this.engine);
    this.canvasReady = true;
    this.renderer.render();
    this.ensureScoreStore();
    this.startLoop();
  }

  private startLoop(): void {
    if (!this.canvasReady || this.loopRunning) {
      return;
    }
    if (this.frameSync === null) {
      const sync = displaySync.create();
      const range: ExpectedFrameRateRange = { expected: 60, min: 30, max: 120 };
      sync.setExpectedFrameRateRange(range);
      sync.on('frame', this.frameHandler);
      this.frameSync = sync;
    }
    this.lastFrameTimestamp = 0;
    this.frameSync.start();
    this.loopRunning = true;
  }

  private stopLoop(): void {
    if (this.frameSync !== null && this.loopRunning) {
      this.frameSync.stop();
    }
    this.loopRunning = false;
    this.lastFrameTimestamp = 0;
  }

  private onFrame(info: displaySync.IntervalInfo): void {
    if (!this.canvasReady || this.renderer === null) {
      return;
    }

    let deltaSeconds = 1 / 60;
    if (this.lastFrameTimestamp > 0) {
      const rawDelta = (info.timestamp - this.lastFrameTimestamp) / 1_000_000_000;
      deltaSeconds = Math.max(0, Math.min(rawDelta, 0.05));
    }
    this.lastFrameTimestamp = info.timestamp;

    this.engine.update(deltaSeconds, Date.now());
    this.syncHud();
    this.renderer.render();
  }

  private syncHud(): void {
    if (this.engine.score !== this.score) {
      this.score = this.engine.score;
      if (this.score > this.bestScore) {
        this.bestScore = this.score;
      }
    }

    if (this.engine.centerStreak !== this.centerStreak) {
      this.centerStreak = this.engine.centerStreak;
    }

    const percent = this.engine.phase === GamePhase.Charging ?
      Math.round(this.engine.chargeProgress * 100) : 0;
    if (percent !== this.powerPercent) {
      this.powerPercent = percent;
    }

    if (this.engine.phase !== this.lastPhase) {
      this.lastPhase = this.engine.phase;
      this.phase = this.engine.phase;
      if (this.engine.phase === GamePhase.GameOver && !this.gameOverVisible) {
        this.showGameOver();
      }
    }
  }

  private showGameOver(): void {
    this.finalScore = this.score;
    this.finalPerfects = this.engine.perfectCount;
    this.finalBestStreak = this.engine.maxCenterStreak;
    this.newRecord = this.finalScore > 0 && this.finalScore > this.bestAtRoundStart;
    this.gameOverVisible = true;
    this.saveBestScore();
  }

  private restartGame(): void {
    this.engine.reset();
    this.score = 0;
    this.powerPercent = 0;
    this.centerStreak = 0;
    this.finalScore = 0;
    this.finalPerfects = 0;
    this.finalBestStreak = 0;
    this.newRecord = false;
    this.gameOverVisible = false;
    this.bestAtRoundStart = this.bestScore;
    this.lastPhase = this.engine.phase;
    this.phase = this.engine.phase;
    this.activeTouchId = -1;
    this.lastFrameTimestamp = 0;
    if (this.renderer !== null) {
      this.renderer.render();
    }
    this.startLoop();
  }

  private handleTouch(event: TouchEvent): void {
    if (!this.canvasReady || this.gameOverVisible) {
      return;
    }

    if (event.type === TouchType.Down) {
      if (this.activeTouchId !== -1) {
        return;
      }
      const touchId = event.changedTouches.length > 0 ? event.changedTouches[0].id : 0;
      if (this.engine.beginCharge(Date.now())) {
        this.activeTouchId = touchId;
      }
    } else if (event.type === TouchType.Up) {
      if (event.changedTouches.length > 0 &&
        this.activeTouchId !== -1 &&
        event.changedTouches[0].id !== this.activeTouchId) {
        return;
      }
      this.engine.releaseCharge(Date.now());
      this.activeTouchId = -1;
    } else if (event.type === TouchType.Cancel) {
      if (event.changedTouches.length > 0 &&
        this.activeTouchId !== -1 &&
        event.changedTouches[0].id !== this.activeTouchId) {
        return;
      }
      this.engine.cancelCharge();
      this.activeTouchId = -1;
    }
  }

  private footerHint(): string {
    if (this.phase === GamePhase.Charging) {
      return '松开手指，起跳';
    }
    if (this.phase === GamePhase.Jumping) {
      return '飞跃中…';
    }
    if (this.phase === GamePhase.Landing) {
      return '稳稳落地';
    }
    if (this.phase === GamePhase.Falling) {
      return '落空了…';
    }
    return '长按屏幕蓄力 · 松开起跳';
  }

  private ensureScoreStore(): void {
    if (this.scoreStore !== null) {
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    this.scoreStore = new BestScoreStore(hostContext as common.UIAbilityContext);
    this.bestAtRoundStart = this.bestScore;
    this.loadBestScore();
  }

  private async loadBestScore(): Promise<void> {
    const store = this.scoreStore;
    if (store === null) {
      return;
    }
    const bestBeforeLoad = this.bestScore;
    const stored = await store.loadBestScore();
    this.bestLoaded = true;
    if (stored > this.bestScore) {
      this.bestScore = stored;
    }
    if (this.score === 0) {
      this.bestAtRoundStart = this.bestScore;
    } else {
      this.bestAtRoundStart = Math.max(this.bestAtRoundStart, stored);
    }
    if (bestBeforeLoad > stored) {
      this.saveBestScore();
    }
  }

  private saveBestScore(): void {
    const store = this.scoreStore;
    if (store === null || !this.bestLoaded) {
      return;
    }
    const value = this.bestScore;
    this.saveChain = this.saveChain.then((): Promise<void> => {
      return store.saveBestScore(value);
    });
  }
}
