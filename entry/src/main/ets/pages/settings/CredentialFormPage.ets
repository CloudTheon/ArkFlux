/**
 * D14 添加 / 编辑服务凭据
 * 用途二选一 → Endpoint → API Key（默认密文） → 模型名 → 测试连通性 → 保存
 */
import { C, FontSize, Radius, Space } from '../../common/DesignTokens';
import { NavBar, ConfirmDialog } from '../../components/CommonComponents';
import { AppIcon } from '../../components/Icons';
import { ConfigService } from '../../services/ConfigService';
import { ServiceConfig } from '../../model/Entities';
import { AppStorageHost } from '../../common/AppStorageHost';
import { Motion, riseIn } from '../../common/Motion';

@Component
export struct CredentialFormPage {
  @StorageLink('app.isDark') isDark: boolean = false;
  navStack: NavPathStack = new NavPathStack();

  @State private purpose: number = 0;
  @State private endpoint: string = '';
  @State private apiKey: string = '';
  @State private modelName: string = '';
  @State private showKey: boolean = false;
  @State private verifyOk: boolean = false;
  @State private verifyText: string = '';
  @State private verifying: boolean = false;
  @State private editId: string = '';
  @State private savedId: string = '';
  @State private editIsDefault: boolean = false;
  @State private showDelete: boolean = false;

  private cfg: ConfigService = ConfigService.getInstance();

  aboutToAppear(): void {
    this.editId = AppStorage.get<string>('app.editServiceId') ?? '';
    if (this.editId.length > 0) {
      const s = this.cfg.getService(this.editId);
      if (s) {
        this.purpose = s.purpose === 'llm' ? 0 : 1;
        this.endpoint = s.endpoint;
        this.apiKey = s.apiKey;
        this.modelName = s.modelName;
        this.verifyOk = s.verifiedAt > 0;
        this.savedId = s.configId;
        this.editIsDefault = s.isDefault === 1;
        this.verifyText = s.verifiedAt > 0 ? '已验证通过，可直接保存' : '';
      }
    }
  }

  private providerName(): string {
    const e = this.endpoint.toLowerCase();
    if (e.indexOf('deepseek') >= 0) {
      return 'DeepSeek';
    }
    if (e.indexOf('openai') >= 0) {
      return 'OpenAI';
    }
    if (e.indexOf('siliconflow') >= 0) {
      return '硅基流动';
    }
    return this.purpose === 0 ? 'OpenAI 兼容' : '向量服务';
  }

  private canTest(): boolean {
    return this.endpoint.trim().length > 0 && this.apiKey.trim().length > 0 && this.modelName.trim().length > 0;
  }

  build() {
    Stack() {
      Column() {
      NavBar({
        title: this.editId.length > 0 ? '编辑服务凭据' : '添加服务凭据',
        showBack: true, onBack: () => this.navStack.pop(),
        rightText: this.editId.length > 0 ? '删除' : '',
        onRightClick: () => this.showDelete = true
      })

      Scroll() {
        Column() {
          // 用途
          Text('用途')
            .fontSize(11).fontColor(C('t3', this.isDark)).width('100%').margin({ bottom: 7 })
          Row({ space: 8 }) {
            this.purposeChip(0, 'LLM 问答')
            this.purposeChip(1, 'Embedding 向量化')
          }
          .width('100%')

          // Endpoint
          Text('Endpoint')
            .fontSize(11).fontColor(C('t3', this.isDark)).width('100%').margin({ top: 12, bottom: 7 })
          TextInput({ text: this.endpoint, placeholder: 'https://api.deepseek.com/v1' })
            .onChange((v: string) => {
              this.endpoint = v;
              this.verifyOk = false;
              this.verifyText = '';
            })
            .height(40)
            .fontSize(12.5)
            .fontColor(C('t1', this.isDark))
            .backgroundColor(C('card', this.isDark))
            .borderRadius(Radius.btn)
            .border({ width: 1, color: C('line', this.isDark) })
            .padding({ left: 12, right: 12 })

          // API Key
          Text('API Key')
            .fontSize(11).fontColor(C('t3', this.isDark)).width('100%').margin({ top: 12, bottom: 7 })
          Row() {
            TextInput({ text: this.apiKey, placeholder: 'sk-••••••••••••••' })
              .onChange((v: string) => {
                this.apiKey = v;
                this.verifyOk = false;
                this.verifyText = '';
              })
              .type(this.showKey ? InputType.Normal : InputType.Password)
              // 关闭系统内置的眼睛图标，只保留右侧自定义的 eye/eye-off，避免重复
              .showPasswordIcon(false)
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

          // 模型名
          Text('模型名')
            .fontSize(11).fontColor(C('t3', this.isDark)).width('100%').margin({ top: 12, bottom: 7 })
          TextInput({
            text: this.modelName,
            placeholder: this.purpose === 0 ? '例如 deepseek-chat' : '例如 BAAI/bge-m3'
          })
            .onChange((v: string) => {
              this.modelName = v;
              this.verifyOk = false;
              this.verifyText = '';
            })
            .height(40)
            .fontSize(12.5)
            .fontColor(C('t1', this.isDark))
            .backgroundColor(C('card', this.isDark))
            .borderRadius(Radius.btn)
            .border({ width: 1, color: C('line', this.isDark) })
            .padding({ left: 12, right: 12 })

          // 测试结果（就地反馈）
          if (this.verifyText.length > 0) {
            Row({ space: 9 }) {
              AppIcon({
                name: this.verifyOk ? 'check' : 'warning', iconSize: 16,
                iconColor: this.verifyOk ? C('ok', this.isDark) : C('err', this.isDark)
              })
              Text(this.verifyText)
                .fontSize(11.5)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.verifyOk ? C('ok', this.isDark) : C('err', this.isDark))
                .layoutWeight(1)
                .lineHeight(18)
              if (this.verifyOk) {
                Text('重新测试')
                  .fontSize(11.5)
                  .fontColor(C('accent', this.isDark))
                  .onClick(() => this.doTest())
              }
            }
            .width('100%')
            .padding({ left: 13, right: 13, top: 11, bottom: 11 })
            .backgroundColor(this.verifyOk ? C('okSoft', this.isDark) : C('errSoft', this.isDark))
            .borderRadius(Radius.btn)
            .margin({ top: 12 })
            .alignItems(VerticalAlign.Top)
            .transition(riseIn(8))
          }

          // 测试按钮
          if (this.verifyText.length === 0) {
            Text(this.verifying ? '测试中…' : '测试连通性')
              .width('100%')
              .height(40)
              .textAlign(TextAlign.Center)
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.canTest() ? C('accent', this.isDark) : C('t3', this.isDark))
              .backgroundColor(C('accentSoft', this.isDark))
              .borderRadius(Radius.btn)
              .margin({ top: 14 })
              .onClick(() => {
                if (this.canTest() && !this.verifying) {
                  this.doTest();
                }
              })
          }

          // 保存
          Text(this.verifying ? '正在测试…' : '测试连通性并保存')
            .width('100%')
            .height(44)
            .textAlign(TextAlign.Center)
            .fontSize(14.5)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.verifyOk && this.canTest() ? C('brandInk', this.isDark) : C('t3', this.isDark))
            .backgroundColor(this.verifyOk && this.canTest() ? C('brand', this.isDark) : C('graySoft', this.isDark))
            .borderRadius(Radius.btn)
            .margin({ top: 10, bottom: Space.lg })
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
            .onClick(() => {
              if (this.verifyOk && this.canTest()) {
                this.doSave();
              }
            })

          Text('未通过连通性测试的凭据无法保存。密钥经本地加密存储，不会上传。')
            .fontSize(10)
            .fontColor(C('t3', this.isDark))
            .width('100%')
            .textAlign(TextAlign.Center)
            .lineHeight(16)
        }
        .width('100%')
        .padding({ left: Space.sm, right: Space.sm, top: 4 })
      }.width('100%').align(Alignment.TopStart)
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      }
      .width('100%')
      .height('100%')
      .backgroundColor(C('bgCanvas', this.isDark))

