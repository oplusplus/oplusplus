import { defineConfig } from 'astro/config';
import starlight from '@astrojs/starlight';

export default defineConfig({
  site: 'https://oplusplus.org',
  integrations: [
    // The pages are in src/content/docs/docs, which makes them /docs/….
    starlight({
      title: 'O++',
      logo: { src: './public/favicon.svg', replacesTitle: true },
      favicon: '/favicon.svg',
      disable404Route: true,
      social: [{ icon: 'github', label: 'GitHub', href: 'https://github.com/oplusplus/oplusplus' }],
      editLink: { baseUrl: 'https://github.com/oplusplus/oplusplus/edit/main/website/' },
      customCss: ['@fontsource-variable/space-grotesk', '@fontsource/ibm-plex-mono/latin-400.css', './src/docs/docs.css'],
      // The site is always dark.
      components: { ThemeProvider: './src/docs/none.astro', ThemeSelect: './src/docs/none.astro' },
      expressiveCode: { themes: ['github-dark'], shiki: { langAlias: { blood: 'rust' } } },
      sidebar: [
        { label: 'Start', items: ['docs', 'docs/install', 'docs/command-line'] },
        { label: 'Guides', items: [{ autogenerate: { directory: 'docs/guides' } }] },
        { label: 'How it works', items: [{ autogenerate: { directory: 'docs/internals' } }] },
        { label: 'Development', collapsed: true, items: [{ autogenerate: { directory: 'docs/dev' } }] },
        { label: 'More', items: ['docs/comparison', 'docs/limits', { label: 'Playground', link: '/playground/' }] },
      ],
    }),
  ],
});
