#!/usr/bin/env node
/**
 * Print the imports of a TypeScript or JavaScript source tree in the format
 * `import_graph.py` reads (see `languages/README.md`).
 *
 * Usage: `node imports.mjs SRC_DIR`. Needs Node 20+ and `@babel/parser`, found in
 * the project's `node_modules` or in `<repo root>/scratch/node-tools`. Resolves
 * relative imports, `paths` aliases from the nearest `tsconfig.json` (following
 * `extends` and `references`), `.js` specifiers that point at `.ts` files, and
 * directory `index` files.
 */

import { execFileSync } from "node:child_process";
import fs from "node:fs";
import { createRequire } from "node:module";
import path from "node:path";
import { pathToFileURL } from "node:url";

const EXTENSIONS = [".ts", ".tsx", ".d.ts", ".mts", ".cts", ".js", ".jsx", ".mjs", ".cjs"];
const SKIP_DIRS = new Set(["node_modules", "dist", "build", "coverage"]);
const JS_TO_TS = { ".js": [".ts", ".tsx"], ".jsx": [".tsx"], ".mjs": [".mts"], ".cjs": [".cts"] };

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
 * Return the repository root, or `null` outside a git repository.
 *
 * @param cwd - Directory to start from.
 * @returns The absolute path of the repository root.
 */
function gitRoot(cwd) {
  try {
    return execFileSync("git", ["rev-parse", "--show-toplevel"], { cwd, encoding: "utf8" }).trim();
  } catch {
    return null;
  }
}

/**
 * Parse JSON with comments and trailing commas, as `tsconfig.json` allows.
 *
 * @param text - The file's text.
 * @returns The parsed value.
 */
function parseJsonc(text) {
  let out = "";
  for (let i = 0; i < text.length; i++) {
    const char = text[i];
    if (char === '"') {
      let end = i + 1;
      while (end < text.length && text[end] !== '"') end += text[end] === "\\" ? 2 : 1;
      out += text.slice(i, end + 1);
      i = end;
    } else if (char === "/" && text[i + 1] === "/") {
      while (i < text.length && text[i] !== "\n") i++;
      out += "\n";
    } else if (char === "/" && text[i + 1] === "*") {
      i = text.indexOf("*/", i + 2);
      if (i < 0) break;
      i++;
    } else {
      out += char;
    }
  }
  return JSON.parse(out.replace(/,(\s*[}\]])/g, "$1"));
}

/**
 * Collect `paths` aliases from a tsconfig file and the configs it builds on.
 *
 * @param file - Absolute path of a tsconfig file.
 * @param aliases - Collected aliases; earlier entries win.
 * @param seen - Files already read, to stop at cycles.
 */
function readAliases(file, aliases, seen) {
  if (seen.has(file) || !fs.existsSync(file)) return;
  seen.add(file);
  let config;
  try {
    config = parseJsonc(fs.readFileSync(file, "utf8"));
  } catch {
    return;
  }
  const dir = path.dirname(file);
  const options = config.compilerOptions ?? {};
  const base = path.resolve(dir, options.baseUrl ?? ".");
  for (const [pattern, targets] of Object.entries(options.paths ?? {})) {
    if (!aliases.some((alias) => alias.pattern === pattern)) {
      aliases.push({ pattern, targets: targets.map((target) => path.resolve(base, target)) });
    }
  }
  const parents = [config.extends ?? []].flat();
  const references = (config.references ?? []).map((reference) => reference.path);
  for (const ref of [...parents, ...references]) {
    let target = path.resolve(dir, ref);
    if (fs.existsSync(target) && fs.statSync(target).isDirectory()) {
      target = path.join(target, "tsconfig.json");
    } else if (!target.endsWith(".json")) {
      target += ".json";
    }
    readAliases(target, aliases, seen);
  }
}

/**
 * Find the nearest `tsconfig.json` at or above a directory.
 *
 * @param start - Directory to start from.
 * @param stop - Directory to stop at, or `null` for the file system root.
 * @returns Its path, or `null` if there is none.
 */
