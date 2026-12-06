import { ref } from 'vue';

type Profile = { id: string; name: string; color: string };
const key = 'smaho-deck-pc-profile';
function load(): Profile {
  try {
    const p = JSON.parse(localStorage.getItem(key) ?? 'null');
    if (p?.id && p.name && /^#[0-9a-f]{6}$/i.test(p.color)) return p;
  } catch {}
  const palette = [['青', '#60a5fa'], ['赤', '#fb7185'], ['緑', '#4ade80'], ['紫', '#c084fc']] as const;
  const [label, color] = palette[Math.floor(Math.random() * palette.length)]!;
  const fruits = ['りんご', 'ぶどう', 'みかん', 'もも', 'メロン'];
  const name = label + 'の' + fruits[Math.floor(Math.random() * fruits.length)];
  const p = { id: crypto.randomUUID(), color, name };
  localStorage.setItem(key, JSON.stringify(p));
  return p;
}
const profile = ref<Profile>();
export function pcProfile(): Profile { return profile.value ??= load(); }
export function editProfile(field: 'name' | 'color', value: string) {
  const p = pcProfile();
  p[field] = value.trim() || p[field];
  localStorage.setItem(key, JSON.stringify(p));
}
