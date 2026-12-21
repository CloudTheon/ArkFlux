import { FormExtensionAbility, formBindingData, formInfo, formProvider } from '@kit.FormKit';
import { Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { WidgetDataProvider } from './WidgetDataProvider';

const DOMAIN: number = 0x0002;

export default class EntryFormAbility extends FormExtensionAbility {
  onAddForm(want: Want): formBindingData.FormBindingData {
    hilog.info(DOMAIN, 'ArkFluxForm', 'onAddForm');
    const formId = want.parameters?.[formInfo.FormParam.IDENTITY_KEY] as string ?? '';
    const data = WidgetDataProvider.buildData(this.context, formId, '2*2');
    return formBindingData.createFormBindingData(data);
  }

  onCastToNormalForm(formId: string): void {
    hilog.info(DOMAIN, 'ArkFluxForm', 'onCastToNormalForm %{public}s', formId);
  }

  onUpdateForm(formId: string): void {
    hilog.info(DOMAIN, 'ArkFluxForm', 'onUpdateForm %{public}s', formId);
    const data = WidgetDataProvider.buildData(this.context, formId, '2*2');
    formProvider.updateForm(formId, formBindingData.createFormBindingData(data)).catch((e: Object) => {
      hilog.error(DOMAIN, 'ArkFluxForm', 'updateForm failed: %{public}s', JSON.stringify(e));
    });
  }

  onChangeFormVisibility(newStatus: Record<string, number>): void {
    hilog.info(DOMAIN, 'ArkFluxForm', 'onChangeFormVisibility');
  }

  onFormEvent(formId: string, message: string): void {
    hilog.info(DOMAIN, 'ArkFluxForm', 'onFormEvent %{public}s %{public}s', formId, message);
  }

  onRemoveForm(formId: string): void {
    hilog.info(DOMAIN, 'ArkFluxForm', 'onRemoveForm %{public}s', formId);
  }

  onAcquireFormState(want: Want): formInfo.FormState {
    return formInfo.FormState.READY;
  }
}