function findTsconfig(start, stop) {
  for (let dir = start; ; dir = path.dirname(dir)) {
    const file = path.join(dir, "tsconfig.json");
    if (fs.existsSync(file)) return file;
    if (dir === stop || dir === path.dirname(dir)) return null;
  }
}

/**
 * List the source files under a directory.
 *
 * @param dir - Directory to walk.
 * @returns Absolute paths of every file with a known extension.
 */
function sourceFiles(dir) {
  const found = [];
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    if (entry.name.startsWith(".") || SKIP_DIRS.has(entry.name)) continue;
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) found.push(...sourceFiles(full));
    else if (EXTENSIONS.some((ext) => entry.name.endsWith(ext))) found.push(full);
  }
  return found.sort();
}

/**
 * Return a file's extension, treating `.d.ts` as one extension.
 *
 * @param file - File name or path.
 * @returns The extension, including the leading dot.
 */
function extensionOf(file) {
  return file.endsWith(".d.ts") ? ".d.ts" : path.extname(file);
}

/**
 * Return the parser plugins for a file.
 *
 * @param file - File name or path.
 * @returns Babel parser plugins for its extension.
 */
function pluginsFor(file) {
  const ext = extensionOf(file);
  if (ext === ".tsx") return ["typescript", "jsx"];
  if ([".ts", ".mts", ".cts", ".d.ts"].includes(ext)) {
    return [["typescript", { dts: ext === ".d.ts" }]];
  }
  return ["jsx"];
}

/**
 * Return the string a module specifier node holds.
 *
 * @param node - A string literal, a literal type, or a template literal.
 * @returns The specifier, or `null` if it isn't a constant string.
 */
function specifierOf(node) {
  if (!node) return null;
  if (node.type === "StringLiteral") return node.value;
  if (node.type === "TSLiteralType") return specifierOf(node.literal);
  if (node.type === "TemplateLiteral" && node.expressions.length === 0) {
    return node.quasis[0].value.cooked;
  }
  return null;
}

/**
 * Collect every import in a parsed file with its kind.
 *
 * @param node - The node to search.
 * @param found - Collected `[specifier, kind]` pairs.
 */
function collectImports(node, found) {
  if (Array.isArray(node)) {
    for (const child of node) collectImports(child, found);
    return;
  }
  if (!node || typeof node !== "object" || typeof node.type !== "string") return;
  const add = (source, kind) => {
    const specifier = specifierOf(source);
    if (specifier) found.push([specifier, kind]);
  };
  switch (node.type) {
    case "ImportDeclaration": {
      const specifiers = node.specifiers ?? [];
      const typeOnly =
        node.importKind === "type" ||
        (specifiers.length > 0 && specifiers.every((s) => s.importKind === "type"));
      add(node.source, typeOnly ? "type" : "runtime");
      return;
    }
    case "ExportNamedDeclaration":
    case "ExportAllDeclaration":
      if (node.source) add(node.source, node.exportKind === "type" ? "type" : "runtime");
      break;
    case "ImportExpression":
      add(node.source, "lazy");
      break;
    case "CallExpression":
      if (node.callee?.type === "Import") add(node.arguments[0], "lazy");
      if (node.callee?.type === "Identifier" && node.callee.name === "require") {
        add(node.arguments[0], "runtime");
      }
      break;
    case "TSImportType":
      add(node.source ?? node.argument, "type");
      break;
    case "TSExternalModuleReference":
      add(node.expression, "runtime");
      break;
    default:
      break;
  }
  for (const [key, value] of Object.entries(node)) {
    if (key !== "loc" && value && typeof value === "object") collectImports(value, found);
  }
}

/**
 * Find the project file an absolute import path refers to.
 *
 * @param base - Absolute path the specifier points at.
 * @param known - Absolute paths of every project file.
 * @returns The file, or `null` if none matches.
 */
function resolveFile(base, known) {
  const candidates = [base];
  const ext = path.extname(base);
  for (const replacement of JS_TO_TS[ext] ?? []) {
    candidates.push(base.slice(0, -ext.length) + replacement);
  }
  for (const extension of EXTENSIONS) candidates.push(base + extension);
  for (const extension of EXTENSIONS) candidates.push(path.join(base, "index" + extension));
  return candidates.find((candidate) => known.has(candidate)) ?? null;
}

