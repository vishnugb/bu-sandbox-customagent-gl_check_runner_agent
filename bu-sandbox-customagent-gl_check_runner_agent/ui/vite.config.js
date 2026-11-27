import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'
import fs from 'node:fs'
import path from 'node:path'

// The API port comes from agents/gl_check_runner_agent/.env (API_PORT), default 8001,
// so `npm run dev` always talks to the same port as `python main.py --serve`.
function apiPort() {
  try {
    const env = fs.readFileSync(path.resolve(__dirname, '../agents/gl_check_runner_agent/.env'), 'utf8')
    const m = env.match(/^\s*API_PORT\s*=\s*"?(\d+)"?/m)
    if (m) return m[1]
  } catch { /* no .env: use the default */ }
  return process.env.API_PORT || '8001'
}
const target = process.env.API_URL || `http://127.0.0.1:${apiPort()}`

// npm run dev -> http://localhost:5173 (API proxied to the Python server)
export default defineConfig({
  plugins: [react()],
  server: { port: 5173, proxy: { '/api': { target, changeOrigin: true } } },
  // fixed file names (app.js / app.css) so copying ui/dist never leaves index.html pointing at a missing file
  build: {
    outDir: 'dist', emptyOutDir: true,
    rollupOptions: { output: { entryFileNames: 'assets/app.js', chunkFileNames: 'assets/[name].js',
      assetFileNames: 'assets/[name][extname]' } }
  }
})
