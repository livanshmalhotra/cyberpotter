import react from '@vitejs/plugin-react';
import { defineConfig } from 'vite';

// The panel is served at /admin/ by the API (after `npm run build`), or by
// Vite in development, which passes /v1 calls on to the API on port 3000.
export default defineConfig({
  base: '/admin/',
  plugins: [react()],
  server: {
    port: 5173,
    proxy: { '/v1': 'http://localhost:3000' },
  },
  build: { outDir: 'dist', sourcemap: false },
});
