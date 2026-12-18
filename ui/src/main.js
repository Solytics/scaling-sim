import { createApp } from 'vue'
import init from './wasm/webcore.js'
import App from './App.vue'
// self-hosted IBM Plex Sans; latin-ext carries accents beyond Latin-1 (ő, ł)
import '@fontsource/ibm-plex-sans/latin-300.css'
import '@fontsource/ibm-plex-sans/latin-ext-300.css'
import '@fontsource/ibm-plex-sans/latin-400.css'
import '@fontsource/ibm-plex-sans/latin-ext-400.css'
import '@fontsource/ibm-plex-sans/latin-500.css'
import '@fontsource/ibm-plex-sans/latin-ext-500.css'
import '@fontsource/ibm-plex-sans/latin-600.css'
import '@fontsource/ibm-plex-sans/latin-ext-600.css'
import 'katex/dist/katex.min.css'
import './style.css'

init().then(() => createApp(App).mount('#app'))
