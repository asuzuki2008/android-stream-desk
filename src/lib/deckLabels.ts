import type { ButtonConfig } from '../types';
import { currentLocale } from '../i18n';

// Match both the original ID and label so renamed keys keep their user's text.
const stockLabels: Record<string, [string, string]> = {
  btn_1: ['Copy', 'コピー'],
  btn_2: ['Paste', '貼り付け'],
  btn_3: ['Screenshot', 'スクリーンショット'],
  btn_4: ['Search', '検索'],
  btn_5: ['Play/Pause', '再生・一時停止'],
  btn_6: ['Volume (+)', '音量を上げる'],
  btn_7: ['Volume (-)', '音量を下げる'],
  btn_8: ['Terminal', 'ターミナル'],
  btn_10: ['Mute', 'ミュート'],
  btn_11: ['Previous track', '前の曲'],
  btn_12: ['Next track', '次の曲'],
  btn_9: ['Lock screen', '画面をロック'],
};

export function deckButtonLabel(button: ButtonConfig): string {
  if (currentLocale() !== 'ja') return button.label;
  const stock = stockLabels[button.id];
  if (stock && button.label === stock[0]) return stock[1];
  if (button.icon === 'mdi:button' && /^Button \d+$/.test(button.label)) {
    return button.label.replace('Button ', 'ボタン ');
  }
  return button.label;
}

export function deckPageLabel(name: string): string {
  return currentLocale() === 'ja' ? name.replace(/^Page (\d+)$/, 'ページ $1') : name;
}
