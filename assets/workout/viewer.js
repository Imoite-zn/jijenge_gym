// Colours the worked muscles and wires the on-model controls. Runs inside the
// mobile WebView (injected by AnatomyViewer), on web (script tag in
// web/index.html) and in tool/anatomy/render_thumbnails.js.
(() => {
  const LIGHT = {primary: '#c8362f', secondary: '#2b5fc4', stabilizers: '#1f9d6b'};
  const DARK = {primary: '#e0473f', secondary: '#4f83e8', stabilizers: '#2fae7c'};
  const DARK_IRON = '#a3a7ad'; // black plates would vanish on a dark page
  let ROLE = LIGHT;
  const REST = '#8e8e92', TENDON = '#cfcfd0';
  const FIXED = new Set(['bone', 'ink', 'steel', 'iron', 'pad']);
  const BODY = new Set(['skin', 'eye', 'iris']); // keep their own colour

  const paint = (viewer, exercise, showAll, focus) => {
    const colour = {};
    for (const role in ROLE) for (const id of exercise[role]) {
      if (!focus || id === focus) colour[id] = ROLE[role];
    }
    for (const material of viewer.model.materials) {
      if (material.name === 'iron' && ROLE === DARK) material.pbrMetallicRoughness.setBaseColorFactor(DARK_IRON);
      if (FIXED.has(material.name)) continue;
      const [, layer, id] = material.name.match(/^(?:(ink|tendon)_)?(.*)$/);
      // One muscle on its own is shown on the bare skeleton, so deep ones can be seen.
      const visible = (showAll && !focus) || id in colour;
      material.setAlphaMode(visible ? 'OPAQUE' : 'MASK');
      material.setAlphaCutoff(0.5);
      const pbr = material.pbrMetallicRoughness;
      if (layer !== 'ink' && !BODY.has(id)) pbr.setBaseColorFactor(layer ? TENDON : colour[id] || REST);
      // Setting a colour by name keeps the old alpha, so always write it.
      const [r, g, b] = pbr.baseColorFactor;
      pbr.setBaseColorFactor([r, g, b, visible ? 1 : 0]);
    }
  };

  // --- progress figure: sizes = {muscle: [relative size change, gain 0..1]}
  let sizes = null;
  let focus = null; // on an exercise: the one muscle to show, or null

  const resize = (viewer) => {
    const scene = viewer[Object.getOwnPropertySymbols(viewer).find((s) => s.description === 'scene')];
    if (!sizes || !viewer.loaded || !scene) return;
    scene.traverse((node) => {
      const id = node.material?.name.replace(/^(ink|tendon)_/, '');
      if (node.morphTargetInfluences && id in sizes) node.morphTargetInfluences[0] = sizes[id][0];
    });
    const [from, to] = [REST, ROLE.primary].map((h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16)));
    for (const material of viewer.model.materials) {
      const size = sizes[material.name];
      if (!size) continue;
      const mix = from.map((c, i) => Math.round(c + (to[i] - c) * size[1]).toString(16).padStart(2, '0'));
      material.pbrMetallicRoughness.setBaseColorFactor('#' + mix.join(''));
    }
    scene.queueRender();
  };

  // Called by the app when the timeline moves or a muscle is picked.
  window.jijengeViewer = (kind, json) => {
    const value = JSON.parse(json);
    if (kind === 'sizes') sizes = value;
    else focus = value;
    document.querySelectorAll('model-viewer').forEach((v) => v.repaint?.());
  };

  const setup = (viewer) => {
    const data = viewer.querySelector('[data-exercise]');
    if (!data || viewer.dataset.ready) return;
    const exercise = JSON.parse(data.dataset.exercise);
    const isFigure = 'sizes' in exercise;
    viewer.dataset.ready = isFigure ? 'figure' : 'exercise';
    if (isFigure) sizes = exercise.sizes;
    focus = exercise.focus ?? null;
    ROLE = exercise.dark ? DARK : LIGHT;
    let showAll = true;
    const start = () => {
      paint(viewer, exercise, showAll, isFigure ? null : focus);
      if (isFigure) resize(viewer);
    };
    viewer.repaint = () => {
      if (viewer.loaded) isFigure ? resize(viewer) : start();
    };
    const reveal = () => {
      start();
      window.ViewerReady?.postMessage('');
      // Uncover the model only once a coloured, posed frame has been drawn.
      requestAnimationFrame(() => requestAnimationFrame(() => {
        viewer.dismissPoster();
        if (isFigure) viewer.pause(); // standing still: stop redrawing
      }));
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
        b.setAttribute('aria-pressed', !showAll);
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