      ConfirmDialog({
        visible: this.showDelete,
        title: '删除该服务凭据？',
        message: '删除后需重新填写 API Key 并测试连通性，此操作不可恢复。',
        confirmText: '删除',
        danger: true,
        onConfirm: () => this.doDelete()
      })
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  purposeChip(index: number, label: string) {
    Text(label)
      .fontSize(11)
      .fontWeight(this.purpose === index ? FontWeight.Bold : FontWeight.Normal)
      .fontColor(this.purpose === index ? C('brandInk', this.isDark) : C('t2', this.isDark))
      .backgroundColor(this.purpose === index ? C('brand', this.isDark) : C('card', this.isDark))
      .borderRadius(Radius.pill)
      .border({ width: 1, color: this.purpose === index ? C('brand', this.isDark) : C('line', this.isDark) })
      .padding({ left: 11, right: 11, top: 5, bottom: 5 })
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
      .onClick(() => {
        this.purpose = index;
        this.verifyOk = false;
        this.verifyText = '';
      })
  }

  /** 新凭据只在同用途尚无默认时才自动设为默认，避免测试失败时顶掉现有默认 */
  private shouldBeDefault(): boolean {
    if (this.editId.length > 0) {
      return this.editIsDefault;
    }
    const purpose = this.purpose === 0 ? 'llm' : 'embedding';
    const existing = this.cfg.listServices().filter((s: ServiceConfig) =>
      s.purpose === purpose && s.isDefault === 1);
    return existing.length === 0;
  }

  private async save(): Promise<ServiceConfig> {
    const svc = await this.cfg.saveService({
      configId: this.savedId.length > 0 ? this.savedId : undefined,
      purpose: this.purpose === 0 ? 'llm' : 'embedding',
      provider: this.providerName(),
      endpoint: this.endpoint.trim(),
      apiKey: this.apiKey.trim(),
      modelName: this.modelName.trim(),
      isDefault: this.shouldBeDefault()
    });
    this.savedId = svc.configId;
    return svc;
  }

  private async doTest(): Promise<void> {
    this.verifying = true;
    this.verifyText = '';
    this.verifyOk = false;
    try {
      const svc = await this.save();
      const result = await this.cfg.verifyConnection(svc.configId);
      this.verifyOk = result.ok;
      this.verifyText = result.ok
        ? `连通正常 · ${result.latencyMs}ms · ${this.modelName.trim()}`
        : result.reason;
    } catch (e) {
      // 主密钥不可用（E500）等场景：凭据未保存，就地提示而不是明文落盘
      this.verifyOk = false;
      this.verifyText = e instanceof Error && e.message.length > 0
        ? e.message : 'E500 凭据保存失败，请重试';
    } finally {
      this.verifying = false;
    }
  }

  private doSave(): void {
    AppStorageHost.toast('服务凭据已保存');
    this.navStack.pop();
  }

  private doDelete(): void {
    if (this.savedId.length === 0) {
      return;
    }
    this.cfg.deleteService(this.savedId);
    AppStorageHost.toast('服务凭据已删除');
    this.navStack.pop();
  }
}
