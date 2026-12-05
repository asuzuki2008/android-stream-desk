export interface DeckDesign {
  version: 1;
  id: string;
  name: string;
  surface: 'neon' | 'flat' | 'raised';
  gap: number;
  radius: number;
}

export const builtInDesigns: DeckDesign[] = [
  { version: 1, id: 'default', name: 'デフォルト', surface: 'neon', gap: 6, radius: 8 },
  { version: 1, id: 'tile', name: 'タイル', surface: 'flat', gap: 0, radius: 0 },
  { version: 1, id: 'real', name: 'リアル', surface: 'raised', gap: 5, radius: 10 },
];

export function readDesign(value: unknown): DeckDesign | undefined {
  if (!value || typeof value !== 'object') return;
  const { version, id, name, surface, gap, radius } = value as Partial<DeckDesign>;
  if (version !== 1 || typeof id !== 'string' || !/^[a-z][a-z0-9-]{0,47}$/.test(id)
    || builtInDesigns.some(d => d.id === id)
    || typeof name !== 'string' || !name.trim() || name.length > 48
    || (surface !== 'neon' && surface !== 'flat' && surface !== 'raised')
    || typeof gap !== 'number' || !Number.isFinite(gap) || gap < 0 || gap > 16
    || typeof radius !== 'number' || !Number.isFinite(radius) || radius < 0 || radius > 24) return;
  return { version, id, name: name.trim(), surface, gap, radius };
}
