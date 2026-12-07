import template from '../../branding/smaho-deck.svg?raw';
import { Image as NativeImage } from '@tauri-apps/api/image';
import { getCurrentWindow } from '@tauri-apps/api/window';
import { invoke } from '@tauri-apps/api/core';

export function pcIconUrl(color: string): string {
  const background = /^#[0-9a-f]{6}$/i.test(color) ? color : '#ffffff';
  const [r, g, b] = [1, 3, 5].map(start => {
    const value = parseInt(background.slice(start, start + 2), 16) / 255;
    return value <= 0.04045 ? value / 12.92 : ((value + 0.055) / 1.055) ** 2.4;
  }) as [number, number, number];
  const darkBackground = 0.2126 * r + 0.7152 * g + 0.0722 * b < 0.179;
  const svg = template.replace('fill="white"', `fill="${background}"`)
    .replace('#193747', darkBackground ? '#83a9b5' : '#406170')
    .replace('#008d86', darkBackground ? '#e1f7f4' : '#193747')
    .replaceAll('stroke="white"', darkBackground ? 'stroke="#193747"' : 'stroke="white"');
  return 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(svg);
}

export async function setPcWindowIcon(url: string) {
  const image = new Image();
  image.src = url;
  await image.decode();
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = 128;
  const ctx = canvas.getContext('2d');
  if (!ctx) throw new Error('Cannot render PC icon');
  ctx.drawImage(image, 0, 0, 128, 128);
  const rgba = ctx.getImageData(0, 0, 128, 128).data;
  const icon = await NativeImage.new(new Uint8Array(rgba.buffer), 128, 128);
  try {
    await getCurrentWindow().setIcon(icon);
    await invoke('sync_large_window_icon');
  } finally {
    await icon.close();
  }
}