/**
 * Resolve one import specifier to a project file.
 *
 * @param specifier - The specifier as written.
 * @param from - Absolute path of the importing file.
 * @param aliases - `paths` aliases from tsconfig.
 * @param known - Absolute paths of every project file.
 * @returns The file, `null` for an external package, or `undefined` for an
 *   alias-like specifier that could not be resolved.
 */
function resolveSpecifier(specifier, from, aliases, known) {
  if (specifier.startsWith(".") || specifier.startsWith("/")) {
    return resolveFile(path.resolve(path.dirname(from), specifier), known);
  }
  for (const { pattern, targets } of aliases) {
    const star = pattern.indexOf("*");
    const prefix = star < 0 ? pattern : pattern.slice(0, star);
    const suffix = star < 0 ? "" : pattern.slice(star + 1);
    const matches =
      star < 0
        ? specifier === pattern
        : specifier.startsWith(prefix) && specifier.endsWith(suffix);
    if (!matches) continue;
    const middle = star < 0 ? "" : specifier.slice(prefix.length, specifier.length - suffix.length);
    for (const target of targets) {
      const file = resolveFile(target.replace("*", middle), known);
      if (file) return file;
    }
  }
  return /^(@\/|~\/|#)/.test(specifier) ? undefined : null;
}

async function main() {
  const [srcArg] = process.argv.slice(2);
  if (process.argv.length !== 3 || !fs.existsSync(srcArg) || !fs.statSync(srcArg).isDirectory()) {
    console.error("usage: node imports.mjs SRC_DIR");
    return 2;
  }
  const src = path.resolve(srcArg);
  const root = gitRoot(src);
  const bases = [root && path.join(root, "scratch", "node-tools"), src].filter(Boolean);
  const babel = await loadParser(bases);
  if (!babel) {
    const target = path.join(root ?? ".", "scratch", "node-tools");
    console.error(`@babel/parser not found. Install it outside the project's manifests:\n  npm install --prefix "${target}" @babel/parser`);
    return 2;
  }
  const aliases = [];
  const tsconfig = findTsconfig(src, root);
  if (tsconfig) readAliases(tsconfig, aliases, new Set());

  const files = sourceFiles(src);
  const known = new Set(files);
  const stripped = (file) => {
    const relative = path.relative(src, file).split(path.sep).join("/");
    return relative.slice(0, -extensionOf(relative).length);
  };
  const counts = new Map();
  for (const file of files) {
    const name = stripped(file).replace(/(^|\/)index$/, "") || "index";
    counts.set(name, (counts.get(name) ?? 0) + 1);
  }
  const nameOf = new Map(
    files.map((file) => {
      const name = stripped(file).replace(/(^|\/)index$/, "") || "index";
      return [file, counts.get(name) > 1 ? stripped(file) : name];
    }),
  );

  const modules = [];
  const errors = [];
  for (const file of files) {
    const text = fs.readFileSync(file, "utf8");
    const imports = [];
    const relative = path.relative(src, file).split(path.sep).join("/");
    try {
      const ast = babel.parse(text, {
        sourceType: "module",
        plugins: pluginsFor(file),
        attachComment: false,
      });
      const found = [];
      collectImports(ast.program, found);
      for (const [specifier, kind] of found) {
        const target = resolveSpecifier(specifier, file, aliases, known);
        if (target === undefined) {
          errors.push(`${relative}: unresolved alias-like import '${specifier}'`);
        } else if (target && target !== file) {
          imports.push({ target: nameOf.get(target), kind });
        }
      }
    } catch (error) {
      errors.push(`${relative}: ${error.message}`);
    }
    modules.push({ name: nameOf.get(file), path: relative, lines: text.split("\n").length - (text.endsWith("\n") ? 1 : 0), imports });
  }
  const result = { language: "typescript", root: srcArg, separator: "/", modules, errors };
  console.log(JSON.stringify(result, null, 1));
  return 0;
}

process.exitCode = await main();
