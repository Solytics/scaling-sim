import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'
import tailwindcss from '@tailwindcss/vite'

// Built into web/ next to web/reports/ (nginx serves web/); the Makefile clears old assets.
// Absolute base: prerendered pages live in subdirectories (/en/tour/3/).
export default defineConfig({
  base: '/',
  plugins: [vue(), tailwindcss()],
  build: { outDir: '../web', emptyOutDir: false },
  test: { environment: 'node' },
})
