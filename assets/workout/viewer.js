// Colours the worked muscles and wires the on-model controls. Runs inside the
// mobile WebView (injected by AnatomyViewer), on web (script tag in
// web/index.html) and in tool/anatomy/render_thumbnails.js.
(() => {
  const ROLE = {primary: '#a64f49', secondary: '#5a64a8', stabilizers: '#5f9468'};
  const REST = '#d8cdc0', TENDON = '#e6dbcc';
  const FIXED = new Set(['bone', 'ink', 'steel', 'iron', 'pad']);

  const paint = (viewer, exercise, showAll) => {
    const colour = {};
    for (const role in ROLE) for (const id of exercise[role]) colour[id] = ROLE[role];
    for (const material of viewer.model.materials) {
      if (FIXED.has(material.name)) continue;
      const [, layer, id] = material.name.match(/^(?:(ink|tendon)_)?(.*)$/);
      const visible = showAll || id in colour;
      material.setAlphaMode(visible ? 'OPAQUE' : 'MASK');
      material.setAlphaCutoff(0.5);
      const pbr = material.pbrMetallicRoughness;
      if (layer !== 'ink') pbr.setBaseColorFactor(layer ? TENDON : colour[id] || REST);
      // Setting a colour by name keeps the old alpha, so always write it.
      const [r, g, b] = pbr.baseColorFactor;
      pbr.setBaseColorFactor([r, g, b, visible ? 1 : 0]);
    }
  };

  const setup = (viewer) => {
    const data = viewer.querySelector('[data-exercise]');
    if (!data || viewer.dataset.ready) return;
    viewer.dataset.ready = 'true';
    const exercise = JSON.parse(data.dataset.exercise);
    let showAll = false;
    const start = () => paint(viewer, exercise, showAll);
    const reveal = () => {
      start();
      // Uncover the model only once a coloured, posed frame has been drawn.
      requestAnimationFrame(() => requestAnimationFrame(() => viewer.dismissPoster()));
    };
    viewer.loaded ? reveal() : viewer.addEventListener('load', reveal, {once: true});

    const views = exercise.orbit.split(' ');
    const actions = {
      play: (b) => {
        viewer.paused ? viewer.play() : viewer.pause();
        b.textContent = viewer.paused ? 'Play' : 'Pause';
      },
      speed: (b) => {
        viewer.timeScale = viewer.timeScale === 1 ? 0.4 : 1;
        b.setAttribute('aria-pressed', viewer.timeScale !== 1);
      },
      muscles: (b) => {
        showAll = !showAll;
        b.setAttribute('aria-pressed', showAll);
        if (viewer.loaded) start();
      },
      view: (b) => {
        viewer.cameraOrbit = `${b.dataset.angle} ${views[1]} ${views[2]}`;
        viewer.cameraTarget = exercise.target;
        viewer.fieldOfView = exercise.fov;
      },
    };
    for (const button of viewer.querySelectorAll('button[data-action]')) {
      button.addEventListener('click', () => actions[button.dataset.action](button));
    }
  };

  const scan = () => document.querySelectorAll('model-viewer').forEach(setup);
  new MutationObserver(scan).observe(document.documentElement, {childList: true, subtree: true});
  scan();
})();
