<script setup lang="ts">
import { readDesign } from '../../lib/deckDesign';
import { computed, ref } from 'vue';
import { Icon } from '@iconify/vue';
import GridButton from '../GridButton.vue';
import { deckButtonLabel, deckPageLabel } from '../../lib/deckLabels';
import { useLayoutStore } from '../../stores/layout';

const props = defineProps<{ connections: number; qrReady: boolean; selectedId: string | null }>();
const emit = defineEmits<{ selectButton: [id: string]; showQr: [] }>();
const store = useLayoutStore();
const selected = computed(() => store.currentButtons.find(button => button.id === props.selectedId));
const designFile = ref<HTMLInputElement>();
const importError = ref('');
async function addDesign(event: Event) {
  const input = event.target as HTMLInputElement;
  const file = input.files?.[0];
  if (!file) return;
  importError.value = '';
  try {
    const design = file.size <= 8192 && readDesign(JSON.parse(await file.text()));
    if (!design) throw new Error();
    const customDesigns = [...(store.layout.customDesigns ?? []).filter(d => d.id !== design.id), design];
    store.updateLayout({ ...store.layout, customDesigns, designId: design.id });
  } catch {
    importError.value = 'デザイン定義を読み込めませんでした。形式と値を確認してください。';
  } finally {
    input.value = '';
  }
}
const icons = [
  ['app-window','アプリ'], ['notebook-pen','メモ'], ['folder','フォルダ'], ['globe','ブラウザ'],
  ['terminal','ターミナル'], ['keyboard','キーボード'], ['copy','コピー'], ['clipboard','貼り付け'],
  ['camera','カメラ'], ['music','音楽'], ['volume-2','音量'], ['mic','マイク'],
  ['monitor','モニター'], ['search','検索'], ['star','お気に入り'], ['lock','ロック'],
];

function changeIcon(name: string) {
  if (!selected.value) return;
  selected.value.icon = 'lucide:' + name;
  store.updateLayout({ ...store.layout });
}

function rename(event: Event) {
  if (!selected.value) return;
  const value = (event.target as HTMLInputElement).value.trim();
  if (value === deckButtonLabel(selected.value)) return;
  selected.value.label = value;
  store.updateLayout({ ...store.layout });
}
</script>

<template>
  <main class="quick">
    <aside>
      <section class="cyber-panel">
        <h2 class="cyber-section-title">スマホを接続</h2>
        <p>PCとスマホを同じネットワークにつなぎ、Androidの「WindowsのQRで接続」で読み取ります。</p>
        <button class="control qr" :disabled="!qrReady" aria-haspopup="dialog" @click="emit('showQr')">
          <Icon icon="lucide:qr-code" />{{ qrReady ? 'QR表示' : 'QR準備中…' }}
        </button>
        <p role="status">{{ connections ? connections + ' 台接続中' : '接続待ち' }}</p>
      </section>
      <section class="cyber-panel">
        <fieldset class="designs">
          <legend class="cyber-section-title">デッキデザイン</legend>
          <label v-for="design in store.designs" :key="design.id">
            <input type="radio" name="deck-design" :checked="store.design.id === design.id"
              @change="store.updateLayout({ ...store.layout, designId: design.id })">{{ design.name }}
          </label>
        </fieldset>
        <button class="control" @click="designFile?.click()">デザインを追加…</button>
        <input ref="designFile" hidden type="file" accept=".json,application/json" @change="addDesign">
        <p v-if="importError" role="alert">{{ importError }}</p>
      </section>
      <section v-if="selected" class="cyber-panel" :key="selected.id">
        <h2 class="cyber-section-title">選択中のボタン</h2>
        <label>ボタン名<input :value="deckButtonLabel(selected)" @change="rename"></label>
        <fieldset>
          <legend>アイコン</legend>
          <div class="palette">
            <button v-for="[name, title] in icons" :key="name" class="control" :title="title" :aria-label="title"
              :aria-pressed="selected.icon === 'lucide:' + name" @click="changeIcon(name)">
              <Icon :icon="'lucide:' + name" />
            </button>
          </div>
        </fieldset>
      </section>
    </aside>
    <section class="cyber-panel">
      <h2 class="cyber-section-title">ボタンを編集</h2>
      <p>デッキから編集するボタンを選んでください。</p>
      <nav aria-label="デッキのページ">
        <button v-for="(page,i) in store.layout.pages" :key="page.id" class="control"
          :aria-pressed="i === store.currentPageIndex" @click="store.setPage(i)">
          {{ deckPageLabel(page.name ?? '') || 'ページ ' + (i+1) }}
        </button>
      </nav>
      <div class="keys" :style="{ gap: store.design.gap + 'px', gridTemplateColumns: 'repeat(' + store.layout.cols + ', minmax(0, 1fr))' }">
        <GridButton tile v-for="button in store.currentButtons" :key="button.id" :button="button" compact
          :selected="selectedId === button.id" :aria-pressed="selectedId === button.id"
          :aria-label="deckButtonLabel(button) || '空きボタン'" @press="emit('selectButton', button.id)" />
      </div>
      <div v-if="selected" class="inline-editor"><slot /></div>
    </section>
  </main>
</template>

<style scoped>
.quick { display:grid; grid-template-columns:minmax(220px,1fr) 2fr; gap:16px; align-items:start; overflow:auto; }
aside { display:grid; gap:16px; }
section { padding:20px; min-width:0; }
p { color:var(--deck-muted); margin:8px 0; }
nav { display:flex; flex-wrap:wrap; gap:8px; margin:12px 0; }
.control, input { border:1px solid var(--deck-line); border-radius:9px; padding:8px 12px; background:var(--deck-control); }
.control:hover, .control[aria-pressed=true] { border-color:var(--deck-accent); }
.qr { display:inline-flex; align-items:center; gap:8px; background:white; color:#233c50; font-weight:700; }
.qr:disabled { opacity:.65; }
.inline-editor { margin-top:16px; border-top:1px solid var(--deck-line); padding-top:16px; }
.designs label { display:flex; align-items:center; gap:9px; cursor:pointer; }
.keys { display:grid; gap:0; grid-auto-rows:minmax(66px,auto); background:var(--theme-bg); border-radius:0; padding:0; }
label { display:grid; gap:5px; margin:12px 0; }
fieldset { margin:12px 0; }
.palette { display:grid; grid-template-columns:repeat(auto-fit,minmax(37px,1fr)); gap:5px; margin-top:5px; }
.palette button { display:grid; place-items:center; padding:8px; }
@media(max-width:700px) { .quick { grid-template-columns:1fr; } }
</style>
