// Checks the docs' links: every relative link in a Markdown file goes to a file that exists, and every #heading to one
// that file has. And the guide: docs/guide/pages.json lists each of its pages once, with what pley.media/docs shows of
// it. The site is built from these files, and stops at the same faults.
// Usage: bun scripts/check-docs.mjs
import { execFileSync } from "node:child_process";
import { existsSync, readFileSync, statSync } from "node:fs";
import { dirname, join, normalize } from "node:path/posix";

const GUIDE = "docs/guide";
/** What search engines show of a description before they cut it. */
const LONGEST_DESCRIPTION = 155;

const files = execFileSync("git", ["ls-files", "--cached", "--others", "--exclude-standard", "*.md"], { encoding: "utf8" })
  .split("\n")
  // The changelogs keep the links of their time.
  .filter((f) => f && existsSync(f) && !/(^|\/)(CHANGELOG|LICENSE)[^/]*\.md$/.test(f));

const problems = [];

/** A file's text without its code, line for line. */
function prose(file) {
  let fence = "";
  return readFileSync(file, "utf8")
    .split(/\r?\n/)
    .map((line) => {
      const mark = /^\s*(?:>\s*)?(`{3,}|~{3,})/.exec(line)?.[1];
      if (!fence && mark) fence = mark;
      else if (fence) {
        if (mark && mark[0] === fence[0] && mark.length >= fence.length) fence = "";
      } else return line;
      return "";
    });
}

const known = new Map();
/** The ids GitHub gives a file's headings, and those its HTML names. */
function ids(file) {
  if (known.has(file)) return known.get(file);
  const found = new Set();
  const add = (id) => {
    let unique = id;
    for (let n = 1; found.has(unique); n++) unique = `${id}-${n}`;
    found.add(unique);
  };
  for (const line of prose(file)) {
    const heading = /^\s{0,3}#{1,6}\s+(.+?)\s*#*$/.exec(line)?.[1];
    if (heading) {
      const text = heading.replace(/!?\[([^\]]*)\]\([^)]*\)/g, "$1").replace(/<[^>]+>/g, "");
      add(text.toLowerCase().replace(/[^\p{L}\p{N}\p{M}_\- ]/gu, "").replaceAll(" ", "-"));
    }
    for (const [, id] of line.matchAll(/\b(?:id|name)="([^"]+)"/g)) found.add(id);
  }
  known.set(file, found);
  return found;
}

let links = 0;
for (const file of files) {
  prose(file).forEach((line, index) => {
    const text = line.replace(/`[^`]*`/g, "");
    const targets = [
      ...text.matchAll(/\]\(<?([^)\s>]+)>?(?:\s+"[^"]*")?\)/g),
      ...text.matchAll(/^\s*\[[^\]]+\]:\s+<?(\S+?)>?$/g),
      ...text.matchAll(/\b(?:href|src)="([^"]+)"/g),
    ].map((match) => match[1]);
    for (const target of targets) {
      if (/^[a-z][a-z+.-]*:|^\/\//i.test(target)) continue;
      links++;
      const [path, id] = decodeURI(target).split("#");
      const to = path ? normalize(join(dirname(file), path)) : file;
      const where = `${file}:${index + 1}`;
      if (!existsSync(to)) problems.push(`${where}: ${target} doesn't exist`);
      else if (id && to.endsWith(".md") && statSync(to).isFile() && !ids(to).has(id)) problems.push(`${where}: ${to} has no heading #${id}`);
    }
  });
}

const manifest = `${GUIDE}/pages.json`;
const pages = JSON.parse(readFileSync(manifest, "utf8")).groups.flatMap((group) => group.pages);
const listed = new Set();
for (const { path, label, description = "", next } of pages) {
  if (listed.has(path)) problems.push(`${manifest}: ${path} is there twice`);
  listed.add(path);
  if (!label) problems.push(`${manifest}: ${path} has no label`);
  if (!existsSync(`${GUIDE}/${path}.md`)) problems.push(`${manifest}: ${path} has no file`);
  if (next && !pages.some((page) => page.path === next)) problems.push(`${manifest}: ${path} goes on to ${next}, which isn't a page`);
  if (!description || description.length > LONGEST_DESCRIPTION)
    problems.push(`${manifest}: ${path}'s description is ${description.length} characters: 1 to ${LONGEST_DESCRIPTION} fit`);
}
for (const file of files)
  if (file.startsWith(`${GUIDE}/`) && !listed.has(file.slice(GUIDE.length + 1, -".md".length))) problems.push(`${manifest}: ${file} isn't listed`);

if (problems.length) {
  console.error(problems.join("\n"));
  console.error(`\nDocs: ${problems.length} ${problems.length === 1 ? "problem" : "problems"}.`);
  process.exit(1);
}
console.log(`Docs: ${files.length} files, ${links} links, ${pages.length} pages of the guide, no problems.`);
