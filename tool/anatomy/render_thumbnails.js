// Renders assets/workout/thumbs/{male,female}/ (and dark/ inside each for the dark
// theme) from the figures with the app's own viewer.
//   node tool/anatomy/render_thumbnails.js path/to/model-viewer.min.js
// Needs Playwright with Chromium. The viewer file ships with model_viewer_plus.
const fs = require('fs'), http = require('http'), path = require('path');
const {chromium} = require('playwright');

const assets = path.join(__dirname, '../../assets/workout');
const routes = {
  '/model-viewer.js': [process.argv[2], 'text/javascript'],
  '/viewer.js': [path.join(assets, 'viewer.js'), 'text/javascript'],
  '/anatomy_male.glb': [path.join(assets, 'anatomy_male.glb'), 'model/gltf-binary'],
  '/anatomy_female.glb': [path.join(assets, 'anatomy_female.glb'), 'model/gltf-binary'],
};
const {exercises, muscles} = JSON.parse(fs.readFileSync(path.join(assets, 'exercises.json')));
// The figure on the empty progress screen: every muscle in the main colour.
exercises.push({id: 'stand', orbit: '25deg 84deg 4.6m', target: '0m 0.9m 0m', fov: '27deg',
  primary: Object.keys(muscles), secondary: [], stabilizers: []});
// Seconds into each clip that show the exercise best.
const MOMENT = {deadlift: 1.1, bench_press: 1.0, overhead_press: 0.75, dumbbell_curl: 0.8};

(async () => {
  const server = http.createServer((req, res) => {
    const route = routes[req.url];
    res.writeHead(route || req.url === '/' ? 200 : 404, {'content-type': route ? route[1] : 'text/html'});
    res.end(route ? fs.readFileSync(route[0]) : '<script type="module" src="/model-viewer.js"></script><script src="/viewer.js"></script>');
  }).listen(0, '127.0.0.1');
  await new Promise((r) => server.on('listening', r));
  const browser = await chromium.launch({args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist']});
  const page = await browser.newPage({viewport: {width: 480, height: 480}, deviceScaleFactor: 2});
  await page.goto(`http://127.0.0.1:${server.address().port}/`);
  for (const sex of ['male', 'female']) for (const e of exercises.flatMap((x) => [x, {...x, dark: true}])) {
    fs.mkdirSync(path.join(assets, 'thumbs', sex, 'dark'), {recursive: true});
    const url = await page.evaluate(async ([e, t, sex]) => {
      document.querySelector('model-viewer')?.remove();
      const v = document.createElement('model-viewer');
      Object.entries({src: `/anatomy_${sex}.glb`, 'animation-name': e.id, 'camera-orbit': e.orbit, 'camera-target': e.target,
        'field-of-view': `${parseFloat(e.fov) * 0.86}deg`, 'min-field-of-view': '10deg', 'shadow-intensity': 0.6, 'max-camera-orbit': 'auto 100deg 7m', style: 'width:480px;height:480px',
        'interaction-prompt': 'none'}).forEach(([k, x]) => v.setAttribute(k, x));
      const d = document.createElement('div');
      d.dataset.exercise = JSON.stringify(e);
      v.append(d);
      document.body.append(v);
      await new Promise((r) => v.addEventListener('load', r));
      v.currentTime = t;
      v.jumpCameraToGoal();
      await new Promise((r) => setTimeout(r, 500));
      return v.toDataURL('image/webp', 0.85);
    }, [e, MOMENT[e.id] ?? 1.6, sex]);
    fs.writeFileSync(path.join(assets, 'thumbs', sex, e.dark ? 'dark' : '', `${e.id}.webp`), Buffer.from(url.split(',')[1], 'base64'));
  }
  await browser.close();
  server.close();
})();
