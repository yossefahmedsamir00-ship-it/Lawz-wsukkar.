import { readFileSync } from 'node:fs';
import vm from 'node:vm';

const files = ['index.html', 'admin.html'];
let checked = 0;

for (const file of files) {
  const html = readFileSync(file, 'utf8');
  const tags = /<script\b([^>]*)>([\s\S]*?)<\/script>/gi;
  let match;
  let inlineCount = 0;

  while ((match = tags.exec(html)) !== null) {
    if (/\bsrc\s*=/.test(match[1])) continue;
    inlineCount += 1;
    new vm.Script(match[2], { filename: file + '#inline-' + inlineCount });
    checked += 1;
  }

  if (!inlineCount) throw new Error('No inline scripts found in ' + file);
  console.log('Syntax OK:', file, '(' + inlineCount + ' inline scripts)');
}

new vm.Script(readFileSync('supabase/loza-client.js', 'utf8'), {
  filename: 'supabase/loza-client.js'
});
checked += 1;
console.log('Syntax OK: supabase/loza-client.js');
console.log('Validated', checked, 'JavaScript files/blocks.');
