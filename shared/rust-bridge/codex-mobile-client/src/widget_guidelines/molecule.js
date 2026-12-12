;(() => {
    const root = document.getElementById("root");
    const source = root?.firstElementChild;
    if (!source?.matches("pre[data-molecule]")) return;
    const input = source.textContent.trimEnd();
    const marker = "<pre data-molecule>";
    if (!input.startsWith(marker) || !input.endsWith("</pre>")) return;
    const text = input.slice(marker.length, -6);
    if (text.length > 6 * 32768 || text.includes("<")) return;
    const raw = text.replaceAll("&lt;", "<").replaceAll("&gt;", ">").replaceAll("&amp;", "&");
    if (raw.length > 32768 || new TextEncoder().encode(raw).length > 32768) return;
    let model;
    try { model = JSON.parse(raw); } catch { return; }
    const {atoms, bonds, frames, axis} = model ?? {};
    const list = (a, min, max = min) => Array.isArray(a) && a.length >= min && a.length <= max;
    const elements = new Set(("H He Li Be B C N O F Ne Na Mg Al Si P S Cl Ar K Ca Sc Ti V Cr Mn Fe Co Ni Cu Zn Ga Ge As Se Br Kr " +
        "Rb Sr Y Zr Nb Mo Tc Ru Rh Pd Ag Cd In Sn Sb Te I Xe Cs Ba La Ce Pr Nd Pm Sm Eu Gd Tb Dy Ho Er Tm Yb Lu " +
        "Hf Ta W Re Os Ir Pt Au Hg Tl Pb Bi Po At Rn Fr Ra Ac Th Pa U Np Pu Am Cm Bk Cf Es Fm Md No Lr Rf Db Sg Bh Hs Mt Ds Rg Cn Nh Fl Mc Lv Ts Og").split(" "));
    if (!list(atoms, 2, 64) || !atoms.every(a => elements.has(a)) ||
        !list(bonds, 1, 96) || !list(frames, 1, 12)) return;
    const pair = p => list(p, 2) && p[0] !== p[1] && p.every(i => Number.isInteger(i) && i >= 0 && i < atoms.length);
    const key = ([i, j]) => Math.min(i, j) * 64 + Math.max(i, j);
    if (!bonds.every(pair) || new Set(bonds.map(key)).size !== bonds.length) return;
    const highlighted = pair(axis) ? bonds.map(key).indexOf(key(axis)) : -1;
    if (axis != null && highlighted < 0) return;
    const names = new Set();
    for (const frame of frames) {
        const {label, xyz} = frame ?? {};
        if (typeof label !== "string" || !/[^\s\p{Default_Ignorable_Code_Point}\u2800]/u.test(label) ||
            /[\p{Cc}\p{Cf}\p{Zl}\p{Zp}]/u.test(label) || new TextEncoder().encode(label).length > 48 ||
            names.has(label.trim().normalize())) return;
        names.add(label.trim().normalize());
        if (!list(xyz, atoms.length) || !xyz.every(p => list(p, 3) && p.every(v => Number.isFinite(v) && Math.abs(v) <= 10000)) ||
            bonds.some(([a, b]) => xyz[a].every((v, i) => v === xyz[b][i]))) return;
    }
    const points = frames.flatMap(f => f.xyz);
    const center = [0, 1, 2].map(i => points.reduce((n, p) => n + p[i], 0) / points.length);
    const radius = Math.max(...points.map(p => Math.hypot(...p.map((x, i) => x - center[i]))));
    if (!(radius > 0)) return;
    const poses = frames.map(f => f.xyz.map(p => p.map((x, i) => (x - center[i]) / radius * 96)));
    const create = tag => document.createElement(tag);
    const box = create("section"), bar = create("div"), select = create("select");
    const reset = create("button"), shade = create("button"), status = create("div");
    bar.style.cssText = "display:flex;align-items:center;gap:6px;flex-wrap:wrap";
    select.setAttribute("aria-label", "Conformation");
    frames.forEach((f, i) => select.add(new Option(f.label, i)));
    reset.textContent = "Reset";
    shade.textContent = "Load 3D";
    for (const control of [select, reset, shade]) {
        control.style.cssText = "font:inherit;font-size:14px;height:44px;min-width:0;max-width:100%;padding:0 10px;background:var(--color-background-secondary);color:inherit;border:1px solid var(--color-border-secondary);border-radius:10px";
        bar.append(control);
    }
    select.style.cssText += ";flex:1 1 100px;appearance:none;padding-right:24px;background-image:linear-gradient(45deg, transparent 50%, currentColor 50%), linear-gradient(135deg, currentColor 50%, transparent 50%);background-position:right 14px center,right 9px center;background-size:5px 5px;background-repeat:no-repeat";
    status.style.cssText = "font-size:12px;line-height:1.5;color:var(--color-text-secondary);margin:6px 0";
    status.setAttribute("role", "status");
    status.textContent = "Drag to rotate. 3D downloads Three.js from jsDelivr (670 KB).";
    const flat = create("canvas");
    flat.width = 680;
    flat.height = 440;
    const ctx = flat.getContext("2d");
    if (!ctx) return;
    box.append(flat, bar, status);
    if (axis) {
        const note = create("div");
        const [from, to] = axis.map(i => atoms[i] + (i + 1));
        note.textContent = "Blue axis · " + from + " → " + to;
        note.style.cssText = "text-align:center;font-size:13px;margin-bottom:8px";
        bar.before(note);
    }
    source.replaceWith(box);
    const mounted = () => box.isConnected && box.parentElement === root;
    const colors = {H: 0xb2c4d1, O: 0xe65d49, N: 0x417ad7, C: 0x506880, Cl: 0x21aa8a};
    const tint = i => colors[atoms[i]] ?? 0xbc8032;
    const size = i => atoms[i] === "H" ? 6 : 12;
    const bondColor = i => i === highlighted ? 0x3182ea : 0x91a1b1;
    const css = n => "#" + n.toString(16).padStart(6, "0");
    let yaw, pitch, gpu, drag;
    function draw() {
        if (!mounted()) return;
        const a = Math.cos(yaw), b = Math.sin(yaw), c = Math.cos(pitch), d = Math.sin(pitch);
        const coords = poses[select.selectedIndex].map(([x,y,z]) => {
            const depth = a*z - b*x;
            return [a*x + b*z, c*y - d*depth, d*y + c*depth];
        });
        const canvas = flat.parentElement ? flat : gpu.canvas;
        canvas.setAttribute("aria-label", frames[select.selectedIndex].label + ", " + atoms.length + " atoms. Use arrow keys to rotate.");
        if (canvas !== flat) return gpu.draw(coords);
        ctx.setTransform(2, 0, 0, -2, 340, 220);
        ctx.clearRect(-170, -110, 340, 220);
        bonds.forEach(([i, j], k) => {
            ctx.strokeStyle = css(bondColor(k));
            ctx.lineWidth = k === highlighted ? 5 : 3;
            ctx.beginPath();
            ctx.moveTo(coords[i][0], coords[i][1]);
            ctx.lineTo(coords[j][0], coords[j][1]);
            ctx.stroke();
        });
        coords.map((_, i) => i).sort((i,j) => coords[i][2] - coords[j][2]).forEach(i => {
            const [x,y] = coords[i];
            ctx.beginPath();
            ctx.arc(x, y, size(i), 0, 2*Math.PI);
            ctx.fillStyle = css(tint(i));
            ctx.fill();
            if (atoms[i] !== "H") {
                ctx.save();
                ctx.scale(1, -1);
                ctx.font = "600 11px system-ui";
                ctx.fillStyle = "#fff";
                ctx.textAlign = "center";
                ctx.fillText(atoms[i] + (i + 1), x, 4-y, 20);
                ctx.restore();
            }
        });
    }
    function wire(canvas) {
        canvas.style.cssText = "display:block;width:100%;max-width:500px;margin:auto;touch-action:none;cursor:grab";
        canvas.tabIndex = 0;
        canvas.onpointerdown = e => {
            if (!e.isPrimary) return;
            canvas.setPointerCapture(e.pointerId);
            drag = [e.clientX, e.clientY, yaw, pitch];
        };
        canvas.onpointermove = e => {
            if (!drag || !canvas.hasPointerCapture(e.pointerId)) return;
            yaw = drag[2] + (e.clientX - drag[0]) / 85;
            pitch = drag[3] + (e.clientY - drag[1]) / 85;
            draw();
        };
        canvas.onlostpointercapture = () => { drag = null; };
        canvas.onkeydown = e => {
            const move = {ArrowLeft:[-1,0], ArrowRight:[1,0], ArrowUp:[0,-1], ArrowDown:[0,1]}[e.key];
            if (!move) return;
            e.preventDefault();
            yaw += move[0] * 0.15;
            pitch += move[1] * 0.15;
            draw();
        };
    }
    wire(flat);
    select.onchange = draw;
    reset.onclick = () => { yaw = 2.5; pitch = -0.6; draw(); };
    reset.onclick();

    let script, timer;
    function release() {
        clearTimeout(timer);
        if (script) script.onload = script.onerror = null;
        script?.remove();
        gpu?.canvas.removeEventListener("webglcontextlost", local);
        gpu?.dispose();
        gpu = null;
    }
    // Detach before morphdom can reuse the canvas or its controls for the next widget.
    box._disposeMolecule = () => {
        box.remove();
        shade.onclick = reset.onclick = select.onchange = null;
        release();
    };
    function local() {
        if (mounted() && gpu?.canvas.parentElement === box) gpu.canvas.replaceWith(flat);
        release();
        if (!mounted()) return;
        status.textContent = "Local view. Drag or use arrow keys to rotate.";
        shade.hidden = true;
        draw();
    }
    function start(T) {
        if (!mounted()) return;
        const canvas = create("canvas");
        const resources = [];
        function own(resource) { resources.push(resource); return resource; }
        gpu = {canvas, dispose() { while (resources.length) resources.pop().dispose(); }};
        const renderer = own(new T.WebGLRenderer({canvas, alpha:true, antialias:true}));
        renderer.setSize(680, 440, false);
        const scene = new T.Scene();
        const camera = new T.OrthographicCamera(-170,170,110,-110,1,800);
        camera.position.z = 400;
        const light = new T.DirectionalLight(0xfff4e8, 2.6);
        light.position.set(-3,5,4);
        scene.add(light, new T.HemisphereLight(0xf2faff, 0xd3e0eb, 1.8));
        const material = own(new T.MeshStandardMaterial({roughness:0.38}));
        const mesh = (geometry, count) => own(new T.InstancedMesh(own(geometry), material, count));
        const balls = mesh(new T.SphereGeometry(1,24,16), atoms.length);
        const sticks = mesh(new T.CylinderGeometry(1,1,1,12,1,true), bonds.length);
        scene.add(balls, sticks);
        balls.frustumCulled = sticks.frustumCulled = false;
        atoms.forEach((_,i) => balls.setColorAt(i, new T.Color(tint(i))));
        bonds.forEach((_,i) => sticks.setColorAt(i, new T.Color(bondColor(i))));
        const pose = new T.Object3D(), up = new T.Vector3(0,1,0), delta = new T.Vector3();
        gpu.draw = coords => {
            coords.forEach((p,i) => {
                pose.position.fromArray(p);
                pose.scale.setScalar(size(i));
                pose.updateMatrix();
                balls.setMatrixAt(i, pose.matrix);
            });
            bonds.forEach(([i,j],k) => {
                pose.position.fromArray(coords[i]);
                delta.fromArray(coords[j]).sub(pose.position);
                pose.position.addScaledVector(delta, 0.5);
                pose.scale.set(2, delta.length(), 2);
                pose.quaternion.setFromUnitVectors(up, delta.normalize());
                pose.updateMatrix();
                sticks.setMatrixAt(k, pose.matrix);
            });
            balls.instanceMatrix.needsUpdate = sticks.instanceMatrix.needsUpdate = true;
            renderer.render(scene, camera);
        };
        wire(canvas);
        canvas.addEventListener("webglcontextlost", local, {once:true});
        flat.replaceWith(canvas);
        status.textContent = "Shaded view. Drag or use arrow keys to rotate.";
        shade.disabled = false;
        shade.textContent = "Labels";
        shade.onclick = () => {
            const labeled = canvas.parentElement === box;
            if (labeled) canvas.replaceWith(flat);
            else flat.replaceWith(canvas);
            shade.textContent = labeled ? "3D" : "Labels";
            status.textContent = labeled ? "Local view. Drag or use arrow keys to rotate." : "Shaded view. Drag or use arrow keys to rotate.";
            draw();
        };
        draw();
    }
    shade.onclick = () => {
        shade.disabled = true;
        status.textContent = "Loading Three.js from jsDelivr. You can still rotate the model.";
        script = create("script");
        script.crossOrigin = "anonymous";
        script.referrerPolicy = "no-referrer";
        script.integrity = "sha384-qOkzR5Ke/XkQxuGVJ9hpFEpDlcoLtWwVYhnJf06cLIZa2vaIptSqaubivErzmD5O";
        script.src = "https://cdn.jsdelivr.net/npm/three@0.160.1/build/three.min.js";
        script.onerror = local;
        timer = setTimeout(local, 15000);
        script.onload = () => {
            clearTimeout(timer);
            try { start(window.THREE); } catch { local(); }
        };
        document.head.append(script);
    };
})();
