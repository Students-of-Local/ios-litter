## Charts

Show exact values and units as HTML while streaming. Use CSS bars from zero for positive comparisons or an inline SVG for a line. Keep labels readable at 320 px. Add interaction last. For linked views, use one selected index for the graph, model and readout. Keep the first frame useful offline.

```html
<style>
#times button{display:grid;grid-template-columns:5em 1fr 4em;gap:6px;align-items:center;width:100%;min-height:44px;font:inherit;color:inherit;background:none;border:1px solid transparent;border-radius:8px;cursor:pointer}
#times [aria-pressed=true]{border-color:var(--color-text-info,currentColor)}
#times i{display:block;height:10px;background:var(--color-text-info,currentColor);border-radius:3px}
</style>
<div id="times">
  <button type="button" disabled>Original <span><i style="width:100%"></i></span> 124 ms</button>
  <button type="button" disabled>Updated <span><i style="width:25%"></i></span> 31 ms</button>
  <output>Render time</output>
</div>
<script>
(() => {
  const root = document.getElementById('times')
  const rows = root.querySelectorAll('button')
  for (const row of rows) {
    row.onclick = () => {
      for (const r of rows) r.setAttribute('aria-pressed', String(r === row))
      root.querySelector('output').textContent = row.innerText.trim().replace(/\s+/g, ' ') +
        ' (' + row.querySelector('i').style.width + ' of original)'
    }
    row.disabled = false
  }
  rows[0].click()
})()
</script>
```

Replace sample values and scale together. Format units consistently, include a zero line for signed bars and distinguish missing data from zero. Give each chart a unique ID. For motion, redraw on input and stop when hidden. If a complex plot needs Chart.js, keep the labeled fallback until a successful draw. Load the UMD build once, wait for load, and give the canvas a responsive wrapper with a defined height.
