import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import QRCode from 'qrcode';

// This uses the PNG encoder shipped with qrcode.
const require = createRequire(import.meta.url);
const { PNG } = require(require.resolve('pngjs', { paths: [require.resolve('qrcode')] }));
const configDir = path.join(process.env.APPDATA, 'com.ania.android.stream.desk');
const read = name => JSON.parse(fs.readFileSync(path.join(configDir, name), 'utf8'));
const { token } = read('pairing.json');
const { wsPort } = read('server.json');
if (!token || !wsPort) throw new Error('Windows host pairing configuration is incomplete');
const query = new URLSearchParams({ v: '1', host: '10.0.2.2', wsPort: String(wsPort), token });
const tile = PNG.sync.read(await QRCode.toBuffer('android-stream-desk://connect?' + query, { scale: 3, margin: 4 }));
const frame = new PNG({ width: 1280, height: 720 });
frame.data.fill(255);
// CameraX crops the sensor differently in portrait and landscape. Keep a full QR inside either crop.
for (let y = 0; y + tile.height <= frame.height; y += tile.height) {
  for (let x = 0; x + tile.width <= frame.width; x += tile.width) {
    PNG.bitblt(tile, frame, 0, 0, tile.width, tile.height, x, y);
  }
}
fs.writeFileSync(process.argv[2], PNG.sync.write(frame), { flag: 'wx' });
