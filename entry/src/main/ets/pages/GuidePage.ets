/**
 * A2 首次配置引导（3 步）
 * 步骤 1 添加服务凭据 → 步骤 2 连通性验证 → 步骤 3 完成
 * 支持：返回上一步、点击步骤条回到已完成的步骤、跳过（前两步）
 */
import { C, FontSize, Radius, Space } from '../common/DesignTokens';
import { ConfigService } from '../services/ConfigService';
import { AppStorageHost, AppKeys } from '../common/AppStorageHost';
import { AppIcon } from '../components/Icons';
import { Motion, riseIn } from '../common/Motion';
import { curves } from '@kit.ArkUI';

@Component
export struct GuidePage {
  @StorageLink('app.isDark') isDark: boolean = false;
  navStack: NavPathStack = new NavPathStack();

  @State private step: number = 1;
  /** 已到达的最远步骤，用于步骤条可点击范围 */
  @State private reached: number = 1;
  @State private provider: number = 0;
  @State private endpoint: string = 'https://api.deepseek.com/v1';
  @State private apiKey: string = '';
  @State private modelName: string = 'deepseek-chat';
  @State private showKey: boolean = false;
  @State private verifying: boolean = false;
  @State private verifyOk: boolean = false;
  @State private verifyReason: string = '';
  @State private verifyLatency: number = 0;
  @State private savedConfigId: string = '';
  @State private busy: boolean = false;
  /** 步骤切换方向：1 前进（从右滑入）/ -1 回退（从左滑入） */
  @State private dir: number = 1;
  /** 完成页勾选的弹入动画 */
  @State private pop: boolean = false;

  private providers: string[] = ['DeepSeek', 'OpenAI 兼容', '自定义'];
  private endpoints: string[] = ['https://api.deepseek.com/v1', 'https://api.openai.com/v1', ''];
  private models: string[] = ['deepseek-chat', 'gpt-4o-mini', ''];
  private stepNums: number[] = [1, 2, 3];

  private configService: ConfigService = ConfigService.getInstance();

