import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

// Local dev server proxies /api and /health to the ASP.NET Core API on port 8080.
// In production, Caddy serves dist/ and reverse-proxies /api and /health on the same origin.
export default defineConfig({
  plugins: [react()],
  server: {
    port: 5173,
    proxy: {
      '/api': {
        target: 'http://localhost:8080',
        changeOrigin: false,
      },
      '/health': {
        target: 'http://localhost:8080',
        changeOrigin: false,
      },
    },
  },
});
