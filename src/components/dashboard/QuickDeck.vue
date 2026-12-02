<script setup lang="ts">
import { computed, ref } from 'vue';
import { Icon } from '@iconify/vue';
import { useLayoutStore } from '../../stores/layout';
defineProps<{qr: string; connections: number}>();
defineEmits<{advanced: []; zoom: []}>();
const store = useLayoutStore();
const editing = ref('');
const selected = computed(() => store.currentButtons.find(b => b.id === editing.value));
const label = ref('');
const path = ref('');
function edit(id: string) {
  editing.value = id;
  label.value = selected.value?.label ?? '';
  path.value = selected.value?.appPath ?? '';
}
async function browse() {
  const { open } = await import('@tauri-apps/plugin-dialog');
  const file = await open({ title:'起動するアプリを選択', filters:[{name:'実行ファイル',extensions:['exe']}] });
  if (typeof file === 'string') {
    path.value = file;
    if (!label.value.trim()) label.value = file.split(/[\\/]/).pop()?.replace(/\.exe$/i,'') ?? '';
  }
}
function save() {
  if (!selected.value || !path.value.trim() || !label.value.trim()) return;
  Object.assign(selected.value, {buttonKind:'action', actionType:'app', label:label.value.trim(), appPath:path.value.trim()});
  store.updateLayout({...store.layout});
  editing.value = '';
}
</script>
<template>
  <main class="quick">
    <header><h1>Smaho Deck</h1><button @click="$emit('advanced')">詳細設定</button></header>
    <div class="panels">
      <section><h2>スマホを接続</h2><p>Androidの「WindowsのQRで接続」で読み取ります。</p>
        <button v-if="qr" class="qr" aria-label="接続用QRを拡大" @click="$emit('zoom')"><span v-html="qr" /></button>
        <p v-else>接続用QRを準備しています。</p><p>{{ connections ? connections + ' 台接続中' : '接続待ち' }}</p>
      </section>
      <section><h2>ボタンを編集</h2><p>アプリを割り当てるボタンを選んでください。</p>
        <nav><button v-for="(page,i) in store.layout.pages" :key="page.id" :aria-pressed="i===store.currentPageIndex" @click="store.setPage(i); editing=''">{{ page.name || 'ページ ' + (i+1) }}</button></nav>
        <div class="keys" :style="{gridTemplateColumns:'repeat('+store.layout.cols+', minmax(0,1fr))'}">
          <button v-for="b in store.currentButtons" :key="b.id" :aria-pressed="editing===b.id" @click="edit(b.id)">
            <img v-if="b.icon?.startsWith('data:image/')" :src="b.icon" alt=""><Icon v-else :icon="b.icon || 'lucide:square'"/>{{ b.label || '空き' }}
          </button>
        </div>
        <form v-if="selected" @submit.prevent="save"><h3>アプリ起動を割り当てる</h3>
          <label>ボタン名<input v-model="label" required></label>
          <label>アプリのパス<input v-model="path" required placeholder="例：notepad.exe"></label>
          <button type="button" @click="browse">ファイルから選ぶ…</button>
          <button type="button" @click="label='メモ帳';path='notepad.exe'">メモ帳を指定</button>
          <button type="submit">保存してスマホに反映</button>
        </form>
      </section>
    </div>
  </main>
</template>
<style scoped>
.quick{overflow:auto;color:#e8f3f4;font-family:system-ui,sans-serif;padding:12px}.quick header,.quick nav{display:flex;align-items:center;gap:8px}.quick header{justify-content:space-between;margin-bottom:20px}.quick h1{font-size:26px;font-weight:700}.quick h2{font-size:20px;font-weight:650}.quick p{color:#b6c8ce;margin:8px 0}.panels{display:grid;grid-template-columns:minmax(220px,1fr) 2fr;gap:16px}.quick section{border:1px solid #355059;background:#15242d;border-radius:18px;padding:20px}.quick button,.quick input{border:1px solid #45616a;border-radius:9px;padding:8px;color:inherit;background:#22353e}.quick button:hover,.quick button[aria-pressed=true]{border-color:#73e1ca}.quick .qr{background:white;width:min(220px,100%);padding:12px}.qr :deep(svg){width:100%;height:auto}.keys{display:grid;gap:5px;margin:14px 0}.keys button{display:grid;justify-items:center;align-content:center;gap:5px;overflow:hidden;min-height:58px;overflow-wrap:anywhere}.keys img{width:22px;height:22px;object-fit:contain}.quick form{display:grid;gap:8px}.quick label{display:grid;gap:3px}.quick nav{flex-wrap:wrap}@media(max-width:650px){.panels{grid-template-columns:1fr}}
</style>
