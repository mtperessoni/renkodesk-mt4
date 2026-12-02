// Checks the documentation: broken relative links and anchors, and pages no index links to.
// Usage: node tools/doc-check.js   (from the repository root). Exits 1 on any problem.
const fs = require("fs");
const path = require("path");
let bad = 0;
const report = (...msg) => { bad++; console.log(...msg); };
const slug = (h) => h.trim().toLowerCase().replace(/[^\w\- ]/g, "").replace(/ /g, "-");
const anchors = (file) => [...fs.readFileSync(file, "utf8").matchAll(/^#+ (.+)$/gm)].map((m) => slug(m[1]));

const docs = fs.readdirSync("docs", { recursive: true }).filter((f) => f.endsWith(".md")).map((f) => path.join("docs", f));
const files = ["README.md", "CLAUDE.md", ...docs].filter((f) => fs.existsSync(f));
const linked = new Set();
for (const f of files) {
  const text = fs.readFileSync(f, "utf8");
  for (const m of text.matchAll(/\]\(([^)\s]+?\.md)(#[^)]+)?\)/g)) {
    const target = path.normalize(path.join(path.dirname(f), m[1]));
    if (!fs.existsSync(target)) { report("broken link", f, m[1]); continue; }
    if (m[2] && !anchors(target).includes(m[2].slice(1))) report("broken anchor", f, m[1] + m[2]);
    if (path.basename(f) === "INDEX.md") linked.add(target);
  }
}
for (const f of docs) {
  if (path.basename(f) !== "INDEX.md" && !linked.has(path.normalize(f))) report("in no index", f);
}
console.log(`${files.length} pages checked, ${bad} problems`);
process.exit(bad ? 1 : 0);