  build() {
    Column() {
      // 顶部导航：返回 + 跳过
      Row() {
        if (this.step > 1) {
          Row() {
            AppIcon({ name: 'back', iconSize: 20, iconColor: C('t1', this.isDark) })
          }
          .width(34).height(34)
          .borderRadius(10)
          .justifyContent(FlexAlign.Center)
          .onClick(() => this.goBack())
        }
        Blank()
        if (this.step < 3) {
          Text('跳过')
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(C('t3', this.isDark))
            .padding({ left: 8, right: 4 })
            .onClick(() => this.finishGuide())
        }
      }
      .width('100%')
      .height(47)
      .padding({ left: Space.sm, right: Space.sm })

      Stack() {
        if (this.step === 1) {
          Column() {
            this.stepCredential()
          }
          .width('100%').height('100%')
          .transition(this.stepEffect())
        } else if (this.step === 2) {
          Column() {
            this.stepVerify()
          }
          .width('100%').height('100%')
          .transition(this.stepEffect())
        } else {
          Column() {
            this.stepDone()
          }
          .width('100%').height('100%')
          .transition(this.stepEffect())
        }
      }
      .layoutWeight(1)
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor(C('bgCanvas', this.isDark))
  }

  @Builder
  stepCredential() {
    Column() {
        Text('添加服务凭据')
          .fontSize(20)
          .fontWeight(FontWeight.Bolder)
          .fontColor(C('t1', this.isDark))
          .width('100%')
        Text('ArkFlux 不内置大模型，请接入你自己的 API 服务。凭据仅保存在本机。')
          .fontSize(12)
          .fontColor(C('t2', this.isDark))
          .lineHeight(19)
          .width('100%')
          .margin({ top: 6, bottom: 14 })

        Row({ space: 8 }) {
          ForEach(this.providers, (name: string, index: number) => {
            Text(name)
              .fontSize(11)
              .fontWeight(this.provider === index ? FontWeight.Bold : FontWeight.Normal)
              .fontColor(this.provider === index ? C('brandInk', this.isDark) : C('t2', this.isDark))
              .backgroundColor(this.provider === index ? C('brand', this.isDark) : C('card', this.isDark))
              .borderRadius(Radius.pill)
              .border({ width: 1, color: this.provider === index ? C('brand', this.isDark) : C('line', this.isDark) })
              .padding({ left: 11, right: 11, top: 5, bottom: 5 })
              .onClick(() => {
                this.provider = index;
                this.endpoint = this.endpoints[index];
                this.modelName = this.models[index];
              })
          }, (name: string) => name)
        }
        .width('100%')
        .margin({ bottom: 14 })

        // Endpoint
        Row() {
          Text('Endpoint')
            .fontSize(11).fontColor(C('t3', this.isDark)).width(58)
          TextInput({ text: this.endpoint, placeholder: 'https://' })
            .onChange((v: string) => this.endpoint = v)
            .layoutWeight(1)
            .height(40)
            .fontSize(12.5)
            .fontColor(C('t1', this.isDark))
            .backgroundColor(Color.Transparent)
            .padding(0)
        }
        .width('100%').height(40)
        .padding({ left: 12, right: 12 })
        .backgroundColor(C('card', this.isDark))
        .borderRadius(Radius.btn)
        .border({ width: 1, color: C('line', this.isDark) })
        .margin({ bottom: 10 })

        // API Key
        Row() {
          Text('API Key')
            .fontSize(11).fontColor(C('t3', this.isDark)).width(58)
          TextInput({ text: this.apiKey, placeholder: 'sk-••••••••••••' })
            .onChange((v: string) => this.apiKey = v)
            .type(this.showKey ? InputType.Normal : InputType.Password)
            .layoutWeight(1)
            .height(40)
            .fontSize(12.5)
            .fontColor(C('t1', this.isDark))
            .backgroundColor(Color.Transparent)
            .padding(0)
          Row() {
            AppIcon({ name: this.showKey ? 'eye-off' : 'eye', iconSize: 17, iconColor: C('t3', this.isDark) })
          }
          .width(28).height(28)
          .justifyContent(FlexAlign.Center)
          .onClick(() => this.showKey = !this.showKey)
        }
        .width('100%').height(40)
        .padding({ left: 12, right: 8 })
        .backgroundColor(C('card', this.isDark))
        .borderRadius(Radius.btn)
        .border({ width: 1, color: C('line', this.isDark) })
        .margin({ bottom: 10 })

        // 模型名
        Row() {
          Text('模型名')
            .fontSize(11).fontColor(C('t3', this.isDark)).width(58)
          TextInput({ text: this.modelName, placeholder: '例如 deepseek-chat' })
            .onChange((v: string) => this.modelName = v)
            .layoutWeight(1)
            .height(40)
            .fontSize(12.5)
            .fontColor(C('t1', this.isDark))
            .backgroundColor(Color.Transparent)
            .padding(0)
        }
        .width('100%').height(40)
        .padding({ left: 12, right: 12 })
        .backgroundColor(C('card', this.isDark))
        .borderRadius(Radius.btn)
        .border({ width: 1, color: C('line', this.isDark) })

        Blank()

        Text(this.canNext() ? '下一步' : '请填写完整后继续')
          .width('100%')
          .height(44)
          .textAlign(TextAlign.Center)
          .fontSize(14.5)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.canNext() ? C('brandInk', this.isDark) : C('t3', this.isDark))
          .backgroundColor(this.canNext() ? C('brand', this.isDark) : C('graySoft', this.isDark))
          .borderRadius(Radius.btn)
          .margin({ top: 16, bottom: 10 })
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
          .onClick(() => {
            if (this.canNext()) {
              this.goVerify();
            }
          })

        this.stepIndicator()
    }
    .width('100%')
    .padding({ left: Space.sm, right: Space.sm })
    .layoutWeight(1)
  }

  @Builder
  stepVerify() {
    Column() {
      Text('连通性验证')
        .fontSize(20)
        .fontWeight(FontWeight.Bolder)
        .fontColor(C('t1', this.isDark))
        .width('100%')
      Text(this.verifying ? '正在验证凭据可用性与模型可达性…'
        : (this.verifyOk ? '验证通过，可开始问答' : (this.verifyReason.length > 0 ? '验证未通过，可修改配置后重试' : '等待验证')))
        .fontSize(12)
        .fontColor(C('t2', this.isDark))
        .width('100%')
        .margin({ top: 6, bottom: 14 })

      Column() {
        this.verifyRow('Endpoint 可达', this.verifying ? '验证中' : (this.verifyOk ? `${this.verifyLatency}ms` : '——'), this.verifyOk, this.verifying)
        Divider().color(C('line', this.isDark))
        this.verifyRow('鉴权通过', this.verifying ? '验证中' : (this.verifyOk ? '200' : '——'), this.verifyOk, this.verifying)
        Divider().color(C('line', this.isDark))
        this.verifyRow('模型响应正常', this.verifying ? '验证中' : (this.verifyOk ? this.modelName : '——'), this.verifyOk, this.verifying)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 4, bottom: 4 })
      .backgroundColor(C('card', this.isDark))
      .borderRadius(Radius.card)
      .border({ width: 1, color: C('line', this.isDark) })

      if (this.verifyOk) {
        Row({ space: 8 }) {
          AppIcon({ name: 'check', iconSize: 16, iconColor: C('ok', this.isDark), strokeW: 2.4 })
          Text('验证通过，可开始问答')
            .fontSize(12.5).fontWeight(FontWeight.Bold).fontColor(C('ok', this.isDark))
            .layoutWeight(1)
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 12, bottom: 12 })
        .backgroundColor(C('okSoft', this.isDark))
        .borderRadius(Radius.btn)
        .margin({ top: 12 })
        .transition(riseIn(8))
      }

