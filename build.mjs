import { readFile, writeFile } from 'node:fs/promises';

const [destination = 'Forma.html'] = process.argv.slice(2);
const [html, css, domain, backup, app] = await Promise.all(
  ['index.html', 'styles.css', 'domain.mjs', 'backup.mjs', 'app.mjs'].map(file =>
    readFile(new URL(file, import.meta.url), 'utf8')),
);
const bundle = [domain, backup, app].map(source =>
  source.replace(/^import .* from '.+?';\n/gm, '').replace(/^export /gm, '')).join('\n');
await writeFile(destination, html
  .replace(/^\s*<link rel="(?:manifest|apple-touch-icon|icon)"[^>]*>\n/gm, '\n')
  .replace('<link rel="stylesheet" href="styles.css">', () => `<style>\n${css}\n</style>`)
  .replace('<script type="module" src="app.mjs"></script>', () => `<script type="module">\n${bundle}\n</script>`));
