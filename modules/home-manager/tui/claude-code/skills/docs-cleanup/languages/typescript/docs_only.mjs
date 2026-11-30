#!/usr/bin/env node
/**
 * Check that changed TypeScript and JavaScript files differ from a git ref only in
 * comments and documentation. Follows the contract in `languages/README.md`.
 *
 * Usage: `node docs_only.mjs [REF]`, run from anywhere inside the repository.
 * `REF` defaults to `HEAD`, which checks the uncommitted changes. Needs Node 20+
 * and `@babel/parser`, found in `<repo root>/scratch/node-tools` or the project's
 * `node_modules`.
 */

import { execFileSync } from "node:child_process";
import fs from "node:fs";
import { createRequire } from "node:module";
import path from "node:path";
import { pathToFileURL } from "node:url";

const PATTERNS = ["*.ts", "*.tsx", "*.mts", "*.cts", "*.js", "*.jsx", "*.mjs", "*.cjs"];
// Positions, raw source text (quote style, number spelling, parentheses), and
// attached comments don't change what the code does.
const IGNORED_KEYS = new Set([
  "start", "end", "loc", "range", "extra", "comments", "tokens", "errors",
  "leadingComments", "trailingComments", "innerComments",
]);

/**
 * Run git and return its standard output.
 *
 * @param args - Arguments after `git`.
 * @param cwd - Directory to run in.
 * @returns The command's standard output.
 * @throws Error If git exits with an error.
 */
function git(args, cwd) {
  return execFileSync("git", args, { cwd, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] });
}

/**
 * Load `@babel/parser`, preferring the throwaway install under `scratch/`.
 *
 * @param bases - Directories to resolve from, in order.
 * @returns The parser module, or `null` if none is installed.
 */
async function loadParser(bases) {
  for (const base of bases) {
    try {
      const resolved = createRequire(path.join(base, "noop.js")).resolve("@babel/parser");
      const module = await import(pathToFileURL(resolved).href);
      return module.parse ? module : module.default;
    } catch {
      // Not installed here; try the next base.
    }
  }
  return null;
}

/**
 * Return the parser plugins for a file.
 *
 * @param file - File name or path.
 * @returns Babel parser plugins for its extension.
 */
function pluginsFor(file) {
  if (file.endsWith(".tsx")) return ["typescript", "jsx"];
  if (file.endsWith(".d.ts")) return [["typescript", { dts: true }]];
  if (/\.[mc]?ts$/.test(file)) return ["typescript"];
  return ["jsx"];
}

/**
 * Collapse JSX text the way JSX compiles it: whitespace next to line breaks
 * disappears, blank lines disappear, and the remaining lines join with a space.
 *
 * @param text - The raw JSX text.
 * @returns The text that ends up in the rendered output.
 */
function jsxText(text) {
  const lines = text.split(/\r\n|\n|\r/);
  let lastNonEmpty = 0;
  lines.forEach((line, index) => {
    if (/[^ \t]/.test(line)) lastNonEmpty = index;
  });
  let result = "";
  lines.forEach((line, index) => {
    let trimmed = line.replace(/\t/g, " ");
    if (index > 0) trimmed = trimmed.replace(/^ +/, "");
    if (index < lines.length - 1) trimmed = trimmed.replace(/ +$/, "");
    if (trimmed) result += index === lastNonEmpty ? trimmed : `${trimmed} `;
  });
  return result;
}

/**
 * Turn a syntax tree into a value that ignores comments, documentation, and
 * formatting.
 *
 * @param node - A node, a list of nodes, or a plain value.
 * @returns A JSON-serializable copy without positions, raw text, or comments.
 */
function codeOnly(node) {
  if (Array.isArray(node)) {
    return node
      .filter((child) => !(child?.type === "JSXExpressionContainer" && child.expression?.type === "JSXEmptyExpression"))
      .map(codeOnly)
      .filter((child) => !(child?.type === "JSXText" && child.value === ""));
  }
  if (!node || typeof node !== "object") return node;
  if (node.type === "JSXText") return { type: "JSXText", value: jsxText(node.value) };
  if (node.type === "TemplateElement") {
    return { type: "TemplateElement", cooked: node.value.cooked, tail: node.tail };
  }
  const result = {};
  for (const [key, value] of Object.entries(node)) {
    if (!IGNORED_KEYS.has(key)) result[key] = codeOnly(value);
  }
  return result;
}

/**
 * Parse a file's text into its comparable form.
 *
 * @param babel - The parser module.
 * @param text - Source text.
 * @param file - File name, for choosing the parser plugins.
 * @returns The JSON of the code without comments and formatting.
 * @throws SyntaxError If the text doesn't parse.
 */
function comparable(babel, text, file) {
  const ast = babel.parse(text, { sourceType: "module", plugins: pluginsFor(file), attachComment: false });
  return JSON.stringify(codeOnly(ast.program));
}

async function main() {
  const args = process.argv.slice(2);
  if (args.length > 1) {
    console.error("usage: node docs_only.mjs [REF]");
    return 2;
  }
  const ref = args[0] ?? "HEAD";
  let root;
  let changes;
  try {
    root = git(["rev-parse", "--show-toplevel"]).trim();
    changes = git(["diff", "--name-status", ref, "--", ...PATTERNS], root);
  } catch (error) {
    console.error(`git failed: ${error.message.trim()}`);
    return 2;
  }
  const lines = changes.split("\n").filter(Boolean);
  const dirs = lines.map((line) => path.dirname(path.join(root, line.split("\t").at(-1))));
  const babel = await loadParser([path.join(root, "scratch", "node-tools"), ...dirs, process.cwd()]);
  if (!babel && lines.length > 0) {
    console.error(`@babel/parser not found. Install it outside the project's manifests:\n  npm install --prefix "${path.join(root, "scratch", "node-tools")}" @babel/parser`);
    return 2;
  }
  const problems = [];
  let checked = 0;
  for (const line of lines) {
    const [status, ...paths] = line.split("\t");
    const file = paths.at(-1);
    if (status !== "M") {
      problems.push(`${file}: status ${status}, only modifications are allowed`);
      continue;
    }
    checked++;
    try {
      const before = comparable(babel, git(["show", `${ref}:${file}`], root), file);
      const after = comparable(babel, fs.readFileSync(path.join(root, file), "utf8"), file);
      if (before !== after) problems.push(`${file}: code changed, not only comments or documentation`);
    } catch (error) {
      problems.push(`${file}: cannot parse (${error.message})`);
    }
  }
  for (const problem of problems) console.log(problem);
  if (problems.length === 0) {
    console.log(`OK: ${checked} changed file(s) differ only in comments and documentation.`);
  }
  return problems.length > 0 ? 1 : 0;
}

process.exitCode = await main();