      if (this.verifyReason.length > 0 && !this.verifyOk) {
        Row({ space: 8 }) {
          AppIcon({ name: 'warning', iconSize: 16, iconColor: C('err', this.isDark) })
          Text(this.verifyReason)
            .fontSize(11.5).fontColor(C('err', this.isDark)).layoutWeight(1).lineHeight(18)
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 10, bottom: 10 })
        .backgroundColor(C('errSoft', this.isDark))
        .borderRadius(Radius.btn)
        .margin({ top: 12 })
        .alignItems(VerticalAlign.Top)
        .transition(riseIn(8))
      }

      Blank()

      if (!this.verifyOk) {
        Text(this.verifying ? '验证中…' : '重新验证')
          .width('100%')
          .height(40)
          .textAlign(TextAlign.Center)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(C('accent', this.isDark))
          .backgroundColor(C('accentSoft', this.isDark))
          .borderRadius(Radius.btn)
          .margin({ bottom: 8 })
          .onClick(() => {
            if (!this.verifying) {
              this.doVerify();
            }
          })
      }

      Text('下一步')
        .width('100%')
        .height(44)
        .textAlign(TextAlign.Center)
        .fontSize(14.5)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.verifyOk ? C('brandInk', this.isDark) : C('t3', this.isDark))
        .backgroundColor(this.verifyOk ? C('brand', this.isDark) : C('graySoft', this.isDark))
        .borderRadius(Radius.btn)
        .margin({ bottom: 10 })
        .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
        .onClick(() => {
          if (this.verifyOk) {
            this.dir = 1;
            this.step = 3;
            this.reached = 3;
            this.pop = false;
          }
        })

      this.stepIndicator()
    }
    .layoutWeight(1)
    .width('100%')
    .padding({ left: Space.sm, right: Space.sm })
  }

  @Builder
  verifyRow(label: string, value: string, ok: boolean, running: boolean) {
    Row({ space: 10 }) {
      Circle()
        .width(7).height(7)
        .fill(ok ? C('ok', this.isDark) : (running ? C('warn', this.isDark) : C('t3', this.isDark)))
      Text(label)
        .fontSize(13).fontWeight(FontWeight.Medium).fontColor(C('t1', this.isDark)).layoutWeight(1)
      Text(value)
        .fontSize(11).fontColor(ok ? C('ok', this.isDark) : C('t3', this.isDark))
    }
    .width('100%')
    .height(46)
  }

  @Builder
  stepDone() {
    Column() {
      Column() {
        Row() {
          AppIcon({ name: 'check', iconSize: 34, iconColor: C('ok', this.isDark), strokeW: 2.4 })
        }
        .width(72).height(72).borderRadius(36)
        .backgroundColor(C('okSoft', this.isDark))
        .justifyContent(FlexAlign.Center)
        .scale({ x: this.pop ? 1 : 0.72, y: this.pop ? 1 : 0.72 })
        .opacity(this.pop ? 1 : 0)
        .onAppear(() => {
          animateTo({ duration: Motion.SLOW, curve: curves.springMotion(0.42, 0.7) }, () => {
            this.pop = true;
          });
        })
      }
      .width('100%')
      .justifyContent(FlexAlign.Center)
      .margin({ top: 64 })

      Text('配置完成')
        .fontSize(22)
        .fontWeight(FontWeight.Bolder)
        .fontColor(C('t1', this.isDark))
        .margin({ top: 18 })

      Text('默认使用「严谨问答」。可随时在设置中调整默认模式、添加备用模型或调整检索参数。')
        .fontSize(12)
        .fontColor(C('t2', this.isDark))
        .lineHeight(20)
        .textAlign(TextAlign.Center)
        .constraintSize({ maxWidth: 250 })
        .margin({ top: 8 })
    }
    .layoutWeight(1)
    .width('100%')
    .alignItems(HorizontalAlign.Center)

    Column() {
      Text('开始使用')
        .width('100%')
        .height(44)
        .textAlign(TextAlign.Center)
        .fontSize(14.5)
        .fontWeight(FontWeight.Medium)
        .fontColor(C('brandInk', this.isDark))
        .backgroundColor(C('brand', this.isDark))
        .borderRadius(Radius.btn)
        .enabled(!this.busy)
        .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
        .onClick(() => this.finishGuide())
      this.stepIndicator()
    }
    .width('100%')
    .padding({ left: Space.sm, right: Space.sm, bottom: Space.sm })
  }

  /** 三段式步骤条，可点击回到已完成步骤 */
  @Builder
  stepIndicator() {
    Row({ space: 6 }) {
      ForEach(this.stepNums, (n: number) => {
        Row()
          .width(n === this.step ? 30 : 26)
          .height(4)
          .borderRadius(2)
          .backgroundColor(n <= this.step ? C('brand', this.isDark) : C('line', this.isDark))
          .animation({ duration: Motion.BASE, curve: Curve.FastOutSlowIn })
          .onClick(() => {
            if (n < 3 && n <= this.reached) {
              this.dir = n > this.step ? 1 : -1;
              this.step = n;
            } else {
              AppStorageHost.toast(n === 3 ? '完成验证后即可进入最后一步' : '请先完成当前步骤');
            }
          })
      }, (n: number) => n.toString())
    }
    .width('100%')
    .justifyContent(FlexAlign.Center)
    .padding({ top: 4, bottom: 6 })
  }

  private canNext(): boolean {
    return this.endpoint.trim().length > 0 && this.apiKey.trim().length > 0 && this.modelName.trim().length > 0;
  }

  /** 按方向滑入的步骤转场 */
  private stepEffect(): TransitionEffect {
    const appear: TransitionEffect = TransitionEffect.OPACITY
      .combine(TransitionEffect.translate({ x: this.dir * 26 }))
      .animation({ duration: Motion.BASE, curve: Curve.FastOutSlowIn });
    // 退场只淡出：退场组件的转场在上一帧已绑定，方向会与实际操作相反
    const vanish: TransitionEffect = TransitionEffect.OPACITY
      .animation({ duration: 120, curve: Curve.FastOutLinearIn });
    return TransitionEffect.asymmetric(appear, vanish);
  }

  private goBack(): void {
    this.dir = -1;
    if (this.step === 2) {
      this.step = 1;
    } else if (this.step === 3) {
      this.step = 2;
    }
  }

  private async goVerify(): Promise<void> {
    this.dir = 1;
    this.step = 2;
    this.reached = Math.max(this.reached, 2);
    await this.doVerify();
  }

  private async doVerify(): Promise<void> {
    this.verifying = true;
    this.verifyOk = false;
    this.verifyReason = '';
    try {
      const sc = await this.configService.saveService({
        configId: this.savedConfigId.length > 0 ? this.savedConfigId : undefined,
        purpose: 'llm',
        provider: this.providers[this.provider],
        endpoint: this.endpoint.trim(),
        apiKey: this.apiKey.trim(),
        modelName: this.modelName.trim(),
        isDefault: true
      });
      this.savedConfigId = sc.configId;
      const result = await this.configService.verifyConnection(sc.configId);
      this.verifyOk = result.ok;
      this.verifyLatency = result.latencyMs;
      this.verifyReason = result.ok ? '' : (result.reason.length > 0 ? result.reason : 'E200 服务凭据无效或已过期，请检查 API Key 后重新验证。');
    } catch (e) {
      // 主密钥不可用（E500）等场景：凭据未保存，就地提示而不是明文落盘
      this.verifyOk = false;
      this.verifyReason = e instanceof Error && e.message.length > 0
        ? e.message : 'E500 凭据保存失败，请重试';
    } finally {
      this.verifying = false;
    }
  }

  private finishGuide(): void {
    this.busy = true;
    this.configService.saveAppConfig({ setupDone: true, defaultMode: 'multi' });
    AppStorage.setOrCreate<boolean>(AppKeys.SETUP_DONE, true);
    AppStorageHost.markIntroSeen();
    this.busy = false;
  }
}
