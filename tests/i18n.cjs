const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const assert = require('node:assert/strict');
const root = path.join(__dirname, '../luci-app-nexora/root/www/luci-static/resources');
const source = fs.readFileSync(path.join(root, 'nexora/i18n.js'), 'utf8');
const document = { documentElement: { lang: 'zh-cn' } };
const context = { document, baseclass: { extend: value => value }, _: text => `fallback:${text}` };
const translator = vm.compileFunction(source, Object.keys(context))(...Object.values(context));
assert.equal(translator.translate('Dashboard'), '概览');
for (const lang of ['zh-CN', 'zh_Hans', 'zh-Hans-CN', 'zh-SG', 'zh']) {
  document.documentElement.lang = lang;
  assert.equal(translator.translate('Dashboard'), '概览');
}
for (const lang of ['en', 'de', 'zh-tw', 'zh-hant', '']) {
  document.documentElement.lang = lang;
  assert.equal(translator.translate('Dashboard'), 'fallback:Dashboard');
}
document.documentElement.lang = 'zh-cn';
assert.equal(translator.translate('Unknown message'), 'fallback:Unknown message');
const unchanged = new Set(['IPv4', 'IPv6', 'VPN', 'Nexora v1.2.0']);
let count = 0;
for (const file of fs.readdirSync(path.join(root, 'view/nexora'))) {
  const js = fs.readFileSync(path.join(root, 'view/nexora', file), 'utf8');
  vm.compileFunction(js); // LuCI loads modules inside a function.
  assert.ok(js.includes("'require nexora.i18n as nexoraI18n';"));
  for (const match of js.matchAll(/nexoraI18n\.translate\(('(?:\\.|[^'\\])*'|"(?:\\.|[^"\\])*")\)/g)) {
    const original = vm.runInNewContext(match[1]);
    const translated = translator.translate(original);
    assert.ok(unchanged.has(original) || !translated.startsWith('fallback:'), `${file}: ${original}`);
    if (!unchanged.has(original)) {
      assert.deepEqual(translated.match(/%[sdif]/g), original.match(/%[sdif]/g), original);
    }
    count++;
  }
}
console.log(`PASS: language switching, fallback, 7 module syntax checks, ${count} translation calls and placeholders`);
