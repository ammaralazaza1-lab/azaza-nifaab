const fs = require('fs');
let html = fs.readFileSync('views/index.ejs', 'utf8');
html = html.replace(/<title>.*?<\/title>/, '<title>نبض العزازة — العزازة النفيعاب</title>');
fs.writeFileSync('views/index.ejs', html, 'utf8');

const manifestPath = 'public/manifest.json';
if (fs.existsSync(manifestPath)) {
  const manifest = JSON.parse(fs.readFileSync(manifestPath, 'utf8'));
  manifest.short_name = 'نبض العزازة';
  manifest.name = 'نبض العزازة — العزازة النفيعاب';
  fs.writeFileSync(manifestPath, JSON.stringify(manifest, null, 2), 'utf8');
}
console.log('TITLE_UPDATED_OK');
