import { ref } from 'vue';

type Profile = { id: string; name: string; color: string };
const key = 'smaho-deck-pc-profile';
function load(): Profile {
  try {
    const p = JSON.parse(localStorage.getItem(key) ?? 'null');
    if (p?.id && typeof p.name === 'string' && p.name && /^#[0-9a-f]{6}$/i.test(p.color)) {
      if (!p.nameFormat) {
        p.name = p.name.replace(/^(青|赤|緑|紫)の(りんご|ぶどう|みかん|もも|メロン)$/, '$1$2');
        p.nameFormat = 2;
        localStorage.setItem(key, JSON.stringify(p));
      }
      return p;
    }
  } catch {}
  const palette = [['青', '#60a5fa'], ['赤', '#fb7185'], ['緑', '#4ade80'], ['紫', '#c084fc']] as const;
  const [label, color] = palette[Math.floor(Math.random() * palette.length)]!;
  const fruits = ['りんご', 'ぶどう', 'みかん', 'もも', 'メロン'];
  const name = label + fruits[Math.floor(Math.random() * fruits.length)];
  const p = { id: crypto.randomUUID(), color, name, nameFormat: 2 };
  localStorage.setItem(key, JSON.stringify(p));
  return p;
}
const profile = ref<Profile>();
export function pcProfile(): Profile {
  if (!profile.value) profile.value = load();
  return profile.value;
}
export function editProfile(field: 'name' | 'color', value: string) {
  const p = pcProfile();
  p[field] = value.trim() || p[field];
  localStorage.setItem(key, JSON.stringify(p));
}
