import { readFile } from 'node:fs/promises';
import { Script } from 'node:vm';

const htmlFiles = ['index.html', 'admin.html'];
let checkedScripts = 0;

for (const file of htmlFiles) {
  const html = await readFile(file, 'utf8');
  const inlineScripts = [...html.matchAll(/<script\b(?![^>]*\bsrc=)[^>]*>([\s\S]*?)<\/script>/gi)];

  if (inlineScripts.length === 0) {
    throw new Error(\`No inline JavaScript blocks found in \${file}\`);
  }

  inlineScripts.forEach((match, index) => {
    new Script(match[1], { filename: \`${file}:inline-\${index + 1}\` });
    checkedScripts += 1;
  });
}

const client = await readFile('supabase/loza-client.js', 'utf8');
new Script(client, { filename: 'supabase/loza-client.js' });

console.log(\`JavaScript syntax checks passed (\${checkedScripts} inline blocks + Supabase client).\`);
