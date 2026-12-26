/// <reference types="vite/client" />

interface ImportMetaEnv {
  readonly VITE_LUQMIND_OFFLINE?: string
}

interface ImportMeta {
  readonly env: ImportMetaEnv
}
